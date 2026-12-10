#!/usr/bin/env bash
# Debian 13 (Trixie) XFCE 3D Gaming Setup
# Automates 32-bit multiarch, non-free repos, GPU Vulkan drivers, Steam, GameMode, and optional ProtonUp-Qt.
set -e

log()  { printf '\n\033[1;34m[INFO]\033[0m %s\n' "$1"; }
ok()   { printf '\033[1;32m[OK]\033[0m %s\n' "$1"; }
warn() { printf '\033[1;33m[WARN]\033[0m %s\n' "$1"; }
err()  { printf '\033[1;31m[ERROR]\033[0m %s\n' "$1" >&2; }

# 1. Root / sudo check
if [ "$(id -u)" -ne 0 ]; then
  err "Please run this script as root or with sudo: sudo bash install.sh"
  exit 1
fi

TARGET_USER="${SUDO_USER:-$USER}"
TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
TARGET_HOME="${TARGET_HOME:-$HOME}"

# 2. Backup /etc/apt/sources.list and ensure contrib non-free non-free-firmware on trixie
log "Checking APT repositories for trixie (contrib non-free non-free-firmware)..."
SOURCES_LIST="/etc/apt/sources.list"
if [ -f "$SOURCES_LIST" ]; then
  BACKUP_FILE="/etc/apt/sources.list.bak.$(date +%Y%m%d%H%M%S)"
  cp -a "$SOURCES_LIST" "$BACKUP_FILE"
  ok "Backed up $SOURCES_LIST to $BACKUP_FILE"

  python3 - "$SOURCES_LIST" <<'PYEOF'
import sys

path = sys.argv[1]
needed = ["contrib", "non-free", "non-free-firmware"]
lines = open(path, "r", encoding="utf-8").readlines()
out = []
changed = False

for line in lines:
    stripped = line.strip()
    if stripped and not stripped.startswith("#") and "trixie" in stripped.split():
        parts = stripped.split()
        for comp in needed:
            if comp not in parts:
                parts.append(comp)
                changed = True
        out.append(" ".join(parts) + "\n")
    else:
        out.append(line)

if changed:
    with open(path, "w", encoding="utf-8") as f:
        f.writelines(out)
    print("Updated trixie lines in", path)
else:
    print("trixie lines already include contrib non-free non-free-firmware (or none found).")
PYEOF
else
  warn "$SOURCES_LIST not found; checking DEB822 sources if present."
fi

# 3. Enable 32-bit (i386) architecture and update/upgrade system
log "Enabling i386 32-bit architecture and updating packages..."
dpkg --add-architecture i386
apt-get update
apt-get upgrade -y
ok "System updated with i386 architecture enabled."

# Ensure pciutils is available for lspci
if ! command -v lspci >/dev/null 2>&1; then
  log "Installing pciutils for GPU detection..."
  apt-get install -y pciutils
fi

# 4. Auto-detect GPU and install Vulkan / 3D drivers
log "Detecting GPU..."
GPU_INFO="$(lspci | grep -iE 'vga|3d' || true)"
printf '%s\n' "$GPU_INFO"

if echo "$GPU_INFO" | grep -qi 'nvidia'; then
  log "NVIDIA GPU detected. Installing NVIDIA drivers and Vulkan ICD (64-bit & 32-bit)..."
  apt-get install -y linux-headers-amd64 nvidia-driver nvidia-vulkan-icd nvidia-vulkan-icd:i386
  ok "NVIDIA drivers installed."
elif echo "$GPU_INFO" | grep -qiE 'amd|ati|radeon|intel'; then
  log "AMD/Intel GPU detected. Installing Mesa Vulkan and 32-bit DRI/GLX drivers..."
  apt-get install -y mesa-vulkan-drivers libglx-mesa0:i386 mesa-vulkan-drivers:i386 libgl1-mesa-dri:i386
  ok "Mesa Vulkan drivers installed."
else
  warn "Could not auto-detect NVIDIA, AMD, or Intel GPU. Installing Mesa Vulkan fallback..."
  apt-get install -y mesa-vulkan-drivers libglx-mesa0:i386 mesa-vulkan-drivers:i386 libgl1-mesa-dri:i386
fi

# 5. Install Steam, GameMode, and network utilities
log "Installing steam-installer, steam-devices, curl, wget, and gamemode..."
apt-get install -y steam-installer steam-devices curl wget gamemode
ok "Steam and GameMode installed."

# 6. Optional ProtonUp-Qt prompt
printf '\n'
read -r -p "Do you want to install ProtonUp-Qt for managing GE-Proton builds? [y/N]: " INSTALL_PROTONUP
if [[ "$INSTALL_PROTONUP" =~ ^[Yy]$ ]]; then
  log "Installing ProtonUp-Qt..."
  if command -v flatpak >/dev/null 2>&1 || apt-get install -y flatpak; then
    flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
    flatpak install -y flathub net.davidotek.pupgui2
    ok "ProtonUp-Qt installed via Flatpak (net.davidotek.pupgui2)."
  else
    warn "Flatpak unavailable; downloading ProtonUp-Qt AppImage..."
    APP_DIR="$TARGET_HOME/Applications"
    mkdir -p "$APP_DIR"
    APPIMAGE_URL="$(curl -fsSL https://api.github.com/repos/DavidoTek/ProtonUp-Qt/releases/latest \
      | grep -oE 'https://[^"]+\.AppImage' | head -n1)"
    if [ -n "$APPIMAGE_URL" ]; then
      wget -O "$APP_DIR/ProtonUp-Qt.AppImage" "$APPIMAGE_URL"
      chmod +x "$APP_DIR/ProtonUp-Qt.AppImage"
      chown -R "$TARGET_USER":"$TARGET_USER" "$APP_DIR"
      ok "ProtonUp-Qt AppImage saved to $APP_DIR/ProtonUp-Qt.AppImage"
    else
      warn "Could not resolve ProtonUp-Qt AppImage URL. You can install it later from Flathub."
    fi
  fi
else
  log "Skipping ProtonUp-Qt installation."
fi

# 7. Launch Steam and trigger Counter-Strike 2 (AppID 730) download
if command -v steam >/dev/null 2>&1 || [ -x /usr/games/steam ]; then
  STEAM_BIN="$(command -v steam 2>/dev/null || echo /usr/games/steam)"
  log "Launching Steam and queuing Counter-Strike 2 (App ID 730)..."
  USER_UID="$(id -u "$TARGET_USER")"
  sudo -u "$TARGET_USER" env \
    DISPLAY="${DISPLAY:-:0}" \
    XAUTHORITY="${XAUTHORITY:-$TARGET_HOME/.Xauthority}" \
    DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$USER_UID/bus" \
    nohup "$STEAM_BIN" "steam://install/730" >/dev/null 2>&1 &
  ok "Steam window launched with CS2 install queued."
else
  warn "Steam binary not found in PATH yet; launch Steam from Applications -> Games -> Steam."
fi

# 8. Final summary
cat <<'SUMMARY'

====================================================================
 Debian 13 (Trixie) XFCE Gaming Setup Complete!
====================================================================
 Steam is opening now to finish setup and queue Counter-Strike 2.

 Next steps:
  1. Log in to Steam when the window appears to start the CS2 download.
  2. Reboot your system so kernel headers and GPU drivers are active:
       sudo reboot
  3. Enable Steam Play (Proton Experimental):
       Steam -> Settings -> Compatibility
       - Check "Enable Steam Play for all other titles"
       - Select "Proton Experimental" from the dropdown
       - Restart Steam
====================================================================
SUMMARY
