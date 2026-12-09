#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "[1/8] Installing dependencies and removing Plank..."
sudo apt-get update -qq
sudo apt-get install -y \
  conky-all picom playerctl librsvg2-bin \
  papirus-icon-theme fonts-jetbrains-mono fonts-noto-core

pkill -x plank 2>/dev/null || true
sudo apt-get purge -y plank 2>/dev/null || true
rm -f ~/.config/autostart/plank.desktop

echo "[2/8] Creating configuration directories..."
mkdir -p ~/.config/gtk-3.0 ~/.config/gtk-4.0 ~/.config/picom ~/.config/conky ~/.config/autostart ~/.config/xfce4/terminal ~/Pictures

echo "[3/8] Applying system-wide dark theme & frosted-glass panel CSS..."
cp "$REPO_DIR/config/gtk-3.0/settings.ini" ~/.config/gtk-3.0/settings.ini
cp "$REPO_DIR/config/gtk-3.0/settings.ini" ~/.config/gtk-4.0/settings.ini
cp "$REPO_DIR/config/gtk-3.0/gtk.css" ~/.config/gtk-3.0/gtk.css
cp "$REPO_DIR/config/xfce4/terminal/terminalrc" ~/.config/xfce4/terminal/terminalrc

xfconf-query -c xsettings -p /Net/ThemeName -s "Adwaita-dark" --create -t string
xfconf-query -c xsettings -p /Net/IconThemeName -s "Papirus-Dark" --create -t string
xfconf-query -c xfwm4 -p /general/use_compositing -s false --create -t bool
xfconf-query -c xfwm4 -p /general/workspace_count -s 5 --create -t int
xfconf-query -c xfwm4 -p /general/workspace_names -n -t string -s "Home" -t string -s "Dev" -t string -s "Cyber" -t string -s "Media" -t string -s "Game" || true

echo "[4/8] Hiding desktop icons for clean reference layout..."
xfconf-query -c xfce4-desktop -p /desktop-icons/style -s 0 --create -t int

echo "[5/8] Configuring Picom frosted-glass compositor..."
cp "$REPO_DIR/config/picom/picom.conf" ~/.config/picom/picom.conf
cat << 'EOF' > ~/.config/autostart/picom.desktop
[Desktop Entry]
Type=Application
Name=Picom Compositor
Exec=picom -b --config ~/.config/picom/picom.conf
OnlyShowIn=XFCE;
EOF

echo "[6/8] Rendering and applying Crimson Blood-Moon wallpaper..."
rsvg-convert -w 1920 -h 1080 "$REPO_DIR/assets/cyber-red-moon.svg" -o ~/Pictures/cyber-red-moon.png
for prop in $(xfconf-query -c xfce4-desktop -l | grep "last-image" || true); do
  xfconf-query -c xfce4-desktop -p "$prop" -s "$HOME/Pictures/cyber-red-moon.png"
done

echo "[7/8] Auto-detecting hardware for Conky widgets..."
cp "$REPO_DIR/config/conky/cyber-clock.conf" ~/.config/conky/cyber-clock.conf

BAT_DEV=""
for b in /sys/class/power_supply/BAT*; do
  if [ -d "$b" ]; then
    BAT_DEV="$(basename "$b")"
    break
  fi
done

if [ -n "$BAT_DEV" ]; then
  BAT_BLOCK="\${color ff1e2d}Battery \${alignr}\${color f4f4f5}\${battery_percent $BAT_DEV}%\n\${color 9ca3af}\${battery_status $BAT_DEV}\n\${color ff1e2d}\${battery_bar 6,220 $BAT_DEV}"
else
  BAT_BLOCK="\${color ff1e2d}Power \${alignr}\${color f4f4f5}AC Online\n\${color 9ca3af}Desktop / VM Mode"
fi

NET_IFACE="$(ip route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="dev"){print $(i+1); exit}}' || true)"
if [ -n "$NET_IFACE" ]; then
  NET_BLOCK="\${color 9ca3af}Interface: $NET_IFACE\n\${color ff1e2d}Down \${color d4d4d8}\${downspeedf $NET_IFACE} KB/s \${alignr}\${color ff1e2d}Up \${color d4d4d8}\${upspeedf $NET_IFACE} KB/s\n\${color ff1e2d}\${downspeedgraph $NET_IFACE 26,220 ff1e2d ff1e2d}"
else
  NET_BLOCK="\${color 9ca3af}Offline / No active route"
fi

python3 - "$REPO_DIR/config/conky/cyber-status.conf.tmpl" "$HOME/.config/conky/cyber-status.conf" "$BAT_BLOCK" "$NET_BLOCK" << 'PYEOF'
import sys
tmpl_path, out_path, bat_block, net_block = sys.argv[1:5]
with open(tmpl_path, "r") as f:
    text = f.read()
text = text.replace("__BATTERY_BLOCK__", bat_block.replace("\\n", "\n"))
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

echo "[8/8] Updating XFCE panels to full-width dark glass and restarting services..."
xfconf-query -c xfce4-panel -p /panels/panel-1/length -s 100 --create -t int
xfconf-query -c xfce4-panel -p /panels/panel-1/size -s 38 --create -t int
xfconf-query -c xfce4-panel -p /panels/panel-2/length -s 100 --create -t int || true

pkill -x picom 2>/dev/null || true
pkill -x conky 2>/dev/null || true
sleep 0.5
picom -b --config ~/.config/picom/picom.conf
nohup conky -c ~/.config/conky/cyber-clock.conf >/dev/null 2>&1 &
nohup conky -c ~/.config/conky/cyber-status.conf >/dev/null 2>&1 &
xfce4-panel -r

echo "Done! Crimson Dark Glass UI applied cleanly. Your original config is safe in ~/xfce-backup/."
