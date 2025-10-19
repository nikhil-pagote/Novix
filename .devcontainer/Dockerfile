FROM mcr.microsoft.com/devcontainers/base:ubuntu-22.04

# Avoid prompts from apt
ENV DEBIAN_FRONTEND=noninteractive

# Only install the most basic packages that are unlikely to fail
# Everything else will be installed in the post-create script
RUN apt-get update && apt-get install -y --no-install-recommends \
    curl \
    wget \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# Set environment variables
ENV HOME=/home/vscode
ENV SHELL=/bin/bash

# Reset DEBIAN_FRONTEND
ENV DEBIAN_FRONTEND=dialog

# Set default user (vscode user already exists in base image)
USER vscode