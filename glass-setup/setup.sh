#!/usr/bin/env bash
# Glass + crimson desktop setup for Debian 13 XFCE (X11). Run from a desktop terminal:  bash setup.sh
set -uo pipefail
SRC="$(cd "$(dirname "$0")" && pwd)/files"
CFG="$HOME/.config"; RAIL="${RAIL:-1}"
[ -d "$HOME/xfce-backup" ] || cp -a "$CFG/xfce4" "$HOME/xfce-backup" 2>/dev/null || true
cp -a "$CFG/xfce4" "$HOME/xfce-backup-pre-glass-$(date +%s)" 2>/dev/null || true

echo "== Packages =="
sudo apt-get update
sudo apt-get install -y picom conky-all playerctl arc-theme papirus-icon-theme fonts-inter fonts-dejavu-core \
  imagemagick x11-xserver-utils curl gpg xfce4-whiskermenu-plugin xfce4-power-manager-plugins \
  xfce4-terminal thunar virt-manager virt-viewer firefox-esr xfce4-settings xfce4-screenshooter xfce4-taskmanager pavucontrol dconf-cli python3-gi gir1.2-gtk-3.0
if ! command -v code >/dev/null; then
  curl -fsSL https://packages.microsoft.com/keys/microsoft.asc | sudo gpg --dearmor --yes -o /usr/share/keyrings/microsoft.gpg
  echo "deb [arch=amd64 signed-by=/usr/share/keyrings/microsoft.gpg] https://packages.microsoft.com/repos/code stable main" | sudo tee /etc/apt/sources.list.d/vscode.list >/dev/null
  sudo apt-get update; sudo apt-get install -y code || echo "VS Code install failed (skipped)"
fi

echo "== Remove Plank =="
pkill plank 2>/dev/null || true
sudo apt-get purge -y plank 2>/dev/null || true; sudo apt-get autoremove -y
rm -rf "$CFG/plank" "$HOME/.local/share/plank" "$CFG/autostart/plank.desktop"

echo "== Dark theme =="
THEME=Arc-Dark; [ -d /usr/share/themes/Arc-Dark ] || THEME=Adwaita-dark
xset(){ xfconf-query -c "$1" -p "$2" -n -t "$3" -s "$4"; }
xset xsettings /Net/ThemeName string "$THEME"
xset xsettings /Net/IconThemeName string Papirus-Dark
xset xsettings /Gtk/FontName string "Inter 10"
xset xfwm4 /general/theme string "$THEME"
xset xfwm4 /general/use_compositing bool false
xset xfwm4 /general/workspace_count int 5
xfconf-query -c xfwm4 -p /general/workspace_names -n -a -t string -s Home -t string -s Dev -t string -s Cyber -t string -s Media -t string -s Game
for v in 3.0 4.0; do mkdir -p "$CFG/gtk-$v"
  printf '[Settings]\ngtk-application-prefer-dark-theme=1\ngtk-theme-name=%s\ngtk-icon-theme-name=Papirus-Dark\ngtk-font-name=Inter 10\n' "$THEME" > "$CFG/gtk-$v/settings.ini"; done
cp "$SRC/gtk.css" "$CFG/gtk-3.0/gtk.css"
gsettings set org.gnome.desktop.interface color-scheme prefer-dark 2>/dev/null || true
gsettings set org.gnome.desktop.interface gtk-theme "$THEME" 2>/dev/null || true
mkdir -p "$CFG/xfce4/terminal"
cat > "$CFG/xfce4/terminal/terminalrc" <<'EOF_T'
[Configuration]
FontName=Monospace 11
MiscMenubarDefault=FALSE
ColorForeground=#e6e6ea
ColorBackground=#0b0b0f
ColorCursor=#ff1e2d
BackgroundMode=TERMINAL_BACKGROUND_TRANSPARENT
BackgroundDarkness=0.78
ColorPalette=#1b1b22;#ff1e2d;#4ade80;#facc15;#60a5fa;#c084fc;#22d3ee;#e6e6ea;#52525b;#ff5c68;#86efac;#fde047;#93c5fd;#d8b4fe;#67e8f9;#ffffff
EOF_T
# hide desktop icons
xset xfce4-desktop /desktop-icons/style int 0
xset xfce4-desktop /desktop-icons/file-icons/show-home bool false
xset xfce4-desktop /desktop-icons/file-icons/show-filesystem bool false
xset xfce4-desktop /desktop-icons/file-icons/show-trash bool false
xset xfce4-desktop /desktop-icons/file-icons/show-removable bool false

echo "== Wallpaper =="
WP="$HOME/Pictures/crimson-glass.png"; mkdir -p "$HOME/Pictures"
convert -size 960x540 xc:'#06060a' -fill '#c0101f' -draw 'circle 740,130 740,330' -fill '#7a0a14' -draw 'circle 180,460 180,600' \
  -blur 0x90 -filter Lanczos -resize 400% -quality 95 "$WP"
for p in $(xfconf-query -c xfce4-desktop -l 2>/dev/null | grep last-image); do xfconf-query -c xfce4-desktop -p "$p" -s "$WP"; done
for m in $(xrandr | awk '/ connected/{print $1}') 0; do for ws in 0 1 2 3 4; do
  for n in "monitor$m" "monitor0"; do
    xset xfce4-desktop "/backdrop/screen0/$n/workspace$ws/last-image" string "$WP"
    xset xfce4-desktop "/backdrop/screen0/$n/workspace$ws/image-style" int 5
  done; done; done

echo "== Picom =="
mkdir -p "$CFG/picom"; cp "$SRC/picom.conf" "$CFG/picom/picom.conf"

echo "== Conky & Search =="
rm -rf "$CFG/conky" "$CFG/autostart/conky-cyber.desktop" "$CFG/autostart/picom.desktop"
mkdir -p "$CFG/conky-glass"; cp "$SRC/conky/glass.lua" "$CFG/conky-glass/"
cp "$SRC/searchbar.py" "$CFG/conky-glass/searchbar.py"; chmod +x "$CFG/conky-glass/searchbar.py"
for s in left right; do sed "s#__HOME__#$HOME#g" "$SRC/conky/$s.conf" > "$CFG/conky-glass/$s.conf"; done
cat > "$CFG/conky-glass/start.sh" <<'EOF_ST'
#!/bin/sh
pkill -x conky; pkill -x picom; sleep 1
picom --config "$HOME/.config/picom/picom.conf" -b
sleep 2
conky -c "$HOME/.config/conky-glass/left.conf" &
conky -c "$HOME/.config/conky-glass/right.conf" &
EOF_ST
chmod +x "$CFG/conky-glass/start.sh"
mkdir -p "$CFG/autostart"
printf '[Desktop Entry]\nType=Application\nName=Glass Desktop\nExec=%s/conky-glass/start.sh\nX-GNOME-Autostart-Delay=3\n' "$CFG" > "$CFG/autostart/glass-desktop.desktop"

echo "== Panels =="
rm -rf "$CFG/xfce4/panel/launcher-"*
P2_IDS=""; P2_PLUGS=""; lid=21

add_dock_app() {
  local desktop_file="$1"
  local dir="$CFG/xfce4/panel/launcher-$lid"
  local base
  base="$(basename "$desktop_file")"
  mkdir -p "$dir"
  cp "$desktop_file" "$dir/$base"
  P2_IDS="$P2_IDS<value type=\"int\" value=\"$lid\"/>"
  P2_PLUGS="$P2_PLUGS<property name=\"plugin-$lid\" type=\"string\" value=\"launcher\"><property name=\"items\" type=\"array\"><value type=\"string\" value=\"$base\"/></property></property>"
  lid=$((lid+1))
}

add_custom_app() {
  local name="$1" exec_cmd="$2" icon="$3"
  local dir="$CFG/xfce4/panel/launcher-$lid"
  local base="$lid-$name.desktop"
  mkdir -p "$dir"
  cat > "$dir/$base" <<EOF_D
[Desktop Entry]
Type=Application
Name=$name
Exec=$exec_cmd
Icon=$icon
Terminal=false
EOF_D
  P2_IDS="$P2_IDS<value type=\"int\" value=\"$lid\"/>"
  P2_PLUGS="$P2_PLUGS<property name=\"plugin-$lid\" type=\"string\" value=\"launcher\"><property name=\"items\" type=\"array\"><value type=\"string\" value=\"$base\"/></property></property>"
  lid=$((lid+1))
}

# Top-center transparent search pill (plugin-9)
mkdir -p "$CFG/xfce4/panel/launcher-9"
cat > "$CFG/xfce4/panel/launcher-9/9-search.desktop" <<EOF_S
[Desktop Entry]
Type=Application
Name=Search apps, files, web...
Exec=python3 $CFG/conky-glass/searchbar.py
Icon=system-search
Terminal=false
EOF_S

# 1. Home button
add_custom_app "Home" "thunar $HOME" "user-home"
# 2. Terminal
for c in org.xfce.terminal.desktop xfce4-terminal.desktop; do
  [ -f "/usr/share/applications/$c" ] && { add_dock_app "/usr/share/applications/$c"; break; }
done
# 3. Firefox
for c in firefox-esr.desktop firefox.desktop; do
  [ -f "/usr/share/applications/$c" ] && { add_dock_app "/usr/share/applications/$c"; break; }
done
# 4. Screenshot
for c in org.xfce.screenshooter.desktop xfce4-screenshooter.desktop; do
  [ -f "/usr/share/applications/$c" ] && { add_dock_app "/usr/share/applications/$c"; break; }
done
# 5. Direct win10-lab VM
add_custom_app "win10-lab" "virt-viewer --connect qemu:///system win10-lab" "computer"
# 6. Settings
[ -f "/usr/share/applications/xfce-settings-manager.desktop" ] && add_dock_app "/usr/share/applications/xfce-settings-manager.desktop"

read W H < <(xrandr | awk '/\*/{split($1,a,"x"); print a[1],a[2]; exit}'); W=${W:-1920}; H=${H:-1080}
N_APPS=$((lid - 21)); DW=$((N_APPS * 52 + 12)); DX=$(((W - DW) / 2)); DY=$((H - 62))
SX=$(((W - 220) / 2))
RPCT=$((420*100/H)); RY=$(((H-420)/2))
BG='<property name="background-style" type="uint" value="1"/><property name="background-rgba" type="array"><value type="double" value="0.06"/><value type="double" value="0.06"/><value type="double" value="0.08"/><value type="double" value="0.50"/></property>'
PIDS3=""; PAN3=""; PLUG3=""
if [ "$RAIL" = 1 ]; then
  PIDS3='<value type="int" value="3"/>'
  PAN3="<property name=\"panel-3\" type=\"empty\"><property name=\"position\" type=\"string\" value=\"p=0;x=16;y=$RY\"/><property name=\"position-locked\" type=\"bool\" value=\"true\"/><property name=\"mode\" type=\"uint\" value=\"1\"/><property name=\"length\" type=\"uint\" value=\"$RPCT\"/><property name=\"length-adjust\" type=\"bool\" value=\"false\"/><property name=\"size\" type=\"uint\" value=\"56\"/><property name=\"icon-size\" type=\"uint\" value=\"32\"/><property name=\"plugin-ids\" type=\"array\"><value type=\"int\" value=\"40\"/><value type=\"int\" value=\"41\"/><value type=\"int\" value=\"42\"/></property>$BG</property>"
  PLUG3='<property name="plugin-40" type="string" value="whiskermenu"/><property name="plugin-41" type="string" value="separator"><property name="expand" type="bool" value="true"/><property name="style" type="uint" value="0"/></property><property name="plugin-42" type="string" value="actions"><property name="appearance" type="uint" value="0"/><property name="items" type="array"><value type="string" value="+shutdown"/></property></property>'
fi
xfce4-panel -q 2>/dev/null; sleep 1; pkill xfconfd 2>/dev/null; pkill plank 2>/dev/null; sleep 1
mkdir -p "$CFG/xfce4/xfconf/xfce-perchannel-xml"
cat > "$CFG/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml" <<EOF_X
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-panel" version="1.0">
 <property name="configver" type="int" value="2"/>
 <property name="panels" type="array">
  <value type="int" value="1"/><value type="int" value="2"/><value type="int" value="4"/>$PIDS3
  <property name="dark-mode" type="bool" value="true"/>
  <property name="panel-1" type="empty">
   <property name="position" type="string" value="p=6;x=0;y=0"/>
   <property name="position-locked" type="bool" value="true"/>
   <property name="length" type="uint" value="100"/><property name="size" type="uint" value="36"/>
   <property name="plugin-ids" type="array"><value type="int" value="3"/><value type="int" value="7"/><value type="int" value="2"/><value type="int" value="4"/><value type="int" value="5"/><value type="int" value="6"/></property>
   $BG
  </property>
  <property name="panel-4" type="empty">
   <property name="position" type="string" value="p=0;x=$SX;y=46"/>
   <property name="position-locked" type="bool" value="true"/>
   <property name="length" type="uint" value="1"/><property name="length-adjust" type="bool" value="true"/>
   <property name="size" type="uint" value="30"/>
   <property name="plugin-ids" type="array"><value type="int" value="9"/></property>
   <property name="background-style" type="uint" value="1"/><property name="background-rgba" type="array"><value type="double" value="0.06"/><value type="double" value="0.06"/><value type="double" value="0.08"/><value type="double" value="0.0"/></property>
  </property>
  <property name="panel-2" type="empty">
   <property name="position" type="string" value="p=10;x=0;y=0"/>
   <property name="position-locked" type="bool" value="true"/>
   <property name="length" type="uint" value="1"/><property name="length-adjust" type="bool" value="true"/>
   <property name="size" type="uint" value="52"/><property name="icon-size" type="uint" value="36"/>
   <property name="plugin-ids" type="array">$P2_IDS</property>
   $BG
  </property>
  $PAN3
 </property>
 <property name="plugins" type="empty">
  <property name="plugin-2" type="string" value="separator"><property name="expand" type="bool" value="true"/><property name="style" type="uint" value="0"/></property>
  <property name="plugin-8" type="string" value="separator"><property name="expand" type="bool" value="true"/><property name="style" type="uint" value="0"/></property>
  <property name="plugin-9" type="string" value="launcher"><property name="show-label" type="bool" value="true"/><property name="items" type="array"><value type="string" value="9-search.desktop"/></property></property>
  <property name="plugin-3" type="string" value="whiskermenu"/>
  <property name="plugin-7" type="string" value="tasklist"><property name="flat-buttons" type="bool" value="true"/><property name="show-labels" type="bool" value="true"/><property name="grouping" type="uint" value="0"/></property>
  <property name="plugin-4" type="string" value="systray"/>
  <property name="plugin-5" type="string" value="power-manager-plugin"/>
  <property name="plugin-6" type="string" value="clock"><property name="mode" type="uint" value="2"/><property name="digital-layout" type="uint" value="3"/><property name="digital-time-format" type="string" value="%a %d %b  %H:%M"/></property>
  $P2_PLUGS
  $PLUG3
 </property>
</channel>
EOF_X
(xfce4-panel >/dev/null 2>&1 &) ; sleep 2
"$CFG/conky-glass/start.sh" >/dev/null 2>&1 &
echo "Done. Log out/in once for GTK4 + xfwm4 theme to fully apply. Disable rail: RAIL=0 bash setup.sh"
