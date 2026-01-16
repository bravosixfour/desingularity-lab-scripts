# Desingularity Lab - Post-Install Scripts

One-liner setup scripts for fresh Ubuntu Server installs.

## Quick Start

After fresh Ubuntu Server install:

```bash
# Basic setup (DHCP, essential packages)
curl -fsSL https://gist.githubusercontent.com/YOUR_USERNAME/GIST_ID/raw/setup.sh | sudo bash

# GPU server with static IP
curl -fsSL https://gist.githubusercontent.com/YOUR_USERNAME/GIST_ID/raw/setup.sh -o setup.sh
chmod +x setup.sh
sudo ./setup.sh --gpu --static-ip 10.10.10.100 --hostname razor
```

## Scripts

| Script | Purpose |
|--------|---------|
| `setup.sh` | Main post-install: netplan, packages, aliases, SSH |
| `nvidia-setup.sh` | NVIDIA drivers + optional CUDA |
| `docker-setup.sh` | Docker + Compose + NVIDIA runtime |

## setup.sh Options

```
--gpu              Prepare for NVIDIA (blacklist nouveau, install deps)
--static-ip IP     Set static IP (e.g., 10.10.10.50)
--hostname NAME    Set hostname  
--gateway IP       Gateway (default: 10.10.10.1)
--dns SERVERS      DNS servers (default: 8.8.8.8,1.1.1.1)
```

## Typical Workflow

### New GPU Server (Blackwell - 5090 or P6K)

```bash
# 1. Fresh Ubuntu Server install (use Ventoy + autoinstall)

# 2. Run main setup
curl -fsSL URL/setup.sh -o setup.sh
sudo ./setup.sh --gpu --static-ip 10.10.10.101 --hostname razor
# Reboot when prompted

# 3. Install NVIDIA drivers (580-open for Blackwell)
curl -fsSL URL/nvidia-setup.sh | sudo bash
# Reboot when prompted

# 4. Install Docker
curl -fsSL URL/docker-setup.sh | sudo bash

# 5. Set up Python environment (Blackwell needs Python 3.12 + CUDA 12.8)
sudo add-apt-repository -y ppa:deadsnakes/ppa
sudo apt install -y python3.12 python3.12-venv python3.12-dev
python3.12 -m venv ~/venv
source ~/venv/bin/activate
pip install torch torchvision torchaudio --index-url https://download.pytorch.org/whl/cu128

# 6. Verify
nvidia-smi
python -c "import torch; print(torch.cuda.is_available())"
docker run --rm --gpus all nvidia/cuda:12.8.0-base nvidia-smi
```

## How to Host on Gist

1. Go to https://gist.github.com
2. Create new gist with these files:
   - `setup.sh`
   - `nvidia-setup.sh`
   - `docker-setup.sh`
3. Click "Create secret gist" (or public)
4. Get raw URL: Click "Raw" button on any file

Your URL will look like:
```
https://gist.githubusercontent.com/YOUR_USER/abc123/raw/setup.sh
```

## Lab Server Quick Reference

| Server | IP | Purpose |
|--------|-----|---------|
| Alpha | 10.10.10.234 | Proxmox host |
| Razor | 10.10.10.101 | GPU workstation |
| Reaper | 10.10.10.102 | GPU workstation |
| Crate | 10.10.10.10 | Data hub |
| Disnas | 10.10.10.20 | Archive/NAS |

## Useful Commands After Setup

```bash
sysinfo         # Quick system overview
snapshot name   # Create ZFS snapshot
rollback name   # Rollback to snapshot
gpustat         # Watch GPU usage
netconfig       # Edit network config
temps           # Watch temperatures
```

## Network Config Location

After running setup.sh:
```
/etc/netplan/00-desingularity.yaml
```

Edit and apply:
```bash
sudo nano /etc/netplan/00-desingularity.yaml
sudo netplan apply
```
