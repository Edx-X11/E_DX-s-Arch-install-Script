#!/usr/bin/env bash
# edx-apply-rice — applies (or re-applies) the E_DX Blood Moon look to KDE Plasma.
#   edx-apply-rice                       re-apply everything
#   edx-apply-rice --wallpaper ~/pic.png use your own wallpaper
#   edx-apply-rice --first-login         used by autostart, runs once
set -uo pipefail

MARK="$HOME/.config/edx-rice-applied"
AUTOSTART="$HOME/.config/autostart/edx-first-login.desktop"
WALLPAPER=""
FIRST=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --first-login) FIRST=1 ;;
    --wallpaper)   [[ -f "${2:-}" ]] || { echo "usage: edx-apply-rice --wallpaper FILE"; exit 1; }
                   WALLPAPER="$(realpath "$2")"; shift ;;
  esac
  shift
done

if [[ $FIRST == 1 ]]; then
  [[ -f "$MARK" ]] && exit 0
  for _ in $(seq 60); do pgrep -x plasmashell >/dev/null && break; sleep 1; done
  sleep 5   # let Plasma finish starting
fi

kw() { kwriteconfig6 "$@"; }

# Virtual desktops I-IV, each with a moon phase (the pager in the top bar shows these names)
kw --file kwinrc --group Desktops --key Number 4
kw --file kwinrc --group Desktops --key Rows 1
i=1; for n in "🌒 I" "🌓 II" "🌔 III" "🌕 IV"; do kw --file kwinrc --group Desktops --key "Name_$i" "$n"; i=$((i+1)); done

# Blur + translucency for the frosted look
kw --file kwinrc --group Plugins --key blurEnabled true
kw --file kwinrc --group Plugins --key contrastEnabled true
kw --file kwinrc --group Effect-blur --key BlurStrength 10
kw --file kwinrc --group Effect-blur --key NoiseStrength 4

# Keyboard layout from the system setting the installer wrote
layout="$(grep -oP 'XkbLayout"\s+"\K[^"]+' /etc/X11/xorg.conf.d/00-keyboard.conf 2>/dev/null || echo gb)"
kw --file kxkbrc --group Layout --key LayoutList "$layout"
kw --file kxkbrc --group Layout --key Use true

# Fonts + default terminal
kw --file kdeglobals --group General --key font  "Inter,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
kw --file kdeglobals --group General --key fixed "JetBrainsMono Nerd Font,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
kw --file kdeglobals --group General --key TerminalApplication kitty
kw --file kdeglobals --group General --key TerminalService kitty.desktop

# Look-and-feel package: panels, dock, desktop widgets, colours, icons
plasma-apply-lookandfeel -a com.edx.bloodmoon --resetLayout || echo "look-and-feel apply failed"
plasma-apply-colorscheme BloodMoon || true
WP="${WALLPAPER:-/usr/share/wallpapers/EdxBloodMoon/contents/images/2560x1440.jpg}"
plasma-apply-wallpaperimage "$WP" || true
plasma-apply-cursortheme capitaine-cursors >/dev/null 2>&1 || true

# Lock screen: same wallpaper
kw --file kscreenlockerrc --group Greeter --key WallpaperPlugin org.kde.image
kw --file kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General --key Image "file://$WP"

# Boot splash: the Blood Moon one from the look-and-feel package
kw --file ksplashrc --group KSplash --key Engine KSplashQML
kw --file ksplashrc --group KSplash --key Theme com.edx.bloodmoon

# Konsole: Blood Moon profile as the default (kitty stays the main terminal)
kw --file konsolerc --group "Desktop Entry" --key DefaultProfile BloodMoon.profile

# btop: Blood Moon theme, transparent background (btop fills in the rest of its config)
mkdir -p "$HOME/.config/btop"
if [[ -f "$HOME/.config/btop/btop.conf" ]]; then
  sed -i 's/^color_theme = .*/color_theme = "bloodmoon"/; s/^theme_background = .*/theme_background = False/' "$HOME/.config/btop/btop.conf"
else
  printf 'color_theme = "bloodmoon"\ntheme_background = False\n' > "$HOME/.config/btop/btop.conf"
fi

# Ask KWin to reload its settings
dbus-send --session --type=signal /KWin org.kde.KWin.reloadConfig 2>/dev/null || true

# Spotify (for the dock) from Flathub, per-user, in the background
if [[ $FIRST == 1 ]] && command -v flatpak >/dev/null && ! flatpak info com.spotify.Client >/dev/null 2>&1; then
  ( flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo &&
    flatpak install --user -y --noninteractive flathub com.spotify.Client ) >/tmp/edx-flatpak.log 2>&1 &
fi

mkdir -p "$(dirname "$MARK")"; touch "$MARK"
rm -f "$AUTOSTART"
command -v notify-send >/dev/null && notify-send -i preferences-desktop-theme "E_DX Blood Moon" \
  "Rice applied. Spotify is installing in the background. Run 'edx-steamvr-fix' after installing SteamVR."
wait
