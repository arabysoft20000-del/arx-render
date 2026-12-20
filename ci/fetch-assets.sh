#!/usr/bin/env bash
# Fetch Godot + CC0 Poly Haven assets + decode sprites. Skips files already present (cache).
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .cache-arx/godot
GODOT_BIN=.cache-arx/godot/Godot_v4.5.1-stable_linux.x86_64
if [ ! -x "$GODOT_BIN" ]; then
  echo "Downloading Godot 4.5.1..."
  curl -fsSL --retry 3 -o .cache-arx/godot.zip \
    https://github.com/godotengine/godot/releases/download/4.5.1-stable/Godot_v4.5.1-stable_linux.x86_64.zip
  unzip -o -q .cache-arx/godot.zip -d .cache-arx/godot
  chmod +x "$GODOT_BIN"
fi
# Download missing CC0 assets, 8 in parallel
missing=0
while read -r url path; do
  [ -s "$path" ] && continue
  missing=$((missing+1))
  mkdir -p "$(dirname "$path")"
  ( curl -fsSL --retry 3 -o "$path.tmp" "$url" && mv "$path.tmp" "$path" ) &
  while [ "$(jobs -r | wc -l)" -ge 8 ]; do wait -n; done
done < ci/assets.txt
wait
echo "Assets downloaded this run: $missing"
# Verify all present
while read -r url path; do
  [ -s "$path" ] || { echo "MISSING $path"; exit 1; }
done < ci/assets.txt
# Decode drawn character sprites (base64 text in repo)
for b64 in sprites/*.png.b64; do
  out="project/assets/$(basename "$b64" .b64)"
  [ -s "$out" ] || base64 -d "$b64" > "$out"
done
echo "Fetch OK"
