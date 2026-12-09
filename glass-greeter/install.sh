#!/usr/bin/env bash
# Debian 13 + LightDM: nody-greeter with glass/crimson video-background theme.
# Usage: bash install.sh            (optional: VIDEO=/path/to/loop.mp4|webm bash install.sh)
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
S=""; [ "$(id -u)" = 0 ] || S=sudo
THEME=glass-crimson; TDIR=/usr/share/web-greeter/themes/$THEME
LC=/etc/lightdm/lightdm.conf; YML=/etc/lightdm/web-greeter.yml; ST=/etc/lightdm/.glass-state

echo "== Packages =="
$S apt-get update
$S apt-get install -y lightdm curl ca-certificates python3 ffmpeg imagemagick

echo "== nody-greeter =="
NODY_BIN="$(command -v nody-greeter 2>/dev/null || find /opt /usr -maxdepth 4 \( -type f -o -type l \) -name nody-greeter 2>/dev/null | head -1 || true)"
if [ -z "$NODY_BIN" ]; then
  DEB="${NODY_DEB:-/tmp/nody-greeter.deb}"
  if [ ! -f "$DEB" ]; then
    URL=$(curl -fsSL https://api.github.com/repos/JezerM/nody-greeter/releases/latest | python3 -c '
import sys,json
a=[x["browser_download_url"] for x in json.load(sys.stdin)["assets"] if x["name"].endswith(".deb")]
pick=[u for k in ("debian","ubuntu","") for u in a if k in u.lower()]
print(pick[0] if pick else "")')
    [ -n "$URL" ] || { echo "Could not find a nody-greeter .deb. Download one from github.com/JezerM/nody-greeter/releases and run: NODY_DEB=/path/file.deb bash install.sh"; exit 1; }
    curl -fL "$URL" -o "$DEB"
  fi
  $S apt install -y "$DEB" || { $S dpkg -i "$DEB"; $S apt-get install -f -y; }
  NODY_BIN="$(command -v nody-greeter 2>/dev/null || find /opt /usr -maxdepth 4 \( -type f -o -type l \) -name nody-greeter 2>/dev/null | head -1 || true)"
fi
if [ ! -f /usr/share/xgreeters/nody-greeter.desktop ]; then
  if [ -n "$NODY_BIN" ]; then
    $S mkdir -p /usr/share/xgreeters
    printf '[Desktop Entry]\nName=Nody Greeter\nComment=Web Greeter\nExec=%s\nType=Application\n' "$NODY_BIN" | $S tee /usr/share/xgreeters/nody-greeter.desktop >/dev/null
  else
    echo "nody-greeter binary and .desktop missing - aborting before touching LightDM config."
    exit 1
  fi
fi

echo "== Backups =="
$S mkdir -p $ST
if [ ! -e $ST/done ]; then
  if [ -f $LC ]; then $S cp -a $LC $LC.glass-bak; else $S touch $ST/no-lightdm-conf; fi
  if [ -f $YML ]; then $S cp -a $YML $YML.glass-bak; else $S touch $ST/no-yml; fi
  $S touch $ST/done
fi
echo "Backed up to $LC.glass-bak (if it existed)."

echo "== Theme + media =="
$S rm -rf "$TDIR"; $S mkdir -p "$TDIR/assets"
$S cp "$HERE"/theme/index.html "$HERE"/theme/style.css "$HERE"/theme/app.js "$TDIR/"
TMP=$(mktemp -d)
if [ -z "${VIDEO:-}" ] && [ -f "$HERE/../Wallpaper (20).mp4" ]; then
  VIDEO="$HERE/../Wallpaper (20).mp4"
fi
if [ -n "${VIDEO:-}" ] && [ -f "$VIDEO" ]; then
  EXT="${VIDEO##*.}"; cp "$VIDEO" "$TMP/bg.$EXT"
  ffmpeg -loglevel error -y -ss 2 -i "$VIDEO" -frames:v 1 "$TMP/bg.jpg" || true
else
  echo "Generating a seamless 10s crimson glow loop (takes a minute)..."
  P='2*PI*T/10'
  A="exp(-(pow(X-W*(0.72+0.12*cos($P)),2)+pow(Y-H*(0.30+0.12*sin($P)),2))/(2*pow(0.30*H,2)))"
  B="exp(-(pow(X-W*(0.20+0.10*cos($P+3)),2)+pow(Y-H*(0.80+0.10*sin($P+3)),2))/(2*pow(0.35*H,2)))"
  ffmpeg -loglevel error -y -f lavfi -i "color=c=black:s=960x540:r=30:d=10" \
    -vf "format=gbrp,geq=r='8+200*$A+110*$B':g='6+14*$A+6*$B':b='10+24*$A+14*$B',scale=1920:1080:flags=bicubic,format=yuv420p" \
    -c:v libx264 -crf 22 -preset fast -movflags +faststart -an "$TMP/bg.mp4" || true
  [ -f "$TMP/bg.mp4" ] && ffmpeg -loglevel error -y -i "$TMP/bg.mp4" -c:v libvpx-vp9 -crf 34 -b:v 0 -row-mt 1 -cpu-used 4 -an "$TMP/bg.webm" || true
  [ -f "$TMP/bg.mp4" ] && ffmpeg -loglevel error -y -ss 3 -i "$TMP/bg.mp4" -frames:v 1 "$TMP/bg.jpg" || true
fi
[ -f "$TMP/bg.jpg" ] || convert -size 1920x1080 radial-gradient:'#7a0a14-#06060a' "$TMP/bg.jpg"
$S cp "$TMP"/bg.* "$TDIR/assets/"; rm -rf "$TMP"
$S chmod -R a+rX "$TDIR"

echo "== Greeter config =="
if [ -f $YML ]; then $S sed -i -E "s/^(\s*theme:).*/\1 $THEME/" $YML
else
  printf 'greeter:\n  debug_mode: false\n  detect_theme_errors: true\n  screensaver_timeout: 300\n  secure_mode: true\n  theme: %s\n  icon_theme:\n  time_language:\nbranding:\n  background_images_dir: /usr/share/backgrounds\n  logo_image:\n  user_image:\n' "$THEME" | $S tee $YML >/dev/null
fi
$S mkdir -p /etc/lightdm/lightdm.conf.d
printf '[Seat:*]\ngreeter-session=nody-greeter\n' | $S tee /etc/lightdm/lightdm.conf.d/50-glass-greeter.conf >/dev/null
# lightdm.conf is read last and would override the drop-in, so disable any greeter-session there
[ -f $LC ] && $S sed -i -E 's/^(\s*greeter-session\s*=)/#glass-disabled: \1/' $LC

echo "== Revert tool =="
$S tee /usr/local/sbin/glass-greeter-revert >/dev/null <<'EOF_R'
#!/bin/sh
# Restores LightDM config and removes the glass theme.  PURGE=1 also removes nody-greeter.
[ "$(id -u)" = 0 ] || exec sudo PURGE="${PURGE:-0}" "$0" "$@"
LC=/etc/lightdm/lightdm.conf; YML=/etc/lightdm/web-greeter.yml; ST=/etc/lightdm/.glass-state
[ -f $LC.glass-bak ] && { cp -a $LC.glass-bak $LC; rm -f $LC.glass-bak; }
if [ -f $YML.glass-bak ]; then cp -a $YML.glass-bak $YML; rm -f $YML.glass-bak; elif [ -f $ST/no-yml ]; then rm -f $YML; fi
rm -f /etc/lightdm/lightdm.conf.d/50-glass-greeter.conf
rm -rf /usr/share/web-greeter/themes/glass-crimson $ST
[ "${PURGE:-0}" = 1 ] && apt-get purge -y nody-greeter
echo "Reverted. Reboot (or restart lightdm from a TTY) to get your old login screen back."
EOF_R
$S chmod +x /usr/local/sbin/glass-greeter-revert
cp "$HERE/uninstall.sh" "$HOME/glass-greeter-uninstall.sh" 2>/dev/null || true

echo; echo "Effective greeter-session:"; lightdm --show-config 2>/dev/null | grep -i 'greeter-session' || true
echo "Done. Reboot to see it. If anything breaks: Ctrl+Alt+F3, log in, run: sudo glass-greeter-revert"
