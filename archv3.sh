#!/usr/bin/env bash
# =============================================================================
#  E_DX's Arch Install Script  —  v3 "Blood Moon"
#  https://github.com/Edx-X11/E_DX-s-Arch-install-Script
#
#  Run from the official Arch ISO (UEFI only), or from the custom ISO built by
#  iso/build-iso.sh. Every setting below can be overridden from the shell, e.g.
#     DISK=/dev/nvme0n1 INSTALL_VR=0 ./archv3.sh
#
#  WARNING: the target disk is WIPED. You will be asked to confirm.
# =============================================================================
set -Eeuo pipefail

# ----------------------------- settings --------------------------------------
USERNAME="${USERNAME:-edx}"
HOSTNAME="${HOSTNAME_OVERRIDE:-gr0m}"
TIMEZONE="${TIMEZONE:-Europe/London}"
LOCALE="${LOCALE:-en_GB.UTF-8}"
KEYMAP="${KEYMAP:-uk}"            # console keymap
XKB_LAYOUT="${XKB_LAYOUT:-gb}"    # desktop keyboard layout
BOOT_NAME="${BOOT_NAME:-Redacted Linux}"
MIRROR_COUNTRY="${MIRROR_COUNTRY:-GB}"
DISK="${DISK:-}"                  # empty = ask
GPU_DRIVER="${GPU_DRIVER:-auto}"  # auto | nvidia | nvidia-legacy | nouveau | amd | intel | none

INSTALL_GAMING="${INSTALL_GAMING:-1}"   # Steam, gamemode, MangoHud, Gamescope, ProtonUp-Qt
INSTALL_VRC="${INSTALL_VRC:-1}"         # ALCOM, Unity Hub, VRCX
INSTALL_VR="${INSTALL_VR:-1}"           # SteamVR helpers, Envision (Monado), WiVRn, xr-hardware
INSTALL_RICE="${INSTALL_RICE:-1}"       # Blood Moon KDE Plasma rice
INSTALL_GROMFETCH="${INSTALL_GROMFETCH:-1}"
INSTALL_WEATHER="${INSTALL_WEATHER:-1}"
INSTALL_RBI="${INSTALL_RBI:-1}"         # the RBI package repo: RBiPlaneDE, RB-Term, RB-Files, RBIScript, RBI apps

GITHUB_USER="Edx-X11"
REPO_URL="https://github.com/${GITHUB_USER}/E_DX-s-Arch-install-Script"
LOG="/tmp/edx-install.log"

# ----------------------------- helpers ---------------------------------------
C_ROSE=$'\e[38;2;217;138;143m'; C_DIM=$'\e[2m'; C_RED=$'\e[31m'; C_OFF=$'\e[0m'
info() { printf '%s==>%s %s\n' "$C_ROSE" "$C_OFF" "$*"; }
warn() { printf '%s!!%s  %s\n' "$C_RED" "$C_OFF" "$*" >&2; }
die()  { warn "$*"; exit 1; }
trap 'warn "Failed at line $LINENO. Full log: $LOG"' ERR

banner() {
cat <<EOF
${C_ROSE}
   ███████╗    ██████╗ ██╗  ██╗
   ██╔════╝    ██╔══██╗╚██╗██╔╝   Arch install script v3
   █████╗      ██║  ██║ ╚███╔╝    KDE Plasma · NVIDIA · Steam · VR · VRChat
   ██╔══╝      ██║  ██║ ██╔██╗
   ███████╗███╗██████╔╝██╔╝ ██╗   log: ${LOG}
   ╚══════╝╚══╝╚═════╝ ╚═╝  ╚═╝
${C_OFF}
EOF
}

ask_password() { # $1 = label, result in REPLY_PW
  local a b
  while true; do
    read -rsp "  ${1} password: " a; echo
    read -rsp "  Repeat ${1} password: " b; echo
    [[ -n "$a" && "$a" == "$b" ]] && { REPLY_PW="$a"; return; }
    warn "Passwords empty or don't match, try again."
  done
}

part() { # partition path for disk $1, number $2 (handles nvme0n1p1 / sda1)
  [[ "$1" =~ [0-9]$ ]] && echo "${1}p${2}" || echo "${1}${2}"
}

# ----------------------------- preflight -------------------------------------
[[ $EUID -eq 0 ]] || die "Run this as root from the Arch ISO."
[[ -d /sys/firmware/efi/efivars ]] || die "Not booted in UEFI mode. Enable UEFI in your BIOS and boot the ISO again."
exec > >(tee -a "$LOG") 2>&1
banner
curl -fsI --max-time 10 https://archlinux.org >/dev/null 2>&1 || ping -c1 -W3 archlinux.org >/dev/null 2>&1 \
  || die "No internet. Use 'iwctl' for Wi-Fi, then re-run."

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ ( "$INSTALL_RICE" == 1 && ! -d "$SCRIPT_DIR/rice" ) || ! -d "$SCRIPT_DIR/tools" ]]; then
  info "Rice files not next to the script, fetching the repo..."
  pacman -Sy --noconfirm --needed git >/dev/null
  rm -rf /tmp/edx-repo && git clone --depth 1 "$REPO_URL" /tmp/edx-repo
  if [[ -d /tmp/edx-repo/rice ]]; then SCRIPT_DIR=/tmp/edx-repo
  else warn "No rice/ folder in the repo yet; skipping the rice."; INSTALL_RICE=0; fi
fi

# ----------------------------- hardware detection ----------------------------
# Everything found here is printed, logged, and handed to the chroot as flags.
HW_PKGS=()      # extra repo packages picked from the hardware
HW_AUR=()       # extra AUR packages picked from the hardware
HW_NOTES=()     # human-readable summary

# CPU microcode
if grep -q GenuineIntel /proc/cpuinfo; then UCODE=intel-ucode
elif grep -q AuthenticAMD /proc/cpuinfo; then UCODE=amd-ucode
else UCODE=""; fi

# Laptop or desktop (battery present = laptop)
IS_LAPTOP=0; compgen -G "/sys/class/power_supply/BAT*" >/dev/null && IS_LAPTOP=1

# ---- GPUs ----
GPU_LINES="$(lspci -nn | grep -Ei 'vga|3d controller|display controller' || true)"
HAS_NVIDIA=0; HAS_AMD=0; HAS_INTEL=0; NV_GEN=""
grep -qi nvidia <<<"$GPU_LINES" && HAS_NVIDIA=1
grep -qiE 'advanced micro devices|amd/ati|\bati\b' <<<"$GPU_LINES" && HAS_AMD=1
grep -qi 'intel' <<<"$GPU_LINES" && HAS_INTEL=1
if [[ $HAS_NVIDIA == 1 ]]; then
  # lspci names the chip, e.g. "AD107 [GeForce RTX 4060]" -> AD = Ada Lovelace
  NV_GEN="$(grep -i nvidia <<<"$GPU_LINES" | grep -oE '\b(GB|AD|GA|TU|GV|GP|GM|GK|GF)[0-9]{3}' | head -n1 | cut -c1-2 || true)"
fi
if [[ "$GPU_DRIVER" == auto ]]; then
  if [[ $HAS_NVIDIA == 1 ]]; then
    case "$NV_GEN" in
      GB|AD|GA|TU|"") GPU_DRIVER=nvidia ;;         # Turing (RTX 20 / GTX 16) and newer: open modules
      GV|GP|GM)       GPU_DRIVER=nvidia-legacy ;;  # Volta/Pascal/Maxwell: 580xx branch from the AUR
      *)              GPU_DRIVER=nouveau ;;        # Kepler and older: no supported proprietary driver
    esac
  elif [[ $HAS_AMD == 1 ]]; then GPU_DRIVER=amd
  elif [[ $HAS_INTEL == 1 ]]; then GPU_DRIVER=intel
  else GPU_DRIVER=none; fi
fi
# Hybrid graphics: an iGPU next to the NVIDIA card (most gaming laptops)
# (a desktop CPU with an iGPU next to an NVIDIA card is NOT hybrid: the monitor is on the NVIDIA card)
HYBRID=0
if [[ $HAS_NVIDIA == 1 && ( $HAS_INTEL == 1 || $HAS_AMD == 1 ) ]]; then
  [[ $HAS_INTEL == 1 ]] && HW_PKGS+=(mesa lib32-mesa vulkan-intel lib32-vulkan-intel intel-media-driver)
  [[ $HAS_AMD   == 1 ]] && HW_PKGS+=(mesa lib32-mesa vulkan-radeon lib32-vulkan-radeon)
  if [[ $IS_LAPTOP == 1 ]]; then
    HYBRID=1; HW_PKGS+=(nvidia-prime switcheroo-control)
    HW_NOTES+=("Hybrid graphics: iGPU runs the desktop; launch games/VR on NVIDIA with 'prime-run'")
  else
    HW_NOTES+=("CPU graphics also found: plug your monitor and headset into the NVIDIA card")
  fi
fi
GPU_NAME="$( (grep -i nvidia <<<"$GPU_LINES" || echo "$GPU_LINES") | head -n1 | sed -E 's/^[^ ]+ [^:]+: //; s/ \[[0-9a-f]{4}:[0-9a-f]{4}\].*//' )"
HW_NOTES+=("GPU: ${GPU_NAME:-none found} -> driver '$GPU_DRIVER'")
[[ $GPU_DRIVER == nvidia-legacy ]] && HW_NOTES+=("Older NVIDIA card ($NV_GEN): using nvidia-580xx-dkms, Arch's main driver no longer supports it")
[[ $GPU_DRIVER == nouveau ]] && HW_NOTES+=("Very old NVIDIA card ($NV_GEN): open-source nouveau only, VR will not be usable")

# ---- Audio ----
AUDIO_PCI="$(lspci | grep -Ei 'audio|multimedia' || true)"
USB_ALL="$(lsusb 2>/dev/null || true)"
USB_SYS="${USB_SYS:-/sys/bus/usb/devices}"
usb_audio_devices() { # one line per USB device with an audio interface: "vid:pid Manufacturer Product"
  local i d seen=" "
  for i in "$USB_SYS"/*:*; do
    [[ -r "$i/bInterfaceClass" && "$(<"$i/bInterfaceClass")" == 01 ]] || continue
    d="${i%%:*}"; [[ "$seen" == *" $d "* ]] && continue; seen+="$d "
    printf '%s:%s %s %s\n' "$(<"$d/idVendor")" "$(<"$d/idProduct")" \
      "$(cat "$d/manufacturer" 2>/dev/null || true)" "$(cat "$d/product" 2>/dev/null || true)"
  done
}
AUDIO_USB="$(usb_audio_devices || true)"
AUDIO_SOF=0; AUDIO_USB_IF=0; AUDIO_HDA=0; AUDIO_VR=0
# Intel Smart Sound / SOF (most laptops since ~2019): no sound at all without SOF firmware.
# Best signal: the live ISO kernel already loaded the SOF driver. Backup: Intel DSP shows up
# as a "Multimedia audio controller" (class 0401), plain HD Audio is "Audio device" (0403).
if grep -q '^snd_sof' /proc/modules 2>/dev/null \
   || grep -iE 'intel' <<<"$AUDIO_PCI" | grep -qiE 'multimedia audio controller|smart sound'; then
  AUDIO_SOF=1; HW_PKGS+=(sof-firmware alsa-ucm-conf alsa-firmware)
  HW_NOTES+=("Audio: Intel Smart Sound (SOF) -> sof-firmware + UCM profiles")
fi
# Classic HD Audio codec (Realtek etc. on the motherboard)
grep -qiE 'high definition audio|hd audio|azalia|audio controller' <<<"$AUDIO_PCI" && AUDIO_HDA=1
# USB audio interfaces / DACs / streaming mixers
# matched by USB vendor ID first (Focusrite 1235, TC-Helicon 1220, Rode 19f7, Shure 14ed, Elgato 0fd9,
# MOTU 07fd, Behringer 1397, RME 2a39, Audient 2708, NI 17cc, M-Audio 0763, Zoom 1686, Yamaha/Steinberg 0499,
# Schiit 30be, FiiO 2972, Audio-Technica 0909, PreSonus 194f, Universal Audio 2b5a), then by name
if grep -qiE '^(1235|1220|19f7|14ed|0fd9|07fd|1397|2a39|2708|17cc|0763|1686|0499|30be|2972|0909|194f|2b5a):|focusrite|behringer|\bmotu\b|audient|presonus|\brme\b|r[oø]de|shure|universal audio|schiit|fiio|tc-helicon|steinberg|native instruments|m-audio|audio-technica' <<<"$AUDIO_USB"; then
  AUDIO_USB_IF=1; HW_PKGS+=(realtime-privileges alsa-utils qpwgraph)
  HW_NOTES+=("Audio: USB audio interface -> realtime priority + low-latency PipeWire profile")
  if grep -qiE '^1220:|tc-helicon' <<<"$AUDIO_USB"; then HW_AUR+=(goxlr-utility); HW_NOTES+=("Audio: GoXLR -> goxlr-utility"); fi
fi
# VR headset audio (HTC 0bb4, Valve 28de, Bigscreen): keep it awake (stops pops / silent headset)
if grep -qiE 'ID (0bb4|28de|35bd):' <<<"$USB_ALL"; then
  AUDIO_VR=1; HW_NOTES+=("VR headset on USB -> headset audio never suspends")
fi
[[ $AUDIO_HDA == 1 && $IS_LAPTOP == 0 ]] && HW_NOTES+=("Audio: onboard HD Audio on a desktop -> codec power-save off (fixes popping)")
if [[ $IS_LAPTOP == 1 ]]; then HW_PKGS+=(power-profiles-daemon); HW_NOTES+=("Laptop -> power-profiles-daemon, audio power-saving kept on"); fi

info "CPU microcode: ${UCODE:-none}"
for n in "${HW_NOTES[@]}"; do info "$n"; done
read -rp "  Hardware look right? Enter to continue, Ctrl+C to abort (override with GPU_DRIVER=...). "

# ----------------------------- questions -------------------------------------
if [[ -z "$DISK" ]]; then
  echo; info "Available disks:"
  lsblk -dpno NAME,TYPE,SIZE,MODEL | awk '$2=="disk"{ $2=""; print "    " $0 }'
  read -rp "  Install to which disk (e.g. /dev/nvme0n1): " DISK
fi
[[ "$DISK" == /dev/* ]] || DISK="/dev/$DISK"     # accept "nvme0n1" as well as "/dev/nvme0n1"
[[ -b "$DISK" && "$(lsblk -dno TYPE "$DISK")" == disk ]] || die "$DISK is not a whole disk."
if findmnt -rno SOURCE | grep -q "^${DISK}" && ! findmnt -rno SOURCE,TARGET | grep -q "^${DISK}.* /mnt"; then
  die "$DISK is in use (is it the USB stick you booted from?)."
fi

read -rp "  Username [$USERNAME]: " _u; USERNAME="${_u:-$USERNAME}"
read -rp "  Hostname [$HOSTNAME]: " _h; HOSTNAME="${_h:-$HOSTNAME}"
[[ "$HOSTNAME" =~ ^[a-zA-Z0-9][a-zA-Z0-9-]{0,62}$ ]] || die "Invalid hostname (letters, digits, dashes)."
[[ "$USERNAME" =~ ^[a-z_][a-z0-9_-]*$ ]] || die "Invalid username."
echo; ask_password "root"; ROOT_PW="$REPLY_PW"
ask_password "$USERNAME"; USER_PW="$REPLY_PW"

echo
warn "EVERYTHING on $DISK will be erased:"
lsblk "$DISK" | sed 's/^/    /'
read -rp "  Type the disk name again ($DISK) to continue: " confirm
[[ "$confirm" == "$DISK" ]] || die "Cancelled."

# ----------------------------- disk ------------------------------------------
info "Partitioning $DISK (1 GiB EFI + Btrfs root, swap is zram)"
timedatectl set-ntp true
umount -R /mnt 2>/dev/null || true
swapoff -a 2>/dev/null || true
wipefs -af "$DISK"
sgdisk --zap-all "$DISK"
sgdisk -n1:0:+1G -t1:ef00 -c1:EFI -n2:0:0 -t2:8300 -c2:ARCH "$DISK"
partprobe "$DISK"; udevadm settle; sleep 2
ESP="$(part "$DISK" 1)"; ROOT="$(part "$DISK" 2)"

mkfs.fat -F32 -n EFI "$ESP"
mkfs.btrfs -f -L ARCH "$ROOT"
mount "$ROOT" /mnt
for sv in @ @home @log @pkg @snapshots; do btrfs subvolume create "/mnt/$sv"; done
umount /mnt
OPTS="noatime,compress=zstd:1"
mount -o "$OPTS,subvol=@" "$ROOT" /mnt
mkdir -p /mnt/{home,var/log,var/cache/pacman/pkg,.snapshots,boot/efi}
mount -o "$OPTS,subvol=@home"      "$ROOT" /mnt/home
mount -o "$OPTS,subvol=@log"       "$ROOT" /mnt/var/log
mount -o "$OPTS,subvol=@pkg"       "$ROOT" /mnt/var/cache/pacman/pkg
mount -o "$OPTS,subvol=@snapshots" "$ROOT" /mnt/.snapshots
mount "$ESP" /mnt/boot/efi

# ----------------------------- base system -----------------------------------
info "Picking fast $MIRROR_COUNTRY mirrors"
reflector --country "$MIRROR_COUNTRY" --protocol https --age 12 --sort rate --latest 10 \
  --save /etc/pacman.d/mirrorlist || warn "reflector failed, keeping the ISO mirrorlist"

sed -i 's/^#ParallelDownloads.*/ParallelDownloads = 10/' /etc/pacman.conf
sed -i '/^#\[multilib\]/{N;s/#//g}' /etc/pacman.conf
pacman -Sy --noconfirm archlinux-keyring

info "Installing the base system"
pacstrap -K /mnt base base-devel linux linux-headers linux-lts linux-lts-headers \
  linux-firmware $UCODE btrfs-progs grub efibootmgr networkmanager sudo git \
  vim nano reflector zram-generator man-db pciutils usbutils python curl wget

genfstab -U /mnt >> /mnt/etc/fstab

# ----------------------------- hand over to chroot ---------------------------
mkdir -p /mnt/root/edx
declare -p USERNAME HOSTNAME TIMEZONE LOCALE KEYMAP XKB_LAYOUT BOOT_NAME MIRROR_COUNTRY \
  GPU_DRIVER INSTALL_GAMING INSTALL_VRC INSTALL_VR INSTALL_RICE INSTALL_GROMFETCH \
  INSTALL_WEATHER INSTALL_RBI GITHUB_USER IS_LAPTOP HYBRID AUDIO_SOF AUDIO_USB_IF AUDIO_HDA AUDIO_VR \
  HW_PKGS HW_AUR > /mnt/root/edx/edx.env
printf '%s\n' "${HW_NOTES[@]}" > /mnt/root/edx/hardware.txt
[[ "$INSTALL_RICE" == 1 ]] && cp -r "$SCRIPT_DIR/rice" /mnt/root/edx/rice
cp "$SCRIPT_DIR/tools/"*.sh /mnt/root/edx/ 2>/dev/null || true

cat > /mnt/root/edx/chroot.sh <<'CHROOT'
#!/usr/bin/env bash
set -Eeuo pipefail
source /root/edx/edx.env
info() { printf '\e[38;2;217;138;143m==>\e[0m %s\n' "$*"; }
warn() { printf '\e[31m!!\e[0m  %s\n' "$*" >&2; echo "$*" >> /var/log/edx-install-warnings.log; }
pac()  { # if a package was renamed/removed upstream, skip it instead of killing the install
  pacman -S --noconfirm --needed "$@" && return 0
  warn "pacman failed, retrying without packages it can't find"
  local ok=() p
  pacman -Sy --noconfirm
  for p in "$@"; do
    if pacman -Si "$p" >/dev/null 2>&1 || pacman -Sg "$p" >/dev/null 2>&1; then ok+=("$p")
    else warn "Skipped missing package: $p"; fi
  done
  pacman -S --noconfirm --needed "${ok[@]}"
}

# ---- locale / time / host ---------------------------------------------------
ln -sf "/usr/share/zoneinfo/$TIMEZONE" /etc/localtime
hwclock --systohc
sed -i "s/^#\(${LOCALE} UTF-8\)/\1/; s/^#\(en_US.UTF-8 UTF-8\)/\1/" /etc/locale.gen
locale-gen
echo "LANG=$LOCALE" > /etc/locale.conf
echo "KEYMAP=$KEYMAP" > /etc/vconsole.conf
echo "$HOSTNAME" > /etc/hostname
cat > /etc/hosts <<EOF
127.0.0.1 localhost
::1       localhost
127.0.1.1 ${HOSTNAME}.localdomain ${HOSTNAME}
EOF
mkdir -p /etc/X11/xorg.conf.d
cat > /etc/X11/xorg.conf.d/00-keyboard.conf <<EOF
Section "InputClass"
    Identifier "system-keyboard"
    MatchIsKeyboard "on"
    Option "XkbLayout" "$XKB_LAYOUT"
EndSection
EOF

# ---- pacman -----------------------------------------------------------------
sed -i 's/^#ParallelDownloads.*/ParallelDownloads = 10/; s/^#Color/Color\nILoveCandy/' /etc/pacman.conf
sed -i '/^#\[multilib\]/{N;s/#//g}' /etc/pacman.conf
pacman -Syu --noconfirm

# ---- the RBI package repo ---------------------------------------------------
# https://packages.etworks.xyz/ : E_DX's own apps and desktop, built from their releases.
# Unsigned for now, hence SigLevel; pacman -Syu keeps them up to date afterwards.
if [[ "$INSTALL_RBI" == 1 ]] && ! grep -q '^\[rbi\]' /etc/pacman.conf; then
  printf '\n[rbi]\nSigLevel = Optional TrustAll\nServer = https://github.com/%s/rbi-packages/releases/download/repo\n' \
    "$GITHUB_USER" >> /etc/pacman.conf
  pacman -Sy --noconfirm || { warn "The RBI package repo isn't reachable; leaving it out"; INSTALL_RBI=0
    sed -i '/^\[rbi\]/,+2d' /etc/pacman.conf; }
fi

# ---- packages ---------------------------------------------------------------
info "Installing KDE Plasma + apps"
PKGS=(
  # desktop
  plasma-meta xdg-desktop-portal-kde xdg-user-dirs
  dolphin kitty konsole kate ark spectacle gwenview okular kcalc filelight
  partitionmanager kdeconnect plasma-systemmonitor kwalletmanager
  papirus-icon-theme
  # fonts
  noto-fonts noto-fonts-cjk noto-fonts-emoji ttf-jetbrains-mono-nerd ttf-liberation inter-font
  # audio / bluetooth / network
  pipewire pipewire-pulse pipewire-alsa pipewire-jack wireplumber lib32-pipewire pavucontrol
  bluez bluez-utils
  # shell + tools
  zsh zsh-autosuggestions zsh-syntax-highlighting starship btop htop
  unzip p7zip rsync fuse2 flatpak cmake gcc jq
  # weather script deps
  python-pyqt5 python-requests
  # btrfs snapshots
  snapper grub-btrfs inotify-tools
)
case "$GPU_DRIVER" in
  nvidia) PKGS+=(nvidia-open-dkms nvidia-utils lib32-nvidia-utils nvidia-settings
                 opencl-nvidia libva-nvidia-driver vulkan-icd-loader lib32-vulkan-icd-loader) ;;
  amd)    PKGS+=(mesa lib32-mesa vulkan-radeon lib32-vulkan-radeon) ;;
  intel)  PKGS+=(mesa lib32-mesa vulkan-intel lib32-vulkan-intel intel-media-driver) ;;
  nvidia-legacy) PKGS+=(vulkan-icd-loader lib32-vulkan-icd-loader) ;;  # driver itself comes from the AUR
  nouveau|none)  PKGS+=(mesa lib32-mesa vulkan-nouveau lib32-vulkan-nouveau) ;;
esac
PKGS+=("${HW_PKGS[@]}")
# rice: script + serif fonts for the desktop clock, cursor theme, GTK apps follow the KDE colours
if [[ "$INSTALL_RICE" == 1 ]]; then PKGS+=(tex-gyre-fonts capitaine-cursors breeze-gtk kde-gtk-config); fi
GAMING_PKGS=(steam gamemode lib32-gamemode mangohud lib32-mangohud gamescope)
if [[ "$INSTALL_GAMING" == 1 && "$GPU_DRIVER" != nvidia-legacy ]]; then PKGS+=("${GAMING_PKGS[@]}"); fi
pac "${PKGS[@]}"

# ---- NVIDIA (RTX 4060 = Ada, uses the open kernel modules) ------------------
nvidia_setup() { # early KMS + suspend fixes; run once the driver is installed
  info "Configuring NVIDIA (early KMS, suspend fixes)"
  cat > /etc/modprobe.d/nvidia.conf <<'EOF'
options nvidia_drm modeset=1 fbdev=1
options nvidia NVreg_PreserveVideoMemoryAllocations=1 NVreg_TemporaryFilePath=/var/tmp
EOF
  grep -q nvidia_drm /etc/mkinitcpio.conf || \
    sed -i 's/^MODULES=(\(.*\))/MODULES=(\1 nvidia nvidia_modeset nvidia_uvm nvidia_drm)/; s/MODULES=( /MODULES=(/' /etc/mkinitcpio.conf
  sed -i '/^HOOKS=/ s/ kms//' /etc/mkinitcpio.conf
  systemctl enable nvidia-suspend.service nvidia-hibernate.service nvidia-resume.service || true
}
if [[ "$GPU_DRIVER" == nvidia ]]; then nvidia_setup; fi

# ---- audio + hardware tweaks ------------------------------------------------
info "Applying hardware-specific tweaks"
mkdir -p /etc/wireplumber/wireplumber.conf.d /etc/pipewire/pipewire.conf.d /etc/edx
# Desktop onboard codecs pop/click when they power down between sounds
if [[ "$AUDIO_HDA" == 1 && "$IS_LAPTOP" == 0 ]]; then
  echo 'options snd_hda_intel power_save=0 power_save_controller=N' > /etc/modprobe.d/edx-audio.conf
fi
# Never suspend audio devices on desktops or with a VR headset (stops cut-off first second + Vive dropouts)
if [[ "$IS_LAPTOP" == 0 || "$AUDIO_VR" == 1 ]]; then
  cat > /etc/wireplumber/wireplumber.conf.d/51-edx-no-suspend.conf <<'EOF'
monitor.alsa.rules = [
  {
    matches = [ { node.name = "~alsa_output.*" }, { node.name = "~alsa_input.*" } ]
    actions = { update-props = { session.suspend-timeout-seconds = 0 } }
  }
]
EOF
fi
# USB interfaces: low-latency default (good for VRChat voice + music); others: 44.1/48 kHz switching
if [[ "$AUDIO_USB_IF" == 1 ]]; then
  cat > /etc/pipewire/pipewire.conf.d/51-edx-lowlatency.conf <<'EOF'
context.properties = {
  default.clock.rate          = 48000
  default.clock.allowed-rates = [ 44100 48000 96000 ]
  default.clock.quantum       = 256
  default.clock.min-quantum   = 64
}
EOF
else
  cat > /etc/pipewire/pipewire.conf.d/50-edx-rate.conf <<'EOF'
context.properties = { default.clock.allowed-rates = [ 44100 48000 ] }
EOF
fi
if [[ "$IS_LAPTOP" == 1 ]]; then systemctl enable power-profiles-daemon || true; fi
if [[ "$HYBRID" == 1 ]]; then systemctl enable switcheroo-control || true; fi
install -Dm644 /root/edx/hardware.txt /etc/edx/hardware.txt
mkinitcpio -P

# ---- bootloader ---------------------------------------------------------------
info "Installing GRUB as \"$BOOT_NAME\""
sed -i "s/^GRUB_DISTRIBUTOR=.*/GRUB_DISTRIBUTOR=\"$BOOT_NAME\"/" /etc/default/grub
sed -i 's/^GRUB_TIMEOUT=.*/GRUB_TIMEOUT=3/' /etc/default/grub
if [[ "$GPU_DRIVER" == nvidia* ]]; then
  sed -i 's/^GRUB_CMDLINE_LINUX_DEFAULT="\(.*\)"/GRUB_CMDLINE_LINUX_DEFAULT="\1 nvidia_drm.modeset=1"/' /etc/default/grub
fi
grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=edx_grub
grub-install --target=x86_64-efi --efi-directory=/boot/efi --removable || warn "fallback EFI copy failed"
grub-mkconfig -o /boot/grub/grub.cfg

# ---- user ---------------------------------------------------------------------
info "Creating user $USERNAME"
if id "$USERNAME" >/dev/null 2>&1; then   # re-run after a failed install
  usermod -aG wheel,video,audio,input,storage -s /usr/bin/zsh "$USERNAME"
else
  useradd -m -G wheel,video,audio,input,storage -s /usr/bin/zsh "$USERNAME"
fi
if [[ "$AUDIO_USB_IF" == 1 ]]; then gpasswd -a "$USERNAME" realtime || warn "realtime group missing"; fi
echo '%wheel ALL=(ALL:ALL) ALL' > /etc/sudoers.d/10-wheel
chmod 440 /etc/sudoers.d/10-wheel
UHOME="/home/$USERNAME"

# ---- system services / tuning ---------------------------------------------------
cat > /etc/systemd/zram-generator.conf <<'EOF'
[zram0]
zram-size = min(ram / 2, 8192)
compression-algorithm = zstd
EOF
# VRChat / Unity / big Proton games want lots of memory maps
echo 'vm.max_map_count = 2147483642' > /etc/sysctl.d/80-gaming.conf
systemctl enable NetworkManager bluetooth fstrim.timer systemd-timesyncd
# Plasma 6.6+ ships Plasma Login Manager in plasma-meta; fall back to SDDM on older snapshots
if [[ -f /usr/lib/systemd/system/plasmalogin.service ]]; then
  systemctl enable plasmalogin
else
  pac sddm sddm-kcm && systemctl enable sddm
fi

# Snapper on the btrfs root (snapshots show up in the GRUB menu)
setup_snapper() {
  umount /.snapshots 2>/dev/null || true
  rmdir /.snapshots 2>/dev/null || true
  snapper --no-dbus -c root create-config / || return 1
  btrfs subvolume delete /.snapshots
  mkdir -p /.snapshots && mount /.snapshots && chmod 750 /.snapshots
  systemctl enable snapper-timeline.timer snapper-cleanup.timer grub-btrfsd
}
setup_snapper || { warn "snapper setup failed (snapshots off)"; mkdir -p /.snapshots; mount /.snapshots 2>/dev/null || true; }

# ---- AUR (paru) -------------------------------------------------------------------
info "Setting up paru for AUR packages"
echo "$USERNAME ALL=(ALL) NOPASSWD: ALL" > /etc/sudoers.d/99-edx-install
asuser() { sudo -u "$USERNAME" HOME="$UHOME" "$@"; }
build_helper() { asuser bash -c "cd /tmp && rm -rf $1 && git clone https://aur.archlinux.org/$1.git && cd $1 && makepkg -si --noconfirm"; }
# paru first; if its prebuilt binary doesn't match the current pacman, fall back to yay
build_helper paru-bin || { warn "paru failed, trying yay"; build_helper yay-bin; } || warn "No AUR helper, AUR packages skipped"

aur() { # install each package separately so one broken PKGBUILD doesn't stop the rest
  local p
  for p in "$@"; do
    info "AUR: $p"
    if command -v paru >/dev/null; then
      asuser paru -S --noconfirm --needed --skipreview --removemake "$p" || warn "AUR package failed: $p"
    elif command -v yay >/dev/null; then
      asuser yay -S --noconfirm --needed --answerdiff None --answerclean None --removemake "$p" || warn "AUR package failed: $p"
    else warn "AUR package skipped (no helper): $p"; fi
  done
}

AUR_PKGS=(brave-bin)
[[ "$INSTALL_GAMING" == 1 ]] && AUR_PKGS+=(protonup-qt)
[[ "$INSTALL_VRC"    == 1 ]] && AUR_PKGS+=(alcom-bin unityhub vrcx-bin)
[[ "$INSTALL_VR"     == 1 ]] && AUR_PKGS+=(xr-hardware envision-xr-git wivrn-server)
[[ "$INSTALL_RICE"   == 1 ]] && AUR_PKGS+=(plasma6-applets-plasmusic-toolbar)   # now-playing bar widget
[[ "$GPU_DRIVER" == nvidia-legacy ]] && AUR_PKGS=(nvidia-580xx-dkms nvidia-580xx-utils lib32-nvidia-580xx-utils "${AUR_PKGS[@]}")
AUR_PKGS+=("${HW_AUR[@]}")
aur "${AUR_PKGS[@]}"
if [[ "$GPU_DRIVER" == nvidia-legacy ]]; then
  if pacman -T nvidia-580xx-dkms >/dev/null; then nvidia_setup; mkinitcpio -P
  else warn "nvidia-580xx-dkms failed to build: you are on nouveau for now"; pac mesa lib32-mesa; fi
  if [[ "$INSTALL_GAMING" == 1 ]]; then pac "${GAMING_PKGS[@]}"; fi
fi

# ALCOM fallback: grab the official AppImage if the AUR build failed
if [[ "$INSTALL_VRC" == 1 ]] && ! pacman -T alcom >/dev/null 2>&1; then
  info "Installing ALCOM from the official AppImage instead"
  url="$(curl -fsSL https://api.github.com/repos/vrc-get/vrc-get/releases \
        | jq -r '[.[] | select(.tag_name|startswith("gui-v")) | select(.prerelease|not)][0].assets[]
                 | select(.name|test("x86_64\\.AppImage$")) | .browser_download_url' | head -n1)" || url=""
  if [[ -n "$url" ]]; then
    mkdir -p /opt/alcom && curl -fL "$url" -o /opt/alcom/ALCOM.AppImage && chmod +x /opt/alcom/ALCOM.AppImage
    cat > /usr/share/applications/alcom.desktop <<'EOF'
[Desktop Entry]
Name=ALCOM
Comment=VRChat Creator Companion alternative (vrc-get)
Exec=/opt/alcom/ALCOM.AppImage %U
Icon=applications-development
Terminal=false
Type=Application
Categories=Development;
MimeType=x-scheme-handler/vcc;
EOF
  else warn "Could not fetch ALCOM, get it from https://vrc-get.anatawa12.com/en/alcom/"; fi
fi
rm -f /etc/sudoers.d/99-edx-install

# ---- Flatpak apps ---------------------------------------------------------------------
flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo \
  && flatpak install -y --noninteractive --system flathub com.spotify.Client \
  || warn "Spotify Flatpak failed (it will retry at first login)"

# ---- gromfetch ---------------------------------------------------------------------
build_gromfetch() {
  rm -rf /tmp/gromfetch
  git clone --depth 1 "https://github.com/$GITHUB_USER/Gromfetch" /tmp/gromfetch || return 1
  # CMake 4 refuses cmake_minimum_required(VERSION 3.0) without the policy flag
  if cmake -S /tmp/gromfetch -B /tmp/gromfetch/build -DCMAKE_BUILD_TYPE=Release -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
     && cmake --build /tmp/gromfetch/build; then
    install -Dm755 /tmp/gromfetch/build/gromfetch /usr/local/bin/gromfetch
  else
    gcc -O2 -o /usr/local/bin/gromfetch /tmp/gromfetch/gromfetch.c
  fi
}
# ---- E_DX's apps from the RBI repo -----------------------------------------------
if [[ "$INSTALL_RBI" == 1 ]]; then
  info "Installing RBiPlaneDE, RB-Term, RB-Files, RBIScript and the RBI apps"
  pac rbi-desktop rbi-kernel || warn "Some RBI packages failed"
fi

# gromfetch comes with rbi-desktop; build it only if that didn't happen
if [[ "$INSTALL_GROMFETCH" == 1 ]] && ! command -v gromfetch >/dev/null; then
  info "Building gromfetch"
  build_gromfetch || warn "gromfetch build failed"
fi

# ---- E_DX weather script -----------------------------------------------------------
if [[ "$INSTALL_WEATHER" == 1 ]]; then
  info "Installing the E_DX weather checker"
  bash /root/edx/install-weather.sh || warn "weather script install failed"
fi

# ---- VR helpers ----------------------------------------------------------------------
if [[ "$INSTALL_VR" == 1 ]]; then
  install -Dm755 /root/edx/steamvr-fix.sh /usr/local/bin/edx-steamvr-fix 2>/dev/null || true
fi

# ---- shell ---------------------------------------------------------------------------
cat > "$UHOME/.zshrc" <<'EOF'
HISTFILE=~/.zsh_history; HISTSIZE=10000; SAVEHIST=10000
setopt autocd hist_ignore_dups share_history
autoload -Uz compinit && compinit
source /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh
source /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
alias ls='ls --color=auto' ll='ls -lah'
if (( $+commands[paru] )); then alias update='paru -Syu'; else alias update='yay -Syu'; fi
eval "$(starship init zsh)"
[[ -o interactive ]] && command -v gromfetch >/dev/null && gromfetch
EOF
echo '[[ $- == *i* ]] && command -v gromfetch >/dev/null && gromfetch' >> "$UHOME/.bashrc"

# ---- rice ----------------------------------------------------------------------------
if [[ "$INSTALL_RICE" == 1 && -d /root/edx/rice ]]; then
  info "Installing the Blood Moon rice"
  R=/root/edx/rice
  cp -r "$R/look-and-feel/com.edx.bloodmoon" /usr/share/plasma/look-and-feel/
  install -Dm644 "$R/colors/BloodMoon.colors" /usr/share/color-schemes/BloodMoon.colors
  cp -r "$R/wallpaper/EdxBloodMoon" /usr/share/wallpapers/
  install -Dm755 "$R/apply-rice.sh" /usr/local/bin/edx-apply-rice
  # desktop clock widget, moon icon, Konsole + btop themes
  mkdir -p /usr/share/plasma/plasmoids
  cp -r "$R/plasmoids/com.edx.bloodmoon.clock" /usr/share/plasma/plasmoids/
  install -Dm644 "$R/icons/edx-bloodmoon.png" /usr/share/pixmaps/edx-bloodmoon.png
  install -Dm644 "$R/konsole/BloodMoon.colorscheme" /usr/share/konsole/BloodMoon.colorscheme
  install -Dm644 "$R/konsole/BloodMoon.profile"     /usr/share/konsole/BloodMoon.profile
  install -Dm644 "$R/btop/bloodmoon.theme"          /usr/share/btop/themes/bloodmoon.theme
  # login screen wallpaper (Plasma Login Manager reads it only from /etc/plasmalogin.conf itself)
  if [[ -f /usr/lib/systemd/system/plasmalogin.service ]]; then
    if ! grep -q 'Wallpaper\]\[org.kde.image' /etc/plasmalogin.conf 2>/dev/null; then
      cat "$R/login/plasmalogin.conf" >> /etc/plasmalogin.conf
    fi
  elif [[ -d /usr/share/sddm/themes/breeze ]]; then
    printf '[General]\nbackground=/usr/share/wallpapers/EdxBloodMoon/contents/images/2560x1440.jpg\ntype=image\n' \
      > /usr/share/sddm/themes/breeze/theme.conf.user
  fi
  install -Dm644 "$R/kitty/kitty.conf" "$UHOME/.config/kitty/kitty.conf"
  install -Dm644 "$R/shell/starship.toml" "$UHOME/.config/starship.toml"
  mkdir -p "$UHOME/.config/autostart"
  cat > "$UHOME/.config/autostart/edx-first-login.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=E_DX first login setup
Exec=/usr/local/bin/edx-apply-rice --first-login
X-KDE-autostart-phase=2
OnlyShowIn=KDE;
EOF
fi

chown -R "$USERNAME:$USERNAME" "$UHOME"
asuser xdg-user-dirs-update || true
CHROOT

chmod +x /mnt/root/edx/chroot.sh
info "Configuring the new system (this is the long part: packages + AUR builds)"
CHROOT_OK=1
arch-chroot /mnt /root/edx/chroot.sh || CHROOT_OK=0

# Passwords are piped straight in, never written to disk. Done even if the chroot
# stage failed, so a half-finished system can still be logged into and fixed.
arch-chroot /mnt id "$USERNAME" >/dev/null 2>&1 || arch-chroot /mnt useradd -m -G wheel "$USERNAME"
printf 'root:%s\n%s:%s\n' "$ROOT_PW" "$USERNAME" "$USER_PW" | arch-chroot /mnt chpasswd
unset ROOT_PW USER_PW REPLY_PW

cp "$LOG" /mnt/var/log/edx-install.log 2>/dev/null || true
[[ $CHROOT_OK == 1 ]] && rm -rf /mnt/root/edx

cat <<EOF

${C_ROSE}**************************************************************
**                                                          **
**     Thank you for using E_DX's Arch install script!      **
**     Log:      /var/log/edx-install.log                   **
**     Warnings: /var/log/edx-install-warnings.log          **
**                                                          **
**************************************************************${C_OFF}

EOF
if [[ $CHROOT_OK == 0 ]]; then
  warn "The configuration stage stopped early (see the log above / $LOG)."
  warn "Your passwords are set. To finish by hand:  arch-chroot /mnt  then re-run  bash /root/edx/chroot.sh"
  cp -r /tmp/edx-install.log /mnt/root/ 2>/dev/null || true
  read -rp "Press Enter to drop to the live shell (nothing is unmounted)."
  exit 1
fi
[[ -s /mnt/var/log/edx-install-warnings.log ]] && { warn "Some optional steps failed:"; cat /mnt/var/log/edx-install-warnings.log; }
read -rp "Press Enter to reboot (Ctrl+C to stay in the live ISO)."
umount -R /mnt || umount -lR /mnt || true
reboot
