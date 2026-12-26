// Copyright (c) 2022 - present, Austin Annestrand.
// Licensed under the MIT License (see LICENSE file).

`ifndef TYPES_VH
`define TYPES_VH

/*
    Major opcode map (RV32I):
    Taken from:
        “The RISC-V Instruction Set Manual, Volume I: User-Level ISA, Document Version 20191213”,
        Editors Andrew Waterman and Krste Asanovi´c, RISC-V Foundation, December 2019.
        (Table 24.1: RISC-V base opcode map, inst[1:0]=11)
*/
// _____________________________________________________________________________________________________________
// inst[4:2]    | 000    | 001      | 010      | 011      | 100    | 101      | 110            | 111   | (> 32b)
// inst[6:5] 00 | LOAD   | LOAD-FP  | custom-0 | MISC-MEM | OP-IMM | AUIPC    | OP-IMM-32      | 48b   |
//           01 | STORE  | STORE-FP | custom-1 | AMO      | OP     | LUI      | OP-32          | 64b   |
//           10 | MADD   | MSUB     | NMSUB    | NMADD    | OP-FP  | reserved | custom-2/rv128 | 48b   |
//           11 | BRANCH | JALR     | reserved | JAL      | SYSTEM | reserved | custom-3/rv128 | ≥ 80b |
// _____________________________________________________________________________________________________________
// NOTE: Lower 2 bits of RV32 instruction "instr[1:0]" is unused - reserved for compressed (RV32C) instruction encoding
// ----------------------------------
`define OP_MAP_LOAD         5'b00000
`define OP_MAP_LOAD_FP      5'b00001
`define OP_MAP_CUSTOM_0     5'b00010 // Free space
`define OP_MAP_MISC_MEM     5'b00011
`define OP_MAP_OP_IMM       5'b00100
`define OP_MAP_AUIPC        5'b00101
`define OP_MAP_OP_IMM_32    5'b00110
// ----------------------------------
`define OP_MAP_STORE        5'b01000
`define OP_MAP_STORE_FP     5'b01001
`define OP_MAP_CUSTOM_1     5'b01010 // Free space
`define OP_MAP_AMO          5'b01011
`define OP_MAP_OP           5'b01100
`define OP_MAP_LUI          5'b01101
`define OP_MAP_OP_32        5'b01110
// ----------------------------------
`define OP_MAP_MADD         5'b10000
`define OP_MAP_MSUB         5'b10001
`define OP_MAP_NMSUB        5'b10010
`define OP_MAP_NMADD        5'b10011
`define OP_MAP_OP_FP        5'b10100
`define OP_MAP_RESERVED_1   5'b10101
`define OP_MAP_CUSTOM_2     5'b10110 // Free space (NOTE: This space is only available if NOT using RV128)
// ----------------------------------
`define OP_MAP_BRANCH       5'b11000
`define OP_MAP_JALR         5'b11001
`define OP_MAP_RESERVED_2   5'b11010
`define OP_MAP_JAL          5'b11011
`define OP_MAP_SYSTEM       5'b11100
`define OP_MAP_RESERVED_3   5'b11101
`define OP_MAP_CUSTOM_3     5'b11110 // Free space (NOTE: This space is only available if NOT using RV128)
// ----------------------------------

// Instruction fields       x[a:b]
`define OPCODE(x)           x[6:0]
`define OPCODE_RV32(x)      x[6:2]
`define RD(x)               x[11:7]
`define FUNCT3(x)           x[14:12]
`define RS1(x)              x[19:15]
`define RS2(x)              x[24:20]
`define FUNCT7(x)           x[31:25]
`define IMM_11_0(x)         x[31:20]

// Control signal fields    x[a:b]
`define CTRL_JMP(x)         x[0:0]
`define CTRL_BRA(x)         x[1:1]
`define CTRL_MEM2REG(x)     x[2:2]
`define CTRL_REG_W(x)       x[3:3]
`define CTRL_MEM_W(x)       x[4:4]
`define CTRL_EXEC_B(x)      x[5:5]
`define CTRL_EXEC_A(x)      x[6:6]
`define CTRL_ALU_OP(x)      x[11:7]
`define CTRL_ECALL(x)       x[12:12]
`define CTRL_EBREAK(x)      x[13:13]

// RV32I Opcode types
`define R                   7'b0110011
`define I_JUMP              7'b1100111
`define I_LOAD              7'b0000011
`define I_ARITH             7'b0010011
`define I_SYS               7'b1110011
`define I_FENCE             7'b0001111
`define S                   7'b0100011
`define B                   7'b1100011
`define U_LUI               7'b0110111
`define U_AUIPC             7'b0010111
`define J                   7'b1101111

// EXEC operand select
`define REG                 1'b0
`define PC                  1'b1
`define IMM                 1'b1

// Bool bit macros
`define TRUE                1'b1
`define FALSE               1'b0

// ALU Operation Types
`define ALU_OP_ADD          5'b00000
`define ALU_OP_PASSB        5'b00001
`define ALU_OP_ADD4A        5'b00010
`define ALU_OP_XOR          5'b00011
`define ALU_OP_SRL          5'b00100
`define ALU_OP_SRA          5'b00101
`define ALU_OP_OR           5'b00110
`define ALU_OP_AND          5'b00111
`define ALU_OP_SUB          5'b01000
`define ALU_OP_SLL          5'b01001
`define ALU_OP_EQ           5'b01010
`define ALU_OP_NEQ          5'b01011
`define ALU_OP_SLT          5'b01100
`define ALU_OP_SLTU         5'b01101
`define ALU_OP_SGTE         5'b01110
`define ALU_OP_SGTEU        5'b01111

// Control Memory values (format: { BRK | SYS | ALU_OP | FMT_CTRL })
// Also converted into C++ constants in types.h for the unit tests.
`define CTRL_MEM_LUI            14'b00000010101000
`define CTRL_MEM_AUIPC          14'b00000001101000
`define CTRL_MEM_JAL            14'b00000101001001
`define CTRL_MEM_JALR           14'b00000101001001
`define CTRL_MEM_BEQ            14'b00010100000010
`define CTRL_MEM_BNE            14'b00010110000010
`define CTRL_MEM_BLT            14'b00011000000010
`define CTRL_MEM_BGE            14'b00011100000010
`define CTRL_MEM_BLTU           14'b00011010000010
`define CTRL_MEM_BGEU           14'b00011110000010
`define CTRL_MEM_LB             14'b00000000101100
`define CTRL_MEM_LH             14'b00000000101100
`define CTRL_MEM_LW             14'b00000000101100
`define CTRL_MEM_LBU            14'b00000000101100
`define CTRL_MEM_LHU            14'b00000000101100
`define CTRL_MEM_SB             14'b00000000110000
`define CTRL_MEM_SH             14'b00000000110000
`define CTRL_MEM_SW             14'b00000000110000
`define CTRL_MEM_ADDI           14'b00000000101000
`define CTRL_MEM_SLTI           14'b00011000101000
`define CTRL_MEM_SLTIU          14'b00011010101000
`define CTRL_MEM_XORI           14'b00000110101000
`define CTRL_MEM_ORI            14'b00001100101000
`define CTRL_MEM_ANDI           14'b00001110101000
`define CTRL_MEM_SLLI           14'b00010010101000
`define CTRL_MEM_SRLI           14'b00001000101000
`define CTRL_MEM_SRAI           14'b00001010101000
`define CTRL_MEM_ADD            14'b00000000001000
`define CTRL_MEM_SUB            14'b00010000001000
`define CTRL_MEM_SLL            14'b00010010001000
`define CTRL_MEM_SLT            14'b00011000001000
`define CTRL_MEM_SLTU           14'b00011010001000
`define CTRL_MEM_XOR            14'b00000110001000
`define CTRL_MEM_SRL            14'b00001000001000
`define CTRL_MEM_SRA            14'b00001010001000
`define CTRL_MEM_OR             14'b00001100001000
`define CTRL_MEM_AND            14'b00001110001000
`define CTRL_MEM_FENCE          14'b00000000100000
`define CTRL_MEM_ECALL          14'b01000000100000
`define CTRL_MEM_INVALID        14'b10000000000000

`endif /* TYPES_VH */
