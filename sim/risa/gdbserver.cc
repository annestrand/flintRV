#include "common/utils.h"

#include "gdbserver.h"
#include "risa.h"
#include "socket.h"

#include "aca/aca_gdbstub.h"

void gdbserverInit(rv32iHart *cpu) {
    cpu->gdbFields.serverPort = 3333;

    if ((cpu->gdbFields.socketFd > 0) || (cpu->gdbFields.connectFd > 0)) {
        stopServer(cpu);
    }

    if (startServer(cpu) < 0) {
        printf(LOG_LINE_BREAK);
        cleanupSimulator(cpu);
        exit(-1);
    }

    if (cpu->gdbFields.socketFd > 0) {
        LOG_INFO("GDB server started.");
    } else {
        LOG_WARNING(
            "Could not start GDB server. Falling back to regular simulator "
            "execution.");
        cpu->opts.o_gdbEnabled = 0;
    }
    return;
}

void gdbserverCall(rv32iHart *cpu) {
    // Check gdb flags
    if (cpu->gdbFields.gdbFlags.dbgBreak &&
        cpu->pc == cpu->gdbFields.breakAddr) {
        cpu->gdbFields.gdbFlags.dbgBreak = 0;
        cpu->gdbFields.gdbFlags.dbgContinue = 0;
        cpu->gdbFields.gdbFlags.dbgStep = 0;
    } else if (cpu->gdbFields.gdbFlags.dbgStep) {
        cpu->gdbFields.gdbFlags.dbgContinue = 0;
        cpu->gdbFields.gdbFlags.dbgStep = 0;
    } else if (cpu->gdbFields.gdbFlags.dbgContinue) {
        return;
    }

    // Update regs
    u32 regs[REGISTER_COUNT + 1];
    for (int i = 0; i < REGISTER_COUNT; ++i) {
        regs[i] = cpu->regFile[i];
    }
    // Append PC reg
    regs[REGISTER_COUNT] = cpu->pc;

    // Create and write values to aca_gdbstub process call object
    aca_gdbstub_context gdbstubObj = {0};
    gdbstubObj.regs = (char *)regs;
    gdbstubObj.regsSize = sizeof(regs);
    gdbstubObj.regsCount = REGISTER_COUNT;
    if (cpu->cycleCounter > 0) {
        gdbstubObj.opts.o_signalOnEntry = 1;
    }
    gdbstubObj.opts.o_enableLogging = GDBLOG;
    gdbstubObj.usrData = (void *)cpu;

    // Call into aca_gdbstub
    acaGdbstubProcess(&gdbstubObj);
}

// User-defined aca_gdbstub stubs
void acaGdbstubWriteMemStub(size_t addr, unsigned char data, void *usrData) {
    rv32iHart *cpuHandle = (rv32iHart *)usrData;
    ACCESS_MEM_W(cpuHandle->virtMem, addr) = data;
    return;
}

unsigned char acaGdbstubReadMemStub(size_t addr, void *usrData) {
    rv32iHart *cpuHandle = (rv32iHart *)usrData;
    return ACCESS_MEM_B(cpuHandle->virtMem, addr);
}

void acaGdbstubContinueStub(void *usrData) {
    rv32iHart *cpuHandle = (rv32iHart *)usrData;
    cpuHandle->gdbFields.gdbFlags.dbgContinue = 1;
    return;
}

void acaGdbstubStepStub(void *usrData) {
    rv32iHart *cpuHandle = (rv32iHart *)usrData;
    cpuHandle->gdbFields.gdbFlags.dbgStep = 1;
    return;
}

char acaGdbstubGetcharStub(void *usrData) {
    rv32iHart *cpuHandle = (rv32iHart *)usrData;
    while (1) {
        char packet;
        size_t len = sizeof(packet);
        readSocket(cpuHandle->gdbFields.connectFd, &packet, len);
        return packet;
    }
}

void acaGdbstubPutcharStub(char data, void *usrData) {
    rv32iHart *cpuHandle = (rv32iHart *)usrData;
    writeSocket(cpuHandle->gdbFields.connectFd, (const char *)&data,
                sizeof(char));
}

void acaGdbstubProcessBreakpointStub(int type, size_t addr, void *usrData) {
    rv32iHart *cpuHandle = (rv32iHart *)usrData;
    cpuHandle->gdbFields.breakAddr = (u32)addr;
    cpuHandle->gdbFields.gdbFlags.dbgBreak = 1;
    return;
}

void acaGdbstubKillSessionStub(void *usrData) {
    rv32iHart *cpuHandle = (rv32iHart *)usrData;
    cpuHandle->endTime = clock();
    printf(LOG_LINE_BREAK);
    cleanupSimulator(cpuHandle);
    exit(0);
}
