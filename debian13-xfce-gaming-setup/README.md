# debian13-xfce-gaming-setup

Automated setup script for **Debian 13 (Trixie) XFCE** to prepare your system for 3D gaming with **Steam**, **Proton**, **Vulkan**, **GameMode**, and optional **ProtonUp-Qt** / **Epic Games Launcher**.

## Quickstart

Run this single command in a terminal on Debian 13 (Trixie):

```bash
git clone https://github.com/xprsad/debian-13-ui-.git ~/debian-gaming && sudo bash ~/debian-gaming/debian13-xfce-gaming-setup/install.sh
```

## What `install.sh` Does

1. Verifies root/sudo privileges.
2. Backs up `/etc/apt/sources.list` and appends `contrib non-free non-free-firmware` to `trixie` repositories if missing.
3. Enables `i386` 32-bit multiarch and runs `apt update && apt upgrade -y`.
4. Auto-detects your GPU via `lspci`:
   - **NVIDIA**: installs `linux-headers-amd64`, `nvidia-driver`, `nvidia-vulkan-icd`, and `nvidia-vulkan-icd:i386`.
   - **AMD / Intel**: installs `mesa-vulkan-drivers`, `libglx-mesa0:i386`, `mesa-vulkan-drivers:i386`, and `libgl1-mesa-dri:i386`.
5. Installs `steam-installer`, `steam-devices`, `curl`, `wget`, and `gamemode`.
6. Optionally installs **ProtonUp-Qt** (via Flatpak or AppImage) for GE-Proton builds.

## Post-Install Steps

### 1. Reboot
Reboot your machine so the new GPU kernel modules and Vulkan ICDs are active:
```bash
sudo reboot
```

### 2. Enable Steam Play (Proton Experimental)
1. Launch **Steam** from the XFCE Applications menu and sign in.
2. Open **Steam → Settings → Compatibility**.
3. Enable **Enable Steam Play for all other titles**.
4. Set **Run other titles with** to **Proton Experimental**.
5. Restart Steam when prompted.

### 3. (Optional) Epic Games Launcher `.deb` for Fortnite / Epic Games
> **Note:** Fortnite's Easy Anti-Cheat (EAC) does not support Linux/Wine/Proton natively. For Epic Games titles that *do* work on Linux (or if you are installing a community launcher `.deb` such as Heroic Games Launcher):

1. Download the latest `.deb` release from the launcher's GitHub Releases page (e.g., Heroic Games Launcher):
   ```bash
   wget -O heroic.deb "$(curl -fsSL https://api.github.com/repos/Heroic-Games-Launcher/HeroicGamesLauncher/releases/latest | grep -oE 'https://[^"]+_amd64\.deb' | head -n1)"
   ```
2. Install the `.deb` package:
   ```bash
   sudo apt install -y ./heroic.deb
   ```
3. Open the launcher, sign in with your Epic Games account, and configure Wine/Proton in **Settings → Wine Manager**.
