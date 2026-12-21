#!/usr/bin/env bash
# Fetch Godot + CC0 Poly Haven/ambientCG + Megascans (ephemeral) + decode sprites & GLB models.
# Megascans: Fab Standard License, manifest-only in repo, fetched fresh per run,
# deleted by workflow cleanup before cache save. No asset files committed.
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
  ( curl -fsSL --connect-timeout 10 --max-time 120 --retry 3 --retry-delay 5 -o "$path.tmp" "$url" && mv "$path.tmp" "$path" ) &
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
# Verify soldier sprites decoded (CI plates lost all characters rounds 3-5; fail loud)
for s in soldier_stand soldier_shocked soldier_point_up soldier_kneel_inspect soldier_walk1 soldier_walk2 soldier_back; do
  sz=$(stat -c%s "project/assets/chars/$s.png" 2>/dev/null || echo 0)
  echo "CHAR_SPRITE $s.png bytes=$sz"
  [ "$sz" -gt 100000 ] || { echo "MISSING/SMALL soldier sprite $s"; exit 1; }
done
# Decode GLB models (gzip+base64 text in repo: Quaternius/Kenney CC0 + lightened Poly Haven hero tree)
for b64 in sprites/models/*/*.glb.gz.b64; do
  [ -e "$b64" ] || continue
  rel="${b64#sprites/models/}"
  out="project/assets/models/${rel%.gz.b64}"
  mkdir -p "$(dirname "$out")"
  base64 -d "$b64" | gunzip -c > "$out"
done
# ambientCG CC0 PavingStones036 (Hiroshima street): zip fetch, maps only.
# Cache hit (project/assets cached by workflow) skips download entirely.
# Bounded timeouts + fallback: ambientCG unreachable must NOT fail the chunk —
# main.gd guards with ResourceLoader.exists and falls back to flat street color.
if [ ! -s project/assets/pbr_ambient/PavingStones036_1K-JPG_Color.jpg ]; then
  mkdir -p project/assets/pbr_ambient
  if curl -fsSL --connect-timeout 10 --max-time 60 \
       --retry 3 --retry-delay 5 --retry-connrefused \
       -o /tmp/PavingStones036.zip \
       "https://ambientcg.com/get?file=PavingStones036_1K-JPG.zip" \
     && unzip -o -q -j /tmp/PavingStones036.zip \
       "PavingStones036_1K-JPG_Color.jpg" "PavingStones036_1K-JPG_NormalGL.jpg" \
       "PavingStones036_1K-JPG_Roughness.jpg" "PavingStones036_1K-JPG_AmbientOcclusion.jpg" \
       -d project/assets/pbr_ambient \
     && [ -s project/assets/pbr_ambient/PavingStones036_1K-JPG_Color.jpg ]; then
    echo "ambientCG PavingStones036 fetched"
  else
    echo "WARN ambientCG unreachable; continuing without street maps (scene fallback)"
    rm -f project/assets/pbr_ambient/PavingStones036_1K-JPG_*.jpg
  fi
fi
# Megascans photogrammetry (ephemeral, manifest-only; fallback-safe)
python3 ci/fetch-megascans.py
# Force fresh import: cached .godot may belong to the cafe project
rm -rf project/.godot
echo "Fetch OK"
