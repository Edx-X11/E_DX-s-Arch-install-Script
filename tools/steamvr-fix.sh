#!/usr/bin/env bash
# edx-steamvr-fix — run once AFTER installing SteamVR from Steam.
# Gives the SteamVR compositor permission to raise its own priority, which
# fixes the "SteamVR requires superuser access" prompt and reprojection stutter.
set -euo pipefail

STEAM="${STEAM_DIR:-$HOME/.local/share/Steam}"
LAUNCHER="$STEAM/steamapps/common/SteamVR/bin/linux64/vrcompositor-launcher"

if [[ ! -f "$LAUNCHER" ]]; then
  echo "SteamVR isn't installed yet."
  echo "Install it in Steam (Library > search 'SteamVR'), or run:  steam steam://install/250820"
  exit 1
fi

sudo setcap CAP_SYS_NICE=eip "$LAUNCHER"
echo "Done. Re-run this after every SteamVR update (updates reset the permission)."
cat <<'EOF'

Which runtime to use with your HTC VIVE:
  * Vive / Vive Pro / Pro 2 (base stations) -> SteamVR, or Monado via Envision
  * Vive Focus 3 / XR Elite / Focus Vision (standalone, wireless) -> WiVRn
    (start 'wivrn-server', install the WiVRn app on the headset)
  * Envision (Applications menu) builds and runs Monado + xrizer for you,
    often smoother than SteamVR on Linux.

VRChat through Proton: in Steam, VRChat > Properties > Compatibility,
pick a recent Proton or GE-Proton (install GE-Proton with ProtonUp-Qt).
EOF
