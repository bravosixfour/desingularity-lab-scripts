#!/bin/bash
#===============================================================================
# Desingularity Lab - NVIDIA Driver Setup for Blackwell GPUs
# Supports: RTX 5090, RTX 5080, RTX PRO 6000 Blackwell
#
# Run this AFTER setup.sh --gpu and reboot
#
# Usage: curl -fsSL URL | sudo bash
#
# BLACKWELL GPUs REQUIRE:
#   - Driver 580+ with OPEN kernel modules (closed modules DO NOT work!)
#   - CUDA 13.0+ (bundled with driver)
#   - PyTorch 2.9+ with CUDA 12.8
#===============================================================================

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Blackwell requires 580-open - this is not optional
DRIVER_VERSION="580"

while [[ $# -gt 0 ]]; do
    case $1 in
        --help)
            echo "Desingularity Lab - Blackwell GPU Setup"
            echo ""
            echo "Supports: RTX 5090, RTX 5080, RTX PRO 6000 Blackwell"
            echo ""
            echo "Usage: sudo ./nvidia-setup.sh"
            echo ""
            echo "Installs:"
            echo "  - nvidia-driver-580-open (REQUIRED for Blackwell)"
            echo "  - CUDA 13.0 (bundled)"
            echo "  - NVIDIA Container Toolkit"
            echo ""
            exit 0
            ;;
        *)
            shift
            ;;
    esac
done

print_status() { echo -e "${BLUE}[*]${NC} $1"; }
print_success() { echo -e "${GREEN}[✓]${NC} $1"; }
print_warning() { echo -e "${YELLOW}[!]${NC} $1"; }
print_error() { echo -e "${RED}[✗]${NC} $1"; }

if [ "$EUID" -ne 0 ]; then
    print_error "Please run as root (sudo)"
    exit 1
fi

# Check if nouveau is blacklisted
if lsmod | grep -q nouveau; then
    print_error "Nouveau driver still loaded!"
    print_error "Run setup.sh --gpu first, then reboot"
    exit 1
fi

echo ""
echo "=============================================="
echo "   NVIDIA Driver Setup"
echo "=============================================="
echo ""

# Detect GPU
print_status "Detecting NVIDIA GPU..."
GPU_INFO=$(lspci | grep -i nvidia || true)
if [ -z "$GPU_INFO" ]; then
    print_error "No NVIDIA GPU detected!"
    exit 1
fi
echo "$GPU_INFO"
echo ""

# Create ZFS snapshot if available
if command -v zfs &> /dev/null; then
    print_status "Creating ZFS snapshot before driver install..."
    zfs snapshot rpool/ROOT/ubuntu@pre-nvidia-$(date +%Y%m%d-%H%M%S) 2>/dev/null || true
    print_success "Snapshot created"
fi

# Add NVIDIA driver PPA for latest drivers
print_status "Adding NVIDIA driver repository..."
add-apt-repository -y ppa:graphics-drivers/ppa
apt-get update -qq

# Install Blackwell driver - MUST use open kernel modules
print_status "Installing nvidia-driver-${DRIVER_VERSION}-open..."
print_warning "Blackwell GPUs REQUIRE open kernel modules (closed modules will fail!)"
apt-get install -y nvidia-driver-${DRIVER_VERSION}-open
print_success "nvidia-driver-${DRIVER_VERSION}-open installed"

# Install container toolkit for Docker
print_status "Installing NVIDIA Container Toolkit..."
curl -fsSL https://nvidia.github.io/libnvidia-container/gpgkey | gpg --dearmor -o /usr/share/keyrings/nvidia-container-toolkit-keyring.gpg
curl -s -L https://nvidia.github.io/libnvidia-container/stable/deb/nvidia-container-toolkit.list | \
    sed 's#deb https://#deb [signed-by=/usr/share/keyrings/nvidia-container-toolkit-keyring.gpg] https://#g' | \
    tee /etc/apt/sources.list.d/nvidia-container-toolkit.list
apt-get update -qq
apt-get install -y nvidia-container-toolkit
print_success "Container toolkit installed"

echo ""
echo "=============================================="
echo "   PyTorch Setup for Blackwell"
echo "=============================================="
echo ""
echo "After reboot, set up Python environment:"
echo ""
echo "  # Install Python 3.12"
echo "  sudo add-apt-repository -y ppa:deadsnakes/ppa"
echo "  sudo apt update"
echo "  sudo apt install -y python3.12 python3.12-venv python3.12-dev"
echo ""
echo "  # Create venv"
echo "  python3.12 -m venv ~/venv"
echo "  source ~/venv/bin/activate"
echo ""
echo "  # PyTorch with CUDA 12.8 (required for Blackwell)"
echo "  pip install torch torchvision torchaudio --index-url https://download.pytorch.org/whl/cu128"
echo ""

echo ""
echo "=============================================="
echo "   NVIDIA Setup Complete - REBOOT REQUIRED"
echo "=============================================="
echo ""
echo "After reboot, verify with:"
echo "  nvidia-smi"
echo ""
echo "Expected output for Blackwell GPUs:"
echo "  Driver: 580.x (open kernel modules)"
echo "  CUDA: 13.0"
echo ""

read -p "Reboot now? (y/n) " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    reboot
fi
