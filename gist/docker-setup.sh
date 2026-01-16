#!/bin/bash
#===============================================================================
# Desingularity Lab - Docker Setup
# 
# Usage: curl -fsSL URL | sudo bash
#===============================================================================

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m'

print_status() { echo -e "${BLUE}[*]${NC} $1"; }
print_success() { echo -e "${GREEN}[✓]${NC} $1"; }
print_error() { echo -e "${RED}[✗]${NC} $1"; }

if [ "$EUID" -ne 0 ]; then
    print_error "Please run as root (sudo)"
    exit 1
fi

# Get the actual user (not root)
ACTUAL_USER=${SUDO_USER:-$USER}

echo ""
echo "=============================================="
echo "   Docker Setup"
echo "=============================================="
echo ""

# Remove old versions
print_status "Removing old Docker versions (if any)..."
apt-get remove -y docker docker-engine docker.io containerd runc 2>/dev/null || true

# Install prerequisites
print_status "Installing prerequisites..."
apt-get update -qq
apt-get install -y -qq \
    ca-certificates \
    curl \
    gnupg \
    lsb-release

# Add Docker GPG key
print_status "Adding Docker repository..."
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
chmod a+r /etc/apt/keyrings/docker.gpg

# Add repository
echo \
  "deb [arch="$(dpkg --print-architecture)" signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
  "$(. /etc/os-release && echo "$VERSION_CODENAME")" stable" | \
  tee /etc/apt/sources.list.d/docker.list > /dev/null

# Install Docker
print_status "Installing Docker..."
apt-get update -qq
apt-get install -y -qq docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

# Add user to docker group
print_status "Adding $ACTUAL_USER to docker group..."
usermod -aG docker "$ACTUAL_USER"

# Enable and start Docker
systemctl enable docker
systemctl start docker

# Configure NVIDIA runtime if nvidia-container-toolkit is installed
if command -v nvidia-ctk &> /dev/null; then
    print_status "Configuring NVIDIA runtime for Docker..."
    nvidia-ctk runtime configure --runtime=docker
    systemctl restart docker
    print_success "NVIDIA runtime configured"
fi

print_success "Docker installed!"

echo ""
echo "=============================================="
echo "   Docker Setup Complete"
echo "=============================================="
echo ""
echo "Log out and back in, or run: newgrp docker"
echo ""
echo "Test with:"
echo "  docker run hello-world"
echo ""
if command -v nvidia-smi &> /dev/null; then
    echo "Test GPU access:"
    echo "  docker run --rm --gpus all nvidia/cuda:12.0-base nvidia-smi"
fi
