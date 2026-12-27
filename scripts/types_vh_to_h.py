#!/usr/bin/env python3

# Copyright (c) 2022 - present, Austin Annestrand.
# Licensed under the MIT License (see LICENSE file).

import argparse
import re

def convert_types_vh(src):
    """Convert Verilog header defines into a C/C++ compatible header."""
    out = []
    for line in src.splitlines(keepends=True):
        # Skip function-like macro bodies and instruction/control bit-slice defines
        if "{" in line or "x[" in line:
            continue
        # Replace backticks with '#' and strip Verilog bit-widths (e.g. 5'b00000 -> 0b00000)
        line = line.replace("`", "#")
        line = re.sub(r"[0-9]*'", "0", line)
        out.append(line)
    return "".join(out)

def main():
    parser = argparse.ArgumentParser(
        description="Generate a C/C++ types.h header from the Verilog types.vh header."
    )
    parser.add_argument("input", help="Input Verilog header (rtl/types.vh)")
    parser.add_argument("output", help="Output C/C++ header (types.h)")
    args = parser.parse_args()

    with open(args.input, "r", encoding="utf-8", newline="") as src_fp:
        converted = convert_types_vh(src_fp.read())

    with open(args.output, "w", encoding="utf-8", newline="") as dst_fp:
        dst_fp.write(converted)

if __name__ == "__main__":
    main()
