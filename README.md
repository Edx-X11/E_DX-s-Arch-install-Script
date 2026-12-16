<img src="assets/banner.png" alt="E_DX banner" width="100%">

# E_DX's Arch Install Script — v3 "Blood Moon"

A one-shot Arch Linux installer that leaves you with a riced **KDE Plasma** desktop ready for
**gaming, VR and VRChat creation**. It checks your hardware first and picks drivers and audio tweaks to match.
Share it, fork it, and if you have ideas to make it better let me know :}

**Website:** [repo.etworks.xyz](https://repo.etworks.xyz/)

## What you get

| Area | Details |
|---|---|
| Base | Btrfs (`@`, `@home`, `@log`, `@pkg`, `@snapshots`) + Snapper snapshots in the GRUB menu, zram swap, `linux` + `linux-lts`, UK mirrors via reflector |
| Desktop | KDE Plasma 6 (Wayland), Plasma Login Manager, Dolphin, kitty, Brave, Spotify (Flatpak) |
| Rice | **Blood Moon**: rose/plum colour scheme, floating top bar (launcher, clock, desktops I–IV, now playing, tray), side dock, big desktop clock, CPU/RAM rings, blur, Papirus-Dark icons, kitty + starship themed to match |
| GPU | Auto-detected. RTX 20-series and newer (e.g. **RTX 4060**) → `nvidia-open-dkms` with early KMS and suspend fixes. GTX 10/9-series → `nvidia-580xx-dkms`. AMD / Intel → Mesa + Vulkan. Hybrid laptops → `prime-run` + switcheroo (desktops with CPU graphics are left alone) |
| Audio | PipeWire. Auto-tweaks: SOF firmware for Intel Smart Sound laptops, codec power-save off on desktops (no popping), audio never suspends with a VR headset plugged in, realtime + low-latency profile for USB interfaces (Focusrite, Rode, Shure, Elgato…), `goxlr-utility` for a GoXLR |
| Gaming | Steam, Gamemode, MangoHud, Gamescope, ProtonUp-Qt (for GE-Proton) |
| VRChat | [ALCOM](https://vrc-get.anatawa12.com/en/alcom/) (AUR, falls back to the official AppImage), Unity Hub, VRCX |
| VR / HTC VIVE | SteamVR helper (`edx-steamvr-fix`), Envision (one-click Monado + xrizer), WiVRn (wireless Vive Focus / XR Elite), xr-hardware udev rules |
| Mine | [gromfetch](https://github.com/Edx-X11/Gromfetch) runs when you open a terminal; [weather checker](https://github.com/Edx-X11/E_DX-s-weather-script) in the app menu as **E_DX Weather** |
| RBI | The [RBI package repo](https://packages.etworks.xyz/) is added to pacman, with [RBiPlaneDE](https://github.com/Edx-X11/RBiPlaneDE) (switch to it with `rbiplane apply auto`), [RB-Term](https://github.com/Edx-X11/-RB-Term), [RB-Files](https://github.com/Edx-X11/RB-Files), RBIScript, the RBI Archive, EDX Quill, RBI Crate, E_DX Rose and the RBI Kernel; `pacman -Syu` keeps them updated |

## Install

Boot the [official Arch ISO](https://archlinux.org/download/) in **UEFI** mode, connect to the internet (`iwctl` for Wi-Fi), then:

```bash
pacman -Sy git
git clone https://github.com/Edx-X11/E_DX-s-Arch-install-Script
cd E_DX-s-Arch-install-Script
./archv3.sh
```

It shows what hardware it found, asks for the disk, username, hostname and passwords, confirms before wiping, and does the rest.
The rice applies itself the first time you log in.

### Options

Set any of these before the command, e.g. `INSTALL_VR=0 DISK=/dev/nvme0n1 ./archv3.sh`

| Variable | Default | |
|---|---|---|
| `DISK` | ask | target disk (**wiped**) |
| `USERNAME` / `HOSTNAME_OVERRIDE` | `edx` / `gr0m` | |
| `TIMEZONE`, `LOCALE`, `KEYMAP`, `XKB_LAYOUT` | London, en_GB, uk, gb | |
| `BOOT_NAME` | `Redacted Linux` | name in the GRUB menu |
| `GPU_DRIVER` | `auto` | `nvidia`, `nvidia-legacy`, `amd`, `intel`, `nouveau`, `none` |
| `INSTALL_GAMING` / `INSTALL_VRC` / `INSTALL_VR` / `INSTALL_RICE` | `1` | set `0` to skip |
| `INSTALL_GROMFETCH` / `INSTALL_WEATHER` | `1` | |
| `INSTALL_RBI` | `1` | `0` leaves out the RBI package repo and E_DX's apps from it |

Optional pieces (AUR packages, the weather script) never stop the install; anything that fails is listed at the end and in `/var/log/edx-install-warnings.log`.
What the hardware check found is saved in `/etc/edx/hardware.txt`.

## After the first boot

* **VR:** install SteamVR in Steam, then run `edx-steamvr-fix` (re-run after SteamVR updates). For Monado open **Envision**; for a wireless Vive Focus / XR Elite run `wivrn-server`.
* **VRChat:** Steam → VRChat → Properties → Compatibility → a recent Proton / GE-Proton.
* **Weather:** run **E_DX Weather** once, then add your OpenWeatherMap API key to the script in `~/.local/share/edx-weather/`.
* **Your own wallpaper:** `edx-apply-rice --wallpaper ~/Pictures/your-wallpaper.png`
* **Re-apply the rice** any time: `edx-apply-rice`

## Custom ISO (optional)

`sudo ./iso/build-iso.sh` (on an Arch machine) builds `out/edx-arch-*.iso`: the current official Arch live system with this installer baked in.
Boot it and type `edx-install`. Rebuild it whenever you want a newer base.

## Layout

```
archv3.sh                 the installer
tools/install-weather.sh  weather checker installer
tools/steamvr-fix.sh      -> /usr/local/bin/edx-steamvr-fix
rice/                     Blood Moon look-and-feel, colours, wallpaper, kitty, starship, apply script
iso/build-iso.sh          custom ISO builder
legacy/                   the old arch.sh and bash.bash, kept for reference only
```

`.gitattributes` keeps Linux line endings: scripts saved with Windows (CRLF) endings won't run in bash.

## Licence
GPL-3.0
