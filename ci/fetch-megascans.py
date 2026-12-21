#!/usr/bin/env python3
"""Ephemeral Megascans fetch via Fab Agent API (round 3, 2026-12-21).

License basis: Fab Standard License, Personal+Professional free listings,
EULA accepted by indal 2026-12-21. Assets are downloaded into the runner
workspace ONLY, rendered to pixels, and deleted by the workflow cleanup step
before actions/cache saves. Never commit asset files or signed URLs.
Manifest (ci/megascans-manifest.json) holds listing uid/format/tier only.

20 render chunks fetch in parallel; download-info rate limit is 30/min, so
retry with jittered exponential backoff. On persistent failure, log and
continue: scene load_mega() falls back to an empty node (Poly Haven /
procedural dressing still renders).
"""
import io
import json
import os
import random
import shutil
import sys
import time
import urllib.error
import urllib.request
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MANIFEST = os.path.join(ROOT, "ci", "megascans-manifest.json")


def get_json(url):
    req = urllib.request.Request(
        url, headers={"Accept": "application/json", "User-Agent": "ARX-render/1.0"}
    )
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.load(r)


def fetch_one(entry):
    uid = entry["uid"]
    tier = entry.get("tier", "low")
    dest = os.path.join(ROOT, entry["dest"])
    last_err = None
    for attempt in range(10):
        try:
            di = get_json(
                f"https://www.fab.com/p/agents/listings/{uid}/download-info"
                f"?asset_format=gltf&user_accepted_eula=true"
            )
            files = di.get("downloadInfo") or []
            pick = None
            for f in files:
                if f"_{tier}" in (f.get("name") or ""):
                    pick = f
                    break
            if pick is None:
                pick = min(files, key=lambda f: f.get("fileSize") or 1 << 62)
            req = urllib.request.Request(
                pick["downloadUrl"], headers={"User-Agent": "ARX-render/1.0"}
            )
            with urllib.request.urlopen(req, timeout=300) as r:
                data = r.read()
            os.makedirs(dest, exist_ok=True)
            with zipfile.ZipFile(io.BytesIO(data)) as z:
                names = z.namelist()
                if not any(n.endswith(".gltf") for n in names):
                    raise RuntimeError(f"no gltf in {pick['name']}: {names}")
                z.extractall(dest)
            print(f"megascans OK {entry['slug']} {pick['name']} {len(data)} bytes")
            return True
        except Exception as e:  # 403/429/404/network: back off, then fallback
            last_err = e
            wait = min(90, (2 ** attempt) * 3) + random.uniform(0, 8)
            print(f"megascans retry {entry['slug']} attempt {attempt}: {e}; sleep {wait:.0f}s")
            time.sleep(wait)
    print(f"megascans FALLBACK (skipped) {entry['slug']} uid={uid}: {last_err}")
    return False


def main():
    entries = json.load(open(MANIFEST))
    # Never reuse a restored copy: fresh ephemeral fetch every run.
    shutil.rmtree(os.path.join(ROOT, "project", "assets", "megascans"), ignore_errors=True)
    ok = 0
    for entry in entries:
        if fetch_one(entry):
            ok += 1
        time.sleep(random.uniform(0.5, 2.0))
    print(f"megascans fetched {ok}/{len(entries)}")
    return 0  # fallback dressing keeps render alive even if Fab is down


if __name__ == "__main__":
    sys.exit(main())
