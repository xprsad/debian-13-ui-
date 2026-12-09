#!/usr/bin/env bash
set -euo pipefail

pkill -x conky 2>/dev/null || true
pkill -x picom 2>/dev/null || true
rm -f ~/.config/autostart/conky-cyber.desktop ~/.config/autostart/picom.desktop

if [ -d ~/xfce-backup ]; then
  echo "Restoring original XFCE config from ~/xfce-backup/..."
  cp -r ~/xfce-backup/* ~/.config/ 2>/dev/null || true
fi

xfconf-query -c xfwm4 -p /general/use_compositing -s true --create -t bool
xfce4-panel -r
echo "Restored!"
