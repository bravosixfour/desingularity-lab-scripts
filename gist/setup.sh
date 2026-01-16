#!/bin/bash
#===============================================================================
# Desingularity Lab - Post-Install Setup Script
# 
# Usage: curl -fsSL https://gist.githubusercontent.com/YOUR_USERNAME/GIST_ID/raw/setup.sh | sudo bash
#
# Or download and run with options:
#   curl -fsSL URL -o setup.sh
#   chmod +x setup.sh
#   sudo ./setup.sh --gpu --static-ip 10.10.10.50
#===============================================================================

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Default values
SETUP_GPU=false
STATIC_IP=""
HOSTNAME_NEW=""
GATEWAY="10.10.10.1"
DNS="8.8.8.8,1.1.1.1"
TIMEZONE="Asia/Dubai"

#===============================================================================
# Parse arguments
#===============================================================================
while [[ $# -gt 0 ]]; do
    case $1 in
        --gpu)
            SETUP_GPU=true
            shift
            ;;
        --static-ip)
            STATIC_IP="$2"
            shift 2
            ;;
        --hostname)
            HOSTNAME_NEW="$2"
            shift 2
            ;;
        --gateway)
            GATEWAY="$2"
            shift 2
            ;;
        --dns)
            DNS="$2"
            shift 2
            ;;
        --help)
            echo "Usage: sudo ./setup.sh [OPTIONS]"
            echo ""
            echo "Options:"
            echo "  --gpu              Prepare for NVIDIA GPU (blacklist nouveau, install deps)"
            echo "  --static-ip IP     Set static IP (e.g., 10.10.10.50)"
            echo "  --hostname NAME    Set hostname"
            echo "  --gateway IP       Set gateway (default: 10.10.10.1)"
            echo "  --dns SERVERS      Set DNS servers (default: 8.8.8.8,1.1.1.1)"
            echo ""
            echo "Examples:"
            echo "  sudo ./setup.sh --gpu --static-ip 10.10.10.100 --hostname razor"
            echo "  sudo ./setup.sh --static-ip 10.10.10.50"
            exit 0
            ;;
        *)
            echo "Unknown option: $1"
            exit 1
            ;;
    esac
done

#===============================================================================
# Helper functions
#===============================================================================
print_status() {
    echo -e "${BLUE}[*]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[✓]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[!]${NC} $1"
}

print_error() {
    echo -e "${RED}[✗]${NC} $1"
}

#===============================================================================
# Check if running as root
#===============================================================================
if [ "$EUID" -ne 0 ]; then
    print_error "Please run as root (sudo)"
    exit 1
fi

echo ""
echo "=============================================="
echo "   Desingularity Lab - Server Setup"
echo "=============================================="
echo ""

#===============================================================================
# Set timezone
#===============================================================================
print_status "Setting timezone to $TIMEZONE..."
timedatectl set-timezone "$TIMEZONE"
print_success "Timezone set"

#===============================================================================
# Set hostname if provided
#===============================================================================
if [ -n "$HOSTNAME_NEW" ]; then
    print_status "Setting hostname to $HOSTNAME_NEW..."
    hostnamectl set-hostname "$HOSTNAME_NEW"
    echo "127.0.1.1 $HOSTNAME_NEW" >> /etc/hosts
    print_success "Hostname set to $HOSTNAME_NEW"
fi

#===============================================================================
# Configure netplan - Dynamic NIC detection
#===============================================================================
print_status "Configuring network (auto-detect any NIC)..."

NETPLAN_FILE="/etc/netplan/00-desingularity.yaml"

# Backup existing configs
mkdir -p /etc/netplan/backup
mv /etc/netplan/*.yaml /etc/netplan/backup/ 2>/dev/null || true

if [ -n "$STATIC_IP" ]; then
    # Static IP configuration
    cat > "$NETPLAN_FILE" << EOF
# Desingularity Lab - Static IP Config
# Auto-detects any ethernet interface
network:
  version: 2
  renderer: networkd
  ethernets:
    all-ethernet:
      match:
        name: "en*"
      addresses:
        - ${STATIC_IP}/24
      routes:
        - to: default
          via: ${GATEWAY}
      nameservers:
        addresses: [${DNS//,/, }]
      optional: true
EOF
    print_success "Static IP configured: $STATIC_IP"
else
    # DHCP configuration
    cat > "$NETPLAN_FILE" << EOF
# Desingularity Lab - DHCP Config
# Auto-detects any ethernet interface
network:
  version: 2
  renderer: networkd
  ethernets:
    all-ethernet:
      match:
        name: "en*"
      dhcp4: true
      optional: true
EOF
    print_success "DHCP configured (auto-detect any NIC)"
fi

chmod 600 "$NETPLAN_FILE"
netplan apply
print_success "Network configured"

#===============================================================================
# Update system
#===============================================================================
print_status "Updating system packages..."
apt-get update -qq
apt-get upgrade -y -qq
print_success "System updated"

#===============================================================================
# Install essential packages
#===============================================================================
print_status "Installing essential packages..."
apt-get install -y -qq \
    htop \
    iotop \
    net-tools \
    curl \
    wget \
    git \
    vim \
    nano \
    tmux \
    screen \
    tree \
    unzip \
    zip \
    openssh-server \
    build-essential \
    python3-pip \
    python3-venv \
    software-properties-common \
    apt-transport-https \
    ca-certificates \
    gnupg \
    lsb-release \
    ncdu \
    duf \
    jq \
    rsync \
    nfs-common \
    sysstat \
    lm-sensors \
    nvme-cli \
    smartmontools \
    pciutils \
    usbutils

print_success "Essential packages installed"

#===============================================================================
# GPU Setup (if --gpu flag)
#===============================================================================
if [ "$SETUP_GPU" = true ]; then
    print_status "Preparing for NVIDIA GPU..."
    
    # Install GPU-related dependencies
    apt-get install -y -qq \
        linux-headers-$(uname -r) \
        linux-headers-generic \
        dkms \
        pkg-config \
        libglvnd-dev \
        libglvnd0 \
        libgl1 \
        libegl1

    # Blacklist nouveau
    print_status "Blacklisting nouveau driver..."
    cat > /etc/modprobe.d/blacklist-nouveau.conf << EOF
blacklist nouveau
options nouveau modeset=0
EOF

    # Update initramfs
    update-initramfs -u
    
    print_success "GPU prep complete - nouveau blacklisted"
    print_warning "Reboot required before installing NVIDIA drivers"
fi

#===============================================================================
# Configure SSH
#===============================================================================
print_status "Configuring SSH..."
systemctl enable ssh
systemctl start ssh

# Harden SSH slightly but keep password auth for lab convenience
sed -i 's/#PermitRootLogin.*/PermitRootLogin no/' /etc/ssh/sshd_config
sed -i 's/#PasswordAuthentication.*/PasswordAuthentication yes/' /etc/ssh/sshd_config

systemctl restart ssh
print_success "SSH configured"

#===============================================================================
# Add useful aliases and functions
#===============================================================================
print_status "Adding shell aliases and functions..."

cat >> /etc/profile.d/desingularity-aliases.sh << 'EOF'
# Desingularity Lab Aliases

# General
alias ll='ls -alFh'
alias la='ls -A'
alias l='ls -CF'
alias ..='cd ..'
alias ...='cd ../..'
alias df='df -h'
alias du='du -h'
alias free='free -h'

# System monitoring
alias temps='watch -n 1 sensors'
alias gpustat='watch -n 1 nvidia-smi'
alias ports='netstat -tulanp'
alias myip='ip addr show | grep "inet " | grep -v 127.0.0.1'

# ZFS shortcuts (if available)
alias zsnap='zfs list -t snapshot'
alias zlist='zfs list'

# Quick snapshot function
snapshot() {
    if command -v zfs &> /dev/null; then
        local name="${1:-$(date +%Y%m%d-%H%M%S)}"
        sudo zfs snapshot "rpool/ROOT/ubuntu@$name"
        echo "Created snapshot: rpool/ROOT/ubuntu@$name"
    else
        echo "ZFS not available"
    fi
}

# Quick rollback function
rollback() {
    if [ -z "$1" ]; then
        echo "Usage: rollback <snapshot-name>"
        echo "Available snapshots:"
        zfs list -t snapshot
        return 1
    fi
    sudo zfs rollback "rpool/ROOT/ubuntu@$1"
}

# Network helpers
alias netrestart='sudo netplan apply'
alias netconfig='sudo nano /etc/netplan/00-desingularity.yaml'

# Docker shortcuts (if available)
alias dps='docker ps'
alias dpsa='docker ps -a'
alias dimg='docker images'
alias dlog='docker logs -f'

# Quick system info
sysinfo() {
    echo "=== System Info ==="
    echo "Hostname: $(hostname)"
    echo "IP: $(hostname -I | awk '{print $1}')"
    echo "Uptime: $(uptime -p)"
    echo ""
    echo "=== CPU ==="
    lscpu | grep "Model name"
    echo ""
    echo "=== Memory ==="
    free -h | grep Mem
    echo ""
    echo "=== Disk ==="
    df -h / | tail -1
    echo ""
    if command -v nvidia-smi &> /dev/null; then
        echo "=== GPU ==="
        nvidia-smi --query-gpu=name,memory.total --format=csv,noheader
    fi
}
EOF

chmod +x /etc/profile.d/desingularity-aliases.sh
print_success "Aliases added"

#===============================================================================
# Configure automatic security updates
#===============================================================================
print_status "Configuring automatic security updates..."
apt-get install -y -qq unattended-upgrades
dpkg-reconfigure -f noninteractive unattended-upgrades
print_success "Auto-updates configured"

#===============================================================================
# Create useful directories
#===============================================================================
print_status "Creating standard directories..."
mkdir -p /data
mkdir -p /models
mkdir -p /scratch
chmod 755 /data /models /scratch
print_success "Directories created: /data, /models, /scratch"

#===============================================================================
# Final summary
#===============================================================================
echo ""
echo "=============================================="
echo "   Setup Complete!"
echo "=============================================="
echo ""
print_success "Hostname: $(hostname)"
print_success "IP: $(hostname -I | awk '{print $1}')"
print_success "Timezone: $(timedatectl | grep 'Time zone' | awk '{print $3}')"
echo ""

if [ "$SETUP_GPU" = true ]; then
    print_warning "GPU setup requires REBOOT before installing NVIDIA drivers"
    echo ""
    echo "After reboot, install NVIDIA drivers with:"
    echo "  sudo apt install nvidia-driver-550"
    echo "  # or download from NVIDIA for latest"
    echo ""
fi

echo "Useful commands:"
echo "  sysinfo          - Quick system overview"
echo "  snapshot <name>  - Create ZFS snapshot (if ZFS root)"
echo "  rollback <name>  - Rollback to snapshot"
echo "  gpustat          - Watch GPU usage"
echo "  netconfig        - Edit network config"
echo ""

# Prompt for reboot if GPU setup
if [ "$SETUP_GPU" = true ]; then
    read -p "Reboot now? (y/n) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        reboot
    fi
fi
