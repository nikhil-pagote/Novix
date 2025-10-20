#!/bin/bash
set -xue
clear

QEMU=qemu-system-riscv64

# Using Clang (original)
# CC=clang
# CFLAGS="-std=c11 -O2 -g3 -Wall -Wextra --target=riscv64-unknown-elf \
#     -fno-stack-protector -ffreestanding -nostdlib -mcmodel=medany -Iinclude -I../include"

# Using Zig
ZIG=/opt/zig/zig
TARGET=riscv64-freestanding
CFLAGS="-std=c11 -O2 -g -Wall -Wextra \
    -fno-stack-protector -ffreestanding -nostdlib -mcmodel=medany -Iinclude"
LDFLAGS="-Wl,--entry=boot"

mkdir -p bin
rm -f bin/kernel.elf bin/kernel.map

echo "=== Build kernel ==="
# Clang version:
# $CC $CFLAGS -Wl,-Tkernel.ld -Wl,-Map=bin/kernel.map -o bin/kernel.elf \
#     boot/boot.c \
#     kernel/kernel.c

# Zig version:
$ZIG cc $CFLAGS $LDFLAGS -target $TARGET -T kernel.ld -o bin/kernel.elf \
    boot/boot.c \
    kernel/kernel.c \
    kernel/string.c \
    kernel/common.c \
    kernel/sbi.c \
    kernel/uart.c \
    kernel/test.c

echo "=== Start QEMU ==="
$QEMU -machine virt \
    -m 512M \
    -nographic \
    -bios sbi/opensbi-riscv64-generic-fw_dynamic.bin \
    -kernel bin/kernel.elf \
    --no-reboot