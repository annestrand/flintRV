// Copyright (c) 2022 - present, Austin Annestrand.
// Licensed under the MIT License (see LICENSE file).

`include "types.vh"

module ControlUnit (
    input       [4:0]       i_opcode,
    input       [2:0]       i_funct3,
    /* verilator lint_off UNUSED */
    input       [6:0]       i_funct7,
    /* verilator lint_on UNUSED */
    output      [13:0]      o_ctrlSigs
);
    // Control Memory values (defined in types.vh so C++ tests can share them)
    localparam
        LUI     = `CTRL_MEM_LUI,
        AUIPC   = `CTRL_MEM_AUIPC,
        JAL     = `CTRL_MEM_JAL,
        JALR    = `CTRL_MEM_JALR,
        BEQ     = `CTRL_MEM_BEQ,
        BNE     = `CTRL_MEM_BNE,
        BLT     = `CTRL_MEM_BLT,
        BGE     = `CTRL_MEM_BGE,
        BLTU    = `CTRL_MEM_BLTU,
        BGEU    = `CTRL_MEM_BGEU,
        LB      = `CTRL_MEM_LB,
        LH      = `CTRL_MEM_LH,
        LW      = `CTRL_MEM_LW,
        LBU     = `CTRL_MEM_LBU,
        LHU     = `CTRL_MEM_LHU,
        SB      = `CTRL_MEM_SB,
        SH      = `CTRL_MEM_SH,
        SW      = `CTRL_MEM_SW,
        ADDI    = `CTRL_MEM_ADDI,
        SLTI    = `CTRL_MEM_SLTI,
        SLTIU   = `CTRL_MEM_SLTIU,
        XORI    = `CTRL_MEM_XORI,
        ORI     = `CTRL_MEM_ORI,
        ANDI    = `CTRL_MEM_ANDI,
        SLLI    = `CTRL_MEM_SLLI,
        SRLI    = `CTRL_MEM_SRLI,
        SRAI    = `CTRL_MEM_SRAI,
        ADD     = `CTRL_MEM_ADD,
        SUB     = `CTRL_MEM_SUB,
        SLL     = `CTRL_MEM_SLL,
        SLT     = `CTRL_MEM_SLT,
        SLTU    = `CTRL_MEM_SLTU,
        XOR     = `CTRL_MEM_XOR,
        SRL     = `CTRL_MEM_SRL,
        SRA     = `CTRL_MEM_SRA,
        OR      = `CTRL_MEM_OR,
        AND     = `CTRL_MEM_AND,
        FENCE   = `CTRL_MEM_FENCE,
        ECALL   = `CTRL_MEM_ECALL,
        INVALID = `CTRL_MEM_INVALID;

    reg[13:0] cm_out;
    reg[13:0] funct_cm_out;

    // Control Unit decoding
    always @(*) begin
        casez ({i_funct3, i_opcode})
            {3'b???, `OP_MAP_LUI}       : cm_out = LUI;
            {3'b???, `OP_MAP_AUIPC}     : cm_out = AUIPC;
            {3'b???, `OP_MAP_JAL}       : cm_out = JAL;
            {3'b???, `OP_MAP_JALR}      : cm_out = JALR;
            {3'b000, `OP_MAP_LOAD}      : cm_out = LB;
            {3'b001, `OP_MAP_LOAD}      : cm_out = LH;
            {3'b010, `OP_MAP_LOAD}      : cm_out = LW;
            {3'b100, `OP_MAP_LOAD}      : cm_out = LBU;
            {3'b101, `OP_MAP_LOAD}      : cm_out = LHU;
            {3'b000, `OP_MAP_STORE}     : cm_out = SB;
            {3'b001, `OP_MAP_STORE}     : cm_out = SH;
            {3'b010, `OP_MAP_STORE}     : cm_out = SW;
            {3'b000, `OP_MAP_BRANCH}    : cm_out = BEQ;
            {3'b001, `OP_MAP_BRANCH}    : cm_out = BNE;
            {3'b100, `OP_MAP_BRANCH}    : cm_out = BLT;
            {3'b101, `OP_MAP_BRANCH}    : cm_out = BGE;
            {3'b110, `OP_MAP_BRANCH}    : cm_out = BLTU;
            {3'b111, `OP_MAP_BRANCH}    : cm_out = BGEU;
            {3'b000, `OP_MAP_OP_IMM}    : cm_out = ADDI;
            {3'b010, `OP_MAP_OP_IMM}    : cm_out = SLTI;
            {3'b011, `OP_MAP_OP_IMM}    : cm_out = SLTIU;
            {3'b100, `OP_MAP_OP_IMM}    : cm_out = XORI;
            {3'b110, `OP_MAP_OP_IMM}    : cm_out = ORI;
            {3'b111, `OP_MAP_OP_IMM}    : cm_out = ANDI;
            {3'b001, `OP_MAP_OP_IMM}    : cm_out = SLLI;
            {3'b101, `OP_MAP_OP_IMM}    : cm_out = i_funct7[5] ? SRAI : SRLI;
            {3'b000, `OP_MAP_SYSTEM}    : cm_out = ECALL;
            {3'b000, `OP_MAP_MISC_MEM}  : cm_out = FENCE;
            default                     : cm_out = INVALID;
        endcase
        // Funct Control Unit decoding
        case (i_funct3)
            3'b000  : funct_cm_out = i_funct7[5] ? SUB : ADD;
            3'b001  : funct_cm_out = SLL;
            3'b010  : funct_cm_out = SLT;
            3'b011  : funct_cm_out = SLTU;
            3'b100  : funct_cm_out = XOR;
            3'b101  : funct_cm_out = i_funct7[5] ? SRA : SRL;
            3'b110  : funct_cm_out = OR;
            3'b111  : funct_cm_out = AND;
            default : funct_cm_out = INVALID;
        endcase
    end

    // Output logic
    wire fcm_sel        = i_opcode == `OP_MAP_OP; // (i.e. RV32I R-type)
    assign o_ctrlSigs   = fcm_sel ? funct_cm_out : cm_out;

endmodule
