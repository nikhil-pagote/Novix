FROM mcr.microsoft.com/devcontainers/base:ubuntu-22.04

# Avoid prompts from apt
ENV DEBIAN_FRONTEND=noninteractive

# Install development tools and dependencies needed for RISC-V toolchain
RUN apt-get update && apt-get install -y \
    autoconf \
    automake \
    autotools-dev \
    curl \
    libmpc-dev \
    libmpfr-dev \
    libgmp-dev \
    gawk \
    build-essential \
    bison \
    flex \
    texinfo \
    gperf \
    libtool \
    patchutils \
    bc \
    zlib1g-dev \
    libexpat-dev \
    clang \
    llvm \
    lld \
    make \
    cmake \
    git \
    python3 \
    python3-pip \
    gdb-multiarch \
    && rm -rf /var/lib/apt/lists/*

# Set environment variables
ENV HOME=/home/vscode
ENV SHELL=/bin/bash

# Reset DEBIAN_FRONTEND
ENV DEBIAN_FRONTEND=dialog

# Set default user (vscode user already exists in base image)
USER vscode

# Install Zig 0.16.0-dev
RUN wget https://ziglang.org/builds/zig-x86_64-linux-0.16.0-dev.747+493ad58ff.tar.xz \
    && tar -xvf zig-x86_64-linux-0.16.0-dev.747+493ad58ff.tar.xz \
    && rm zig-x86_64-linux-0.16.0-dev.747+493ad58ff.tar.xz \
    && mv zig-x86_64-linux-0.16.0-dev.747+493ad58ff zig

# Reset DEBIAN_FRONTEND
ENV DEBIAN_FRONTEND=dialog

# Set default user
USER vscode