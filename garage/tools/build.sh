#!/bin/bash
# build.sh [pc|nac]... - compiles the reader: for this PC (tests with logs) and for the NAC (static, no libraries needed)
set -e
cd "$(dirname "$0")/.."
zig=${ZIG:-zig}          # zig 0.14.1
flags="-std=gnu11 -O2 -Wall -Wextra -Wno-unused-parameter -Wno-unused-function"
for what in ${*:-pc nac}; do
    case $what in
        pc)  "$zig" cc $flags -DPC_TEST -o tests/garaged.exe reader/garaged.c ;;
        nac) "$zig" cc -target arm-linux-musleabihf -mcpu=cortex_a9 -static -s $flags -o car/bin/garaged reader/garaged.c ;;
    esac
done
ls -la tests/garaged.exe car/bin/garaged 2>/dev/null | awk '{print $5, $9}'
