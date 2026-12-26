// Copyright (c) 2022 - present, Austin Annestrand.
// Licensed under the MIT License (see LICENSE file).

// Simulation-only wrapper around the synthesizable flintRV core.
// Provides the C++ simulator/testbench with a narrow, ordinary port interface
// to the internal state it needs, keeping Verilator-specific metacomments out
// of the core RTL.
module flintRV_sim_top #(
    parameter XLEN               = 32,
    parameter INSTR_WIDTH        = 32,
    parameter REGFILE_ADDR_WIDTH = 5
) (
    input                       i_clk, i_rst, i_ifValid, i_memValid,
    input   [INSTR_WIDTH-1:0]   i_instr,
    input          [XLEN-1:0]   i_dataIn,
    output                      o_storeReq, o_loadReq,
    output         [XLEN-1:0]   o_pcOut, o_dataAddr, o_dataOut,

    // Debug/testbench interface
    input                       i_dbgWrEn,
    input   [REGFILE_ADDR_WIDTH-1:0] i_dbgAddr,
    input          [XLEN-1:0]   i_dbgWrData,
    output         [XLEN-1:0]   o_dbgRdData,
    output                      o_ebreak, o_ecall, o_pcJump,
    output               [2:0]  o_storeFunct3
);
    flintRV #(
        .XLEN(XLEN),
        .INSTR_WIDTH(INSTR_WIDTH),
        .REGFILE_ADDR_WIDTH(REGFILE_ADDR_WIDTH)
    ) dut (.*);

    // Pipeline status needed by the C++ simulator (EBREAK/ECALL emulation,
    // store width selection, and branch/jump halt detection).
    assign o_ebreak      = dut.p_ebreak[dut.EXEC];
    assign o_ecall       = dut.p_ecall[dut.WB];
    assign o_pcJump      = dut.pcJump;
    assign o_storeFunct3 = dut.p_funct3[dut.MEM];

    // Direct regfile access for test initialization/result inspection.
    assign o_dbgRdData   = dut.REGFILE_unit.RS1_PORT_RAM.ram[i_dbgAddr];

    always @(posedge i_clk) begin
        if (i_dbgWrEn) begin
            dut.REGFILE_unit.RS1_PORT_RAM.ram[i_dbgAddr] <= i_dbgWrData;
            dut.REGFILE_unit.RS2_PORT_RAM.ram[i_dbgAddr] <= i_dbgWrData;
        end
    end
endmodule
