# RISC-V OS Development Container

This devcontainer provides a complete development environment for RISC-V OS development based on the Novix tutorial.

## What's Included

- **Base**: Ubuntu 22.04 LTS
- **RISC-V Toolchain**: Complete RISC-V GNU toolchain (rv64gc)
- **Development Tools**: GCC, Clang, LLVM, GDB, QEMU
- **VS Code Extensions**: 
  - C/C++ Tools
  - CMake Tools
  - Python
  - Hex Editor
  - Debug tools
  - Code Runner

## Getting Started

1. **Prerequisites**:
   - Install [VS Code](https://code.visualstudio.com/)
   - Install the [Dev Containers extension](https://marketplace.visualstudio.com/items?itemName=ms-vscode-remote.remote-containers)
   - Install [Docker Desktop](https://www.docker.com/products/docker-desktop/)

2. **Open in Container**:
   - Open this folder in VS Code
   - When prompted, click "Reopen in Container"
   - Or use Command Palette: `Dev Containers: Reopen in Container`

3. **First Time Setup**:
   - The container will automatically build and run the setup script
   - This process may take 30-60 minutes (building RISC-V toolchain)
   - The RISC-V project will be created at `/home/vscode/projects/riscv-os64`

## Container Details

- **User**: `vscode` (non-root with sudo access)
- **Workspace**: `/workspaces/novix-video-tutorial`
- **Project Location**: `/home/vscode/projects/riscv-os64`
- **RISC-V Toolchain**: `/home/vscode/opt/riscv`

## Development Workflow

After the container starts:

1. Navigate to the project directory:
   ```bash
   cd /home/vscode/projects/riscv-os64
   ```

2. The RISC-V toolchain will be in your PATH:
   ```bash
   riscv64-unknown-elf-gcc --version
   ```

3. Use QEMU for testing:
   ```bash
   qemu-system-riscv64 --version
   ```

## Troubleshooting

- **Long build time**: The RISC-V toolchain compilation is CPU-intensive and can take significant time
- **Permission issues**: All files should be owned by the `vscode` user
- **Path issues**: Restart the terminal if the RISC-V tools aren't in PATH

## Manual Setup

If you prefer to run the original setup script on your host system instead of using the container, you can run:

```bash
./novix_tutorial_setup.sh
```