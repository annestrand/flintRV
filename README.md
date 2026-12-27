# flintRV

<img src="https://annestrand.com/images/flintRV_logo.png" width="20%" align="right"/>

- RV32I ISA
- 4-stage in-order pipelined processor
- Simple RISC-V soft-core CPU aimed for use in FPGAs

## Prerequisites
- Python >= 3.6
- CMake >= 3.16 **(optional)**
- C++17 compiler (or greater) **(optional)**
- Verilator >= 4.028 **(optional)**
- GCC RISC-V compiler/cross-compiler toolchain **(optional)**

This repo uses git submodules - make sure to pull those first:

    git submodule update --init --recursive

## Generate flintRV core
There is a convenience script to generate a singular core/CPU RTL file to stdout:

    python3 ./scripts/core_gen.py [opts]

## Generate flintRV SoC
`flintRVsoc/` directory provides a very basic example SoC using the flintRV soft-cpu, to generate just the SoC: 

    python3 ./scripts/flintRVsoc_gen.py

To build Firmware as well as generate SoC:

    cmake -Bbuild -DBUILD_SOC=ON
    cmake --build build

- CPU specs
    - RV32I ISA
    - No interface protocol applied (i.e. using custom interfacing)
    - Pipelined (4-stages)
    - Static branch prediction (assume not taken)
- SoC specs
    - 1KB Instruction memory (pre-programmed in BRAM, readonly)
    - 1KB Data RAM
    - 1 Output pin (e.g. hello-world LED blink)

## Build [rISA](./sim/risa/README.md) and [flintRV](./sim/flintRV/README.md) simulators

    cmake -Bbuild
    cmake --build build

## Build Tests

    cmake -Bbuild -DBUILD_TESTS=ON
    cmake --build build
