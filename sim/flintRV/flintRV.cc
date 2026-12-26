// Copyright (c) 2022 - present, Austin Annestrand.
// Licensed under the MIT License (see LICENSE file).

#include <algorithm>
#include <atomic>
#include <cstdio>
#include <iostream>
#include <string>
#include <vector>
#include <verilated.h>
#include <verilated_vcd_c.h>

#define __STDC_FORMAT_MACROS
#include <inttypes.h>

#include "flintRV.h"
#include "flintRV/flintRV.h"

#include "common/utils.h"

// Store instruction funct3 values (match rtl/flintRV.v)
static constexpr unsigned STORE_B_OP = 0b000;
static constexpr unsigned STORE_H_OP = 0b001;

flintRV::flintRV(vluint64_t maxSimTime, bool tracing)
    : m_cpu(nullptr), m_cycles(0), m_trace(nullptr), m_maxSimTime(maxSimTime),
      m_tracing(tracing), m_endNow(false), m_mem(nullptr), m_memSize(0) {}

flintRV::~flintRV() {
    m_cpu->final();
    if (m_trace != nullptr) {
        m_trace->close();
        delete m_trace;
        m_trace = nullptr;
    }
    if (m_cpu != nullptr) {
        delete m_cpu;
        m_cpu = nullptr;
    }
    if (m_mem != nullptr) {
        delete[] m_mem;
        m_mem = nullptr;
    }
}

bool flintRV::create(VflintRV_sim_top *cpu, const char *traceFile) {
    if (cpu == nullptr) {
        LOG_ERROR("Failed to create Verilated flintRV module!");
        return false;
    }
    m_cpu = cpu;
    if (traceFile != nullptr) {
        Verilated::traceEverOn(true);
        m_trace = new VerilatedVcdC;
        if (m_trace == nullptr) {
            LOG_WARNING("Failed to create flintRV VCD dumper!");
        } else if (traceFile != nullptr) {
            m_cpu->trace(m_trace, 99);
            m_trace->open(traceFile);
        }
    }
    reset(1); // Reset CPU on create for 1cc
    return true;
}

bool flintRV::createMemory(size_t memSize) {
    if (memSize == 0) {
        LOG_ERROR("Memory cannot be of size 0!");
        return false;
    }
    m_memSize = memSize;
    m_mem = new char[memSize];
    if (m_mem == nullptr) {
        LOG_ERROR_PRINTF("Failed to allocate %ld bytes!", m_memSize);
        return false;
    }
    std::memset(m_mem, 0, m_memSize);
    return true;
}

bool flintRV::createMemory(size_t memSize, std::string initHexfile) {
    if (memSize == 0) {
        LOG_ERROR("Memory cannot be of size 0!");
        return false;
    }
    m_memSize = memSize;
    m_mem = new char[memSize];
    if (m_mem == nullptr) {
        LOG_ERROR_PRINTF("Failed to allocate %ld bytes!", m_memSize);
        return false;
    }
    std::memset(m_mem, 0, m_memSize);
    // Init mem from hexfile
    return loadMem(initHexfile, m_mem, m_memSize);
}

bool flintRV::createMemory(size_t memSize, unsigned char *initHexarray,
                           unsigned int initHexarrayLen) {
    if (memSize == 0) {
        LOG_ERROR("Memory cannot be of size 0!");
        return false;
    }
    if (memSize < initHexarrayLen) {
        LOG_ERROR("Cannot fit initialization hex char array into memory!");
        return false;
    }
    m_memSize = memSize;
    m_mem = new char[memSize];
    if (m_mem == nullptr) {
        LOG_ERROR_PRINTF("Failed to allocate %ld bytes!", m_memSize);
        return false;
    }
    std::memset(m_mem, 0, m_memSize);
    // Init mem from char array
    std::memcpy(m_mem, initHexarray, initHexarrayLen);
    return true;
}

bool flintRV::instructionUpdate() {
    // Error check
    if (m_mem == nullptr) {
        LOG_ERROR("Cannot fetch instruction from NULL memory!");
        return false;
    }
    if (m_cpu->o_pcOut >= m_memSize) {
        LOG_ERROR_PRINTF(
            "PC address [ 0x%x ] is out-of-bounds from memory [ 0x0 - 0x%lx "
            "]!",
            m_cpu->o_pcOut, m_memSize);
        return false;
    }
    // Fetch the next instruction
    m_cpu->i_instr = *(int *)&m_mem[m_cpu->o_pcOut];

    if (m_cpu->o_ebreak && !m_cpu->o_pcJump) {
        // flintRV simulator treats EBREAK as the quit/exit signal
        m_endNow = true;
    }
    if (m_cpu->o_ecall) {
        // Emulate the ECALL handling
        int syscallCode = readRegfile(A7);
        switch (syscallCode) {
            case SYS_exit:
                m_endNow = true;
                break;
            case SYS_write: {
                int value = 0;
                int address = readRegfile(A1);
                u32 len = readRegfile(A2);
                for (u32 i = 0; i < len; ++i) {
                    if (!peekMem(address + i, value)) {
                        return false;
                    }
                    printf("%c", (char)value);
                    fflush(stdout);
                }
                break;
            }
            default:
                LOG_WARNING_PRINTF("Unknown syscall code: [ %d ]", syscallCode);
                break;
        }
    }

    return true;
}

bool flintRV::loadStoreUpdate() {
    // Request and error checking
    if (!m_cpu->o_loadReq && !m_cpu->o_storeReq) {
        return true;
    } // Skip if there was no load/store request
    if (m_mem == nullptr) {
        LOG_ERROR("Cannot loadStoreUpdate on NULL memory!");
        return false;
    }
    if (m_cpu->o_dataAddr >= m_memSize) {
        LOG_ERROR_PRINTF(
            "Address [ 0x%x ] is out-of-bounds from memory [ 0x0 - 0x%lx ]!",
            m_cpu->o_dataAddr, m_memSize);
        return false;
    }

    if (m_cpu->o_loadReq) { // Load
        m_cpu->i_dataIn = *(int *)&m_mem[m_cpu->o_dataAddr];
    } else { // Store
        if (m_cpu->o_storeFunct3 == STORE_B_OP) {
            *(int *)&m_mem[m_cpu->o_dataAddr] &= 0xffffff00;
            *(int *)&m_mem[m_cpu->o_dataAddr] |= m_cpu->o_dataOut;
        } else if (m_cpu->o_storeFunct3 == STORE_H_OP) {
            *(int *)&m_mem[m_cpu->o_dataAddr] &= 0xffff0000;
            *(int *)&m_mem[m_cpu->o_dataAddr] |= m_cpu->o_dataOut;
        } else {
            *(int *)&m_mem[m_cpu->o_dataAddr] = m_cpu->o_dataOut;
        }
    }
    return true;
}

bool flintRV::peekMem(size_t addr, int &val) {
    // Error check
    if (m_mem == nullptr) {
        LOG_ERROR("Cannot 'peek' in NULL memory!");
        return false;
    }
    if (addr >= m_memSize) {
        LOG_ERROR_PRINTF(
            "'Peek' address 0x%lx is out-of-bounds from memory [ 0x0 - 0x%lx "
            "]!",
            addr, m_memSize);
        return false;
    }
    val = *(int *)&m_mem[addr];
    return true;
}

bool flintRV::pokeMem(size_t addr, int val) {
    // Error check
    if (m_mem == nullptr) {
        LOG_ERROR("Cannot 'poke' at NULL memory!");
        return false;
    }
    if (addr >= m_memSize) {
        LOG_ERROR_PRINTF(
            "'Poke' address 0x%lx is out-of-bounds from memory [ 0x0 - 0x%lx "
            "]!",
            addr, m_memSize);
        return false;
    }
    *(int *)&m_mem[addr] = val;
    return true;
}

void flintRV::writeRegfile(int index, int val) {
    // Skip if x0 reg
    if (index == 0) {
        return;
    }
    // Debug writes are clocked by the sim wrapper; deassert i_ifValid so the
    // core stalls (PC held, NOP fetched, pipeline flushed) instead of executing
    // an instruction while injecting the register value.
    auto ifValid = m_cpu->i_ifValid;
    m_cpu->i_ifValid = 0;
    m_cpu->i_dbgWrEn = 1;
    m_cpu->i_dbgAddr = index;
    m_cpu->i_dbgWrData = val;
    tick(false);
    m_cpu->i_dbgWrEn = 0;
    m_cpu->i_ifValid = ifValid;
}

int flintRV::readRegfile(int index) {
    // Does not matter which port we read from
    if (index == 0) {
        return 0;
    }
    m_cpu->i_dbgAddr = index;
    m_cpu->eval();
    return m_cpu->o_dbgRdData;
}

void flintRV::reset(int cycles) {
    // Some dummy values for now
    m_cpu->i_instr = 0x0badc0de;
    m_cpu->i_dataIn = 0xdecafbad;
    m_cpu->i_ifValid = 0;
    m_cpu->i_memValid = 0;
    // Toggle reset
    m_cpu->i_rst = 1;
    for (int i = 0; i < cycles; ++i) {
        tick();
    }
    m_cpu->i_rst = 0;
}

void flintRV::tick(bool enableDump) {
    static std::atomic<vluint64_t> global_time{0};
    if (enableDump) {
        dump();
    }
    m_cpu->i_clk = 0;
    m_cpu->eval();
    if (m_trace) {
        m_trace->dump(global_time++);
    }
    m_cpu->i_clk = 1;
    m_cpu->eval();
    if (m_trace) {
        m_trace->dump(global_time++);
    }
    m_cycles++;
}

void flintRV::dump() {
    if (m_tracing) {
        std::string instr =
            m_cpu->i_rst ? "CPU Reset!" : disassembleRv32i(m_cpu->i_instr);
        printf("%8x:   0x%08x   %-30s\n", m_cpu->o_pcOut, m_cpu->i_instr,
               instr.c_str());
    }
}

bool flintRV::end() {
    bool isFinished =
        Verilated::gotFinish() || m_cycles > m_maxSimTime || m_endNow;
    if (isFinished) {
        // Need to finish draining pipeline here...
        loadStoreUpdate();
        tick(false);
    }
    return isFinished;
}
