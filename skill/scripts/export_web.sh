#!/bin/sh
# Headless Godot 4.x web export. Requires Godot editor binary + matching
# export templates installed (~/.local/share/godot/export_templates/<ver>/).
set -e
PROJECT="${1:?usage: export_web.sh <project-dir> [out-dir]}"
OUT="${2:-$(dirname "$PROJECT")/web-export}"
GODOT="${GODOT:-godot}"
mkdir -p "$OUT"
"$GODOT" --headless --path "$PROJECT" --export-release Web "$OUT/index.html"
SLUG="${PARCEL_SLUG:-$(basename "$(dirname "$PROJECT")")}"
python3 "$(dirname "$0")/make_pwa.py" "$OUT" --slug "$SLUG"
echo "PWA: manifest + service worker injected (installable, offline after first load)"
echo "serve: (cd $OUT && python3 -m http.server 8000)  # file:// will not work"
