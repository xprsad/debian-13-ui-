#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "[1/9] Installing dependencies and removing Plank..."
sudo apt-get update -qq
sudo apt-get install -y \
  conky-all picom playerctl librsvg2-bin \
  papirus-icon-theme fonts-jetbrains-mono fonts-noto-core

pkill -x plank 2>/dev/null || true
sudo apt-get purge -y plank 2>/dev/null || true
rm -f ~/.config/autostart/plank.desktop

echo "[2/9] Creating configuration directories..."
mkdir -p ~/.config/gtk-3.0 ~/.config/gtk-4.0 ~/.config/picom ~/.config/conky ~/.config/autostart ~/.config/xfce4/terminal ~/.config/xfce4/panel ~/Pictures

echo "[3/9] Applying system-wide dark theme & frosted-glass panel CSS..."
cp "$REPO_DIR/config/gtk-3.0/settings.ini" ~/.config/gtk-3.0/settings.ini
cp "$REPO_DIR/config/gtk-3.0/settings.ini" ~/.config/gtk-4.0/settings.ini
cp "$REPO_DIR/config/gtk-3.0/gtk.css" ~/.config/gtk-3.0/gtk.css
cp "$REPO_DIR/config/xfce4/terminal/terminalrc" ~/.config/xfce4/terminal/terminalrc

xfconf-query -c xsettings -p /Net/ThemeName -s "Adwaita-dark" --create -t string
xfconf-query -c xsettings -p /Net/IconThemeName -s "Papirus-Dark" --create -t string
xfconf-query -c xfwm4 -p /general/use_compositing -s false --create -t bool
xfconf-query -c xfwm4 -p /general/workspace_count -s 5 --create -t int
xfconf-query -c xfwm4 -p /general/workspace_names -n -a -t string -s "Home" -t string -s "Dev" -t string -s "Cyber" -t string -s "Media" -t string -s "Game" || true

echo "[4/9] Hiding desktop icons for clean reference layout..."
xfconf-query -c xfce4-desktop -p /desktop-icons/style -s 0 --create -t int

echo "[5/9] Configuring Picom frosted-glass compositor..."
cp "$REPO_DIR/config/picom/picom.conf" ~/.config/picom/picom.conf
cat << 'EOF' > ~/.config/autostart/picom.desktop
[Desktop Entry]
Type=Application
Name=Picom Compositor
Exec=picom -b --config ~/.config/picom/picom.conf
OnlyShowIn=XFCE;
EOF

echo "[6/9] Rendering and applying Crimson Blood-Moon wallpaper..."
rsvg-convert -w 1920 -h 1080 "$REPO_DIR/assets/cyber-red-moon.svg" -o ~/Pictures/cyber-red-moon.png
for prop in $(xfconf-query -c xfce4-desktop -l | grep "last-image" || true); do
  xfconf-query -c xfce4-desktop -p "$prop" -s "$HOME/Pictures/cyber-red-moon.png"
done

echo "[7/9] Auto-detecting hardware for Apple-style glassmorphic Conky widgets..."
cp "$REPO_DIR/config/conky/draw_cards.lua" ~/.config/conky/draw_cards.lua
cp "$REPO_DIR/config/conky/cyber-clock.conf" ~/.config/conky/cyber-clock.conf

BAT_DEV=""
for b in /sys/class/power_supply/BAT*; do
  if [ -d "$b" ]; then
    BAT_DEV="$(basename "$b")"
    break
  fi
done

if [ -n "$BAT_DEV" ]; then
  BAT_ARG="$BAT_DEV"
  BAT_PCT="\${battery_percent $BAT_DEV}%"
  BAT_STATUS="\${battery_status $BAT_DEV}"
else
  BAT_ARG="NONE"
  BAT_PCT="AC"
  BAT_STATUS="Desktop / VM Power"
fi

NET_IFACE="$(ip route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="dev"){print $(i+1); exit}}' || true)"
if [ -n "$NET_IFACE" ]; then
  NET_BLOCK="\${color 9ca3af}Interface: $NET_IFACE\n\${color ff1e2d}Down \${color d4d4d8}\${downspeedf $NET_IFACE} KB/s \${alignr}\${color ff1e2d}Up \${color d4d4d8}\${upspeedf $NET_IFACE} KB/s\n\${color ff1e2d}\${downspeedgraph $NET_IFACE 26,216 ff1e2d ff1e2d}"
else
  NET_BLOCK="\${color 9ca3af}Offline / No active route"
fi

python3 - "$REPO_DIR/config/conky/cyber-status.conf.tmpl" "$HOME/.config/conky/cyber-status.conf" "$BAT_ARG" "$BAT_PCT" "$BAT_STATUS" "$NET_BLOCK" << 'PYEOF'
import sys
tmpl_path, out_path, bat_arg, bat_pct, bat_status, net_block = sys.argv[1:7]
with open(tmpl_path, "r") as f:
    text = f.read()
text = text.replace("__BAT_ARG__", bat_arg)
text = text.replace("__BAT_PCT__", bat_pct)
text = text.replace("__BAT_STATUS__", bat_status)
text = text.replace("__NETWORK_BLOCK__", net_block.replace("\\n", "\n"))
with open(out_path, "w") as f:
    f.write(text)
PYEOF

cat << 'EOF' > ~/.config/autostart/conky-cyber.desktop
[Desktop Entry]
Type=Application
Name=Conky Cyber Red
Exec=sh -c "sleep 2 && conky -c ~/.config/conky/cyber-clock.conf & conky -c ~/.config/conky/cyber-status.conf &"
OnlyShowIn=XFCE;
EOF

echo "[8/9] Building working bottom dock launchers on XFCE Panel 2..."
find_desktop() {
  for candidate in "$@"; do
    if [ -f "/usr/share/applications/$candidate" ]; then
      echo "/usr/share/applications/$candidate"
      return 0
    fi
  done
  return 1
}

add_launcher() {
  local id="$1"
  local desktop_file="$2"
  local dir="$HOME/.config/xfce4/panel/launcher-$id"
  rm -rf "$dir"
  mkdir -p "$dir"
  cp "$desktop_file" "$dir/"
  local base
  base="$(basename "$desktop_file")"
  xfconf-query -c xfce4-panel -p "/plugins/plugin-$id" -s "launcher" --create -t string
  xfconf-query -c xfce4-panel -p "/plugins/plugin-$id/items" -n -a -t string -s "$base"
}

xfconf-query -c xfce4-panel -p /plugins/plugin-20 -s "separator" --create -t string
xfconf-query -c xfce4-panel -p /plugins/plugin-20/expand -s true --create -t bool
xfconf-query -c xfce4-panel -p /plugins/plugin-20/style -s 0 --create -t int

xfconf-query -c xfce4-panel -p /plugins/plugin-27 -s "separator" --create -t string
xfconf-query -c xfce4-panel -p /plugins/plugin-27/expand -s true --create -t bool
xfconf-query -c xfce4-panel -p /plugins/plugin-27/style -s 0 --create -t int

PANEL2_IDS="-t int -s 20"

if f="$(find_desktop xfce4-terminal.desktop)"; then
  add_launcher 21 "$f"
  PANEL2_IDS="$PANEL2_IDS -t int -s 21"
fi
if f="$(find_desktop thunar.desktop org.xfce.Thunar.desktop)"; then
  add_launcher 22 "$f"
  PANEL2_IDS="$PANEL2_IDS -t int -s 22"
fi
if f="$(find_desktop firefox-esr.desktop firefox.desktop google-chrome.desktop chromium.desktop)"; then
  add_launcher 23 "$f"
  PANEL2_IDS="$PANEL2_IDS -t int -s 23"
fi
if f="$(find_desktop code.desktop org.xfce.mousepad.desktop mousepad.desktop)"; then
  add_launcher 24 "$f"
  PANEL2_IDS="$PANEL2_IDS -t int -s 24"
fi
if f="$(find_desktop virt-manager.desktop)"; then
  add_launcher 25 "$f"
  PANEL2_IDS="$PANEL2_IDS -t int -s 25"
fi
if f="$(find_desktop xfce-settings-manager.desktop xfce4-settings-editor.desktop)"; then
  add_launcher 26 "$f"
  PANEL2_IDS="$PANEL2_IDS -t int -s 26"
fi

PANEL2_IDS="$PANEL2_IDS -t int -s 27"

echo "[9/9] Updating XFCE panels to full-width dark glass and restarting services..."
xfconf-query -c xfce4-panel -p /panels/panel-1/length -s 100 --create -t int
xfconf-query -c xfce4-panel -p /panels/panel-1/size -s 38 --create -t int

xfconf-query -c xfce4-panel -p /panels/panel-2/length -s 100 --create -t int
xfconf-query -c xfce4-panel -p /panels/panel-2/size -s 48 --create -t int
xfconf-query -c xfce4-panel -p /panels/panel-2/position -s "p=8;x=0;y=0" --create -t string
xfconf-query -c xfce4-panel -p /panels/panel-2/position-locked -s true --create -t bool
# shellcheck disable=SC2086
xfconf-query -c xfce4-panel -p /panels/panel-2/plugin-ids -n -a $PANEL2_IDS

pkill -x picom 2>/dev/null || true
pkill -x conky 2>/dev/null || true
sleep 0.5
picom -b --config ~/.config/picom/picom.conf
nohup conky -c ~/.config/conky/cyber-clock.conf >/dev/null 2>&1 &
nohup conky -c ~/.config/conky/cyber-status.conf >/dev/null 2>&1 &
xfce4-panel -r

echo "Done! Apple-style glassmorphic Conky & working bottom dock applied."
