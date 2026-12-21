#!/usr/bin/env bash
# Fetch Godot + CC0 Poly Haven PBR/models + decode sprites & GLB models (base64 in repo).
# No voice, no captions/audio in this public repo; compositing stays local.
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
while read -r url path; do
  [ -s "$path" ] || { echo "MISSING $path"; exit 1; }
done < ci/assets.txt
# Decode drawn character + generated textures (base64 text in repo)
for b64 in sprites/chars/*.png.b64 sprites/gen/*.png.b64 sprites/gen/*.jpg.b64; do
  rel="${b64#sprites/}"
  out="project/assets/${rel%.b64}"
  mkdir -p "$(dirname "$out")"
  base64 -d "$b64" > "$out"
done
# Decode GLB models (gzip+base64 text in repo: Quaternius/Kenney CC0 + lightened Poly Haven hero tree)
for b64 in sprites/models/*/*.glb.gz.b64; do
  [ -e "$b64" ] || continue
  rel="${b64#sprites/models/}"
  out="project/assets/models/${rel%.gz.b64}"
  mkdir -p "$(dirname "$out")"
  base64 -d "$b64" | gunzip -c > "$out"
done
# Force fresh import: cached .godot may belong to the cafe project
rm -rf project/.godot
echo "Fetch OK"
