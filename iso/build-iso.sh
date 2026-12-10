#!/usr/bin/env bash
# Builds an "E_DX Arch" live ISO: the latest official Arch live environment
# (archiso releng profile) with this installer baked in, so there's nothing
# to download before running it. Run on an existing Arch install:
#   sudo ./iso/build-iso.sh            -> ./out/edx-arch-YYYY.MM.DD-x86_64.iso
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "Run with sudo."; exit 1; }

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="${WORK:-/var/tmp/edx-archiso}"
OUT="${OUT:-$REPO_DIR/out}"

pacman -S --needed --noconfirm archiso rsync
rm -rf "$WORK"; mkdir -p "$WORK" "$OUT"
cp -r /usr/share/archiso/configs/releng "$WORK/profile"
P="$WORK/profile"

# Branding
sed -i 's/^iso_name=.*/iso_name="edx-arch"/;
        s/^iso_label="ARCH_/iso_label="EDX_ARCH_/;
        s/^iso_publisher=.*/iso_publisher="E_DX <https:\/\/github.com\/Edx-X11>"/;
        s/^iso_application=.*/iso_application="E_DX Arch Linux installer"/' "$P/profiledef.sh"

# Ship the installer (LF line endings, executable)
mkdir -p "$P/airootfs/root/ArchScript"
rsync -a --exclude out --exclude .git "$REPO_DIR/" "$P/airootfs/root/ArchScript/"
find "$P/airootfs/root/ArchScript" -name '*.sh' -exec sed -i 's/\r$//' {} +
sed -i '/^file_permissions=(/a \  ["/root/ArchScript/archv3.sh"]="0:0:755"\n  ["/root/ArchScript/iso/build-iso.sh"]="0:0:755"' "$P/profiledef.sh"

# Tools the installer uses that releng may not have
printf '%s\n' git jq rsync >> "$P/packages.x86_64"
sort -u -o "$P/packages.x86_64" "$P/packages.x86_64"

# Login message + shortcut
cat >> "$P/airootfs/etc/motd" <<'EOF'

  E_DX Arch  —  type  edx-install  to start the installer
  (Wi-Fi first? run: iwctl)

EOF
mkdir -p "$P/airootfs/usr/local/bin"
printf '#!/bin/sh\ncd /root/ArchScript && exec ./archv3.sh "$@"\n' > "$P/airootfs/usr/local/bin/edx-install"
sed -i '/^file_permissions=(/a \  ["/usr/local/bin/edx-install"]="0:0:755"' "$P/profiledef.sh"

mkarchiso -v -w "$WORK/work" -o "$OUT" "$P"
echo; echo "ISO ready in $OUT"; ls -lh "$OUT"/*.iso
