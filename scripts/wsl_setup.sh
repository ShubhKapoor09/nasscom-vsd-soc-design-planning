#!/usr/bin/env bash
# One-time system setup for the labs on WSL Ubuntu 24.04.
# Installs Docker (for the OpenLANE container), Magic, ngspice, git, GitHub CLI
# and the helpers used to produce screenshots/plots headlessly.
# Run either as a normal user with sudo, or as root:  wsl -u root -- env TARGET_USER=<you> bash wsl_setup.sh
set -euo pipefail

SUDO=""; [ "$(id -u)" -ne 0 ] && SUDO="sudo"
TARGET_USER="${TARGET_USER:-${SUDO_USER:-$USER}}"

$SUDO apt-get update
$SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y \
  docker.io make git gh python3-venv python3-pip python3-matplotlib \
  magic ngspice imagemagick netpbm tcsh m4 csh

$SUDO usermod -aG docker "$TARGET_USER"
$SUDO systemctl enable --now docker

echo
echo "Setup finished. Versions:"
docker --version; magic --version 2>/dev/null || true; ngspice --version 2>/dev/null | head -2 || true; gh --version | head -1
