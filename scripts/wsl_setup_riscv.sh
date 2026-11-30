#!/usr/bin/env bash
# Extra packages for the RISC-V system part: RISC-V GCC (bare metal) and Icarus Verilog.
# Run as root:  wsl -d Ubuntu -u root -- bash wsl_setup_riscv.sh
set -euo pipefail
SUDO=""; [ "$(id -u)" -ne 0 ] && SUDO="sudo"
$SUDO apt-get update
$SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y gcc-riscv64-unknown-elf binutils-riscv64-unknown-elf iverilog
echo
echo "RISC-V setup finished:"
riscv64-unknown-elf-gcc --version | head -1
iverilog -V 2>&1 | head -1
