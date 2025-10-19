#!/bin/bash
set -e

echo "======================================="
echo "   Novix Tutorial Setup Script 🚀"
echo "   Running in Dev Container"
echo "======================================="

# Use container-appropriate paths
PROJECT_DIR=/home/vscode/projects/riscv-os64
RISCV_DIR=/home/vscode/opt/riscv

echo ">>> Step 1: Install all required development packages"
echo ">>> Installing after container start to avoid Ubuntu mirror issues during build"
export DEBIAN_FRONTEND=noninteractive

# Update package lists with retries
echo "Updating package lists..."
for i in {1..5}; do
    sudo apt --fix-broken install
    sudo apt-get update && break || { echo "Retry $i/5..."; sleep 10; }
done

# Install packages in smaller groups with retries to handle transient failures
echo "Installing build tools..."
for i in {1..3}; do
    sudo apt --fix-broken install
    sudo apt-get install -y --fix-missing \
        autoconf automake autotools-dev build-essential make cmake git && break || sleep 10
done

echo "Installing compiler tools..."
for i in {1..3}; do
    sudo apt --fix-broken install
    sudo apt-get install -y --fix-missing \
        gcc g++ clang llvm lld gawk bison flex && break || sleep 10
done

echo "Installing libraries..."
for i in {1..3}; do
    sudo apt --fix-broken install
    sudo apt-get install -y --fix-missing \
        libmpc-dev libmpfr-dev libgmp-dev zlib1g-dev libexpat-dev && break || sleep 10
done

echo "Installing additional tools..."
for i in {1..3}; do
    sudo apt --fix-broken install
    sudo apt-get install -y --fix-missing \
        texinfo gperf libtool patchutils bc python3 python3-pip gdb-multiarch && break || sleep 10
done

echo "Installing QEMU and socat (may take longer)..."
for i in {1..3}; do
    sudo apt --fix-broken install
    sudo apt-get install -y --fix-missing socat qemu-system-misc && break || { echo "Retry $i/3..."; sleep 15; }
done

echo ">>> Step 2: Install Zig 0.16.0-dev"
if [ ! -d "/opt/zig" ]; then
    echo "Downloading and installing Zig..."
    cd /tmp
    wget https://ziglang.org/builds/zig-x86_64-linux-0.16.0-dev.747+493ad58ff.tar.xz
    sudo tar -xf zig-x86_64-linux-0.16.0-dev.747+493ad58ff.tar.xz -C /opt
    sudo mv /opt/zig-x86_64-linux-0.16.0-dev.747+493ad58ff /opt/zig
    sudo chmod -R 755 /opt/zig
    rm zig-x86_64-linux-0.16.0-dev.747+493ad58ff.tar.xz
fi

echo ">>> Step 3: Verify installations"
zig version || echo "Warning: Zig not found"
gcc --version | head -n1
clang --version | head -n1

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
  echo "export PATH=$RISCV_DIR/bin:/opt/zig:\$PATH" >> /home/vscode/.bashrc
fi
export PATH=$RISCV_DIR/bin:/opt/zig:$PATH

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