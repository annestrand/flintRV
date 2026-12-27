cmake_minimum_required(VERSION 3.16)

if (POLICY CMP0144)
    cmake_policy(SET CMP0144 NEW)
endif()
if (POLICY CMP0225)
    cmake_policy(SET CMP0225 NEW)
endif()

project(flintRV)

find_package(verilator HINTS $ENV{VERILATOR_ROOT})
find_package(Python COMPONENTS Interpreter REQUIRED)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

# User adjustable vars/options
# ---------------------------------------------------------------------------------------------------------------------
set(RISCV_TOOLCHAIN_TRIPLE "riscv64-unknown-elf" CACHE STRING "RISC-V cross-compiler GCC triplet prefix value")
set(EXTERN_PROJECT_GENERATOR "Ninja" CACHE STRING "Generator for external projects (i.e. riscv cross compilation)")
# ---------------------------------------------------------------------------------------------------------------------
option(GDBLOG OFF)
option(BUILD_SOC OFF)
option(BUILD_TESTS OFF)
option(BUILD_HELLO_WORLD OFF)
# ---------------------------------------------------------------------------------------------------------------------

set(CMAKE_MODULE_PATH "${CMAKE_SOURCE_DIR}/cmake" ${CMAKE_MODULE_PATH})
include(AddMultiTargetComponent)

# Generate C/C++ header of types.vh
add_custom_command(
    OUTPUT ${CMAKE_BINARY_DIR}/types.h
    COMMAND ${Python_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts/types_vh_to_h.py
        ${CMAKE_SOURCE_DIR}/rtl/types.vh
        ${CMAKE_BINARY_DIR}/types.h
    DEPENDS
        ${CMAKE_SOURCE_DIR}/rtl/types.vh
        ${CMAKE_SOURCE_DIR}/scripts/types_vh_to_h.py
    VERBATIM
)
add_custom_target(typesVh ALL DEPENDS ${CMAKE_BINARY_DIR}/types.h)

# Simulation utils
add_library(sim_utils ${CMAKE_SOURCE_DIR}/sim/common/utils.cc)
target_include_directories(sim_utils PRIVATE
    ${CMAKE_BINARY_DIR}
    ${CMAKE_SOURCE_DIR}/sim
)
add_dependencies(sim_utils typesVh)

# ACA single-header libraries (implementation translation units)
add_library(aca_argparse STATIC ${CMAKE_SOURCE_DIR}/external/aca/aca_argparse.cpp)
target_include_directories(aca_argparse PUBLIC ${CMAKE_SOURCE_DIR}/external)
add_library(aca_gdbstub STATIC ${CMAKE_SOURCE_DIR}/external/aca/aca_gdbstub.cpp)
target_include_directories(aca_gdbstub PUBLIC ${CMAKE_SOURCE_DIR}/external)

# C-based functional RV32I simulator
add_executable(risa
    ${CMAKE_SOURCE_DIR}/sim/risa/main.cc
    ${CMAKE_SOURCE_DIR}/sim/risa/risa.cc
    ${CMAKE_SOURCE_DIR}/sim/risa/socket.cc
    ${CMAKE_SOURCE_DIR}/sim/risa/handlers.cc
    ${CMAKE_SOURCE_DIR}/sim/risa/gdbserver.cc
)
target_include_directories(risa PUBLIC
    ${CMAKE_BINARY_DIR}
    ${CMAKE_SOURCE_DIR}/sim
    ${CMAKE_SOURCE_DIR}/external
)
if (WIN32 OR MINGW)
    target_link_libraries(risa PRIVATE wsock32 ws2_32)
    target_compile_options(risa PUBLIC /W3)
    target_compile_options(risa PUBLIC /WX)
else ()
    target_link_libraries(risa PRIVATE ${CMAKE_DL_LIBS})
    target_compile_options(risa PUBLIC -Wall)
    target_compile_options(risa PUBLIC -Werror)
endif()
if (GDBLOG)
    target_compile_definitions(risa PRIVATE GDBLOG)
endif()
target_link_libraries(risa PRIVATE
    sim_utils
    aca_argparse
    aca_gdbstub
)
add_subdirectory(${CMAKE_SOURCE_DIR}/examples/risa_handler)

# Verilated core
add_library(flintRV_lib STATIC ${CMAKE_SOURCE_DIR}/sim/flintRV/flintRV.cc)
target_include_directories(flintRV_lib PRIVATE ${CMAKE_SOURCE_DIR}/sim)

# CLI verilated simulation driver
add_executable(flintRV ${CMAKE_SOURCE_DIR}/sim/flintRV/main.cc)
target_include_directories(flintRV PRIVATE
    ${CMAKE_BINARY_DIR}
    ${CMAKE_SOURCE_DIR}/sim
    ${CMAKE_SOURCE_DIR}/external
)
target_link_libraries(flintRV PRIVATE
    flintRV_lib
    sim_utils
    aca_argparse
)

# Build RISC-V test sources (CLI GoogleTest driver)
if (BUILD_TESTS)
    set(BUILD_GMOCK OFF CACHE BOOL "" FORCE)
    set(INSTALL_GTEST OFF CACHE BOOL "" FORCE)
    if (MSVC)
        set(gtest_force_shared_crt ON CACHE BOOL "" FORCE)
    endif()
    add_subdirectory(${CMAKE_SOURCE_DIR}/external/googletest)

    add_multi_target_component(tests basic ${RISCV_TOOLCHAIN_TRIPLE} ${EXTERN_PROJECT_GENERATOR})
    add_multi_target_component(tests algorithms ${RISCV_TOOLCHAIN_TRIPLE} ${EXTERN_PROJECT_GENERATOR})
    add_multi_target_component(external riscv-tests ${RISCV_TOOLCHAIN_TRIPLE} ${EXTERN_PROJECT_GENERATOR})
    add_multi_target_component(examples hello_world ${RISCV_TOOLCHAIN_TRIPLE} ${EXTERN_PROJECT_GENERATOR})

    add_executable(flintRV_tests
        ${CMAKE_SOURCE_DIR}/tests/main.cc
        ${CMAKE_SOURCE_DIR}/tests/test_unit.cc
        ${CMAKE_SOURCE_DIR}/tests/test_basic.cc
        ${CMAKE_SOURCE_DIR}/tests/test_functional.cc
        ${CMAKE_SOURCE_DIR}/tests/test_algorithms.cc
    )
    target_include_directories(flintRV_tests PRIVATE
        ${CMAKE_BINARY_DIR}
        ${CMAKE_BINARY_DIR}/${RISCV_TOOLCHAIN_TRIPLE}/basic
        ${CMAKE_BINARY_DIR}/${RISCV_TOOLCHAIN_TRIPLE}/algorithms
        ${CMAKE_BINARY_DIR}/${RISCV_TOOLCHAIN_TRIPLE}/riscv-tests
        ${CMAKE_SOURCE_DIR}/sim
        ${CMAKE_SOURCE_DIR}/external
    )
    target_link_libraries(flintRV_tests PRIVATE
        flintRV_lib
        GTest::gtest
        ${CMAKE_DL_LIBS}
        sim_utils
    )
    add_dependencies(flintRV_tests
        typesVh
        flintRV_lib
        basic-${RISCV_TOOLCHAIN_TRIPLE}
        algorithms-${RISCV_TOOLCHAIN_TRIPLE}
        riscv-tests-${RISCV_TOOLCHAIN_TRIPLE}
    )
endif ()

# Build example SoC firmware
if (BUILD_SOC)
    add_multi_target_component(examples flintRVsoc ${RISCV_TOOLCHAIN_TRIPLE} ${EXTERN_PROJECT_GENERATOR})
endif()

# Verilate simulation wrapper (and the flintRV RTL hierarchy it instantiates)
set(VERILATOR_TRACE_ARG TRACE)
if (verilator_VERSION VERSION_GREATER_EQUAL 5.036)
    set(VERILATOR_TRACE_ARG TRACE_VCD)
endif()
verilate(flintRV_lib
    SOURCES ${CMAKE_SOURCE_DIR}/sim/flintRV/flintRV_sim_top.v
    INCLUDE_DIRS ${CMAKE_SOURCE_DIR}/rtl
    ${VERILATOR_TRACE_ARG}
)
# Standalone unit models for unit tests
verilate(flintRV_lib SOURCES ${CMAKE_SOURCE_DIR}/rtl/ALU.v INCLUDE_DIRS ${CMAKE_SOURCE_DIR}/rtl ${VERILATOR_TRACE_ARG})
verilate(flintRV_lib SOURCES ${CMAKE_SOURCE_DIR}/rtl/ControlUnit.v INCLUDE_DIRS ${CMAKE_SOURCE_DIR}/rtl ${VERILATOR_TRACE_ARG})
verilate(flintRV_lib SOURCES ${CMAKE_SOURCE_DIR}/rtl/DualPortRam.v INCLUDE_DIRS ${CMAKE_SOURCE_DIR}/rtl ${VERILATOR_TRACE_ARG})
verilate(flintRV_lib SOURCES ${CMAKE_SOURCE_DIR}/rtl/ImmGen.v INCLUDE_DIRS ${CMAKE_SOURCE_DIR}/rtl ${VERILATOR_TRACE_ARG})
verilate(flintRV_lib SOURCES ${CMAKE_SOURCE_DIR}/rtl/Regfile.v INCLUDE_DIRS ${CMAKE_SOURCE_DIR}/rtl ${VERILATOR_TRACE_ARG})
