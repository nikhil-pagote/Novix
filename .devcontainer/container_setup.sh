#!/bin/bash
set -e

echo "======================================="
echo "   Novix Tutorial Setup Script 🚀"
echo "   Running in Dev Container"
echo "======================================="

# Use container-appropriate paths
# PROJECT_DIR=/home/vscode/projects/riscv-os64
PROJECT_DIR=/workspaces/novix-video-tutorial
RISCV_DIR=/home/vscode/opt/riscv
ZIG_DIR=~/zig

echo ">>> Step 1: Packages already installed via Dockerfile"

echo ">>> Step 2: VSCode extensions will be installed automatically by devcontainer"

echo ">>> Step 4: Build RISC-V toolchain"
mkdir -p /home/vscode/opt
if [ ! -d "$RISCV_DIR" ]; then
  cd /home/vscode
  git clone https://github.com/riscv/riscv-gnu-toolchain.git
  cd riscv-gnu-toolchain
  ./configure --prefix=$RISCV_DIR --with-arch=rv64gc --with-abi=lp64d
  make -j$(nproc)
fi

echo ">>> Step 5: Update PATH"
if ! grep -q "$RISCV_DIR/bin" /home/vscode/.bashrc; then
  echo "export PATH=$RISCV_DIR/bin:$ZIG_DIR:\$PATH" >> /home/vscode/.bashrc
fi
export PATH=$RISCV_DIR/bin:$ZIG_DIR:$PATH

echo ">>> Step 6: Create project directory on $PROJECT_DIR"
mkdir -p $PROJECT_DIR
cd $PROJECT_DIR

echo ">>> Step 7: Create a basic directory structure"
mkdir -p .vscode bin boot docs fs include kernel sbi scripts servers/init/include servers/windows/include user/bin user/include user/lib

echo ">>> Step 8: Download OpenSBI"
cd sbi
# curl -LO https://github.com/qemu/qemu/raw/v8.0.4/pc-bios/opensbi-riscv64-generic-fw_dynamic.bin
curl -LO https://github.com/qemu/qemu/raw/v10.1.1/pc-bios/opensbi-riscv64-generic-fw_dynamic.bin
cd ..

# Fix ownership
chown -R vscode:vscode /home/vscode

echo ">>> Setup complete! 🎉"
echo "Project is in: $PROJECT_DIR"
echo ">>> Container setup finished!"