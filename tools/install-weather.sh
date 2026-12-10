#!/usr/bin/env bash
# Installs E_DX's weather checker (PyQt5) to /opt/edx-weather.
# The code comes from the repo's main branch; if that has no weather code yet,
# it falls back to the assets on the repo's "python" release.
# Dependencies (python-pyqt5, python-requests) come from pacman, not pip,
# because Arch blocks system-wide pip installs (PEP 668).
set -euo pipefail

REPO="${WEATHER_REPO:-Edx-X11/E_DX-s-weather-script}"
BRANCH="${WEATHER_BRANCH:-main}"
TAG="${WEATHER_TAG:-python}"
DEST="${WEATHER_DEST:-/opt/edx-weather}"

mkdir -p "$DEST"

from_repo() {
  echo "Fetching $REPO ($BRANCH branch)"
  curl -fsSL "https://api.github.com/repos/$REPO/tarball/$BRANCH" \
    | tar -xz -C "$DEST" --strip-components=1 || return 1
  [[ -n "$(find "$DEST" -maxdepth 1 -name 'weather_checker*.py' -print -quit)" ]]
}

from_release() {
  echo "Fetching release '$TAG' from $REPO"
  local json
  json="$(curl -fsSL "https://api.github.com/repos/$REPO/releases/tags/$TAG")" || return 1
  while IFS=$'\t' read -r name url; do
    [[ -n "$name" ]] || continue
    echo "  - $name"
    curl -fsSL "$url" -o "$DEST/$name"
  done < <(jq -r '.assets[] | [.name, .browser_download_url] | @tsv' <<<"$json")
}

from_repo || from_release || { echo "GitHub unreachable: couldn't download the weather checker"; exit 1; }

# Unpack any archives that came with the release
for a in "$DEST"/*.zip;    do [[ -e "$a" ]] && unzip -oq "$a" -d "$DEST"; done
for a in "$DEST"/*.tar.gz; do [[ -e "$a" ]] && tar -xzf "$a" -C "$DEST"; done

# Find the entry point: GUI first, then the plain checker
entry=""
for c in weather_checker_gui.py weather_checker.py; do
  entry="$(find "$DEST" -name "$c" -print -quit)"; [[ -n "$entry" ]] && break
done
[[ -n "$entry" ]] || entry="$(find "$DEST" -iname '*gui*.py' -print -quit)"
[[ -n "$entry" ]] || entry="$(find "$DEST" -iname '*weather*.py' ! -iname 'install*' -print -quit)"
[[ -n "$entry" ]] || { echo "No weather .py file found in the release"; exit 1; }

chmod -R a+rX "$DEST"
rel="${entry#"$DEST"/}"
cat > /usr/local/bin/edx-weather <<EOF
#!/bin/sh
# Each user runs their own copy in ~/.local/share/edx-weather (writable, API key goes there)
D="\$HOME/.local/share/edx-weather"
if [ ! -d "\$D" ]; then
  mkdir -p "\$(dirname "\$D")" && cp -r "$DEST" "\$D" && chmod -R u+w "\$D"
fi
cd "\$(dirname "\$D/$rel")" && exec python3 "\$D/$rel" "\$@"
EOF
chmod 755 /usr/local/bin/edx-weather

cat > /usr/share/applications/edx-weather.desktop <<'EOF'
[Desktop Entry]
Name=E_DX Weather
Comment=E_DX's weather checker
Exec=/usr/local/bin/edx-weather
Icon=weather-few-clouds
Terminal=false
Type=Application
Categories=Utility;
EOF
echo "Weather checker installed: run 'edx-weather' (entry: $entry)"
echo "Put your OpenWeatherMap API key in ~/.local/share/edx-weather/api_key.txt (the folder is created on first run),"
echo "or set OPENWEATHERMAP_API_KEY."
