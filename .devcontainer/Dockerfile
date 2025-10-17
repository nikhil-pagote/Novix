FROM ubuntu:22.04

# Avoid prompts from apt
ENV DEBIAN_FRONTEND=noninteractive

# Update and install basic system packages
RUN apt-get update && apt-get install -y \
    sudo \
    curl \
    wget \
    git \
    vim \
    nano \
    ca-certificates \
    gnupg \
    lsb-release \
    && rm -rf /var/lib/apt/lists/*

# Create a non-root user with sudo access
RUN useradd -m -s /bin/bash vscode && \
    echo "vscode ALL=(ALL) NOPASSWD:ALL" >> /etc/sudoers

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
    socat \
    qemu-system-misc \
    gdb-multiarch \
    && rm -rf /var/lib/apt/lists/*

# Set environment variables
ENV HOME=/home/vscode
ENV SHELL=/bin/bash

# Set the default working directory
WORKDIR /home/vscode

# Reset DEBIAN_FRONTEND
ENV DEBIAN_FRONTEND=dialog

# Set default user
USER vscode