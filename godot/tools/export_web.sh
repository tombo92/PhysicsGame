#!/usr/bin/env bash
# Export the Web build into ../web/ the way the homeserver serves it.
#
#   godot/tools/export_web.sh [path/to/godot]
#
# The export is deterministic, so CI re-runs this and fails if the
# committed build in web/ is out of date (see .github/workflows/godot.yml).
# That needs every scene to carry a fixed uid and node unique_ids (the
# editor writes them when it saves a scene); without them Godot invents
# random ones on a fresh import and the .pck differs between machines.
# bob.wasm is stored gzipped: it is the engine, ~32 MB raw, ~9.5 MB
# compressed, and only changes when the Godot version does.
set -euo pipefail

GODOT="${1:-${GODOT:-godot}}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$HERE/../web"

mkdir -p "$OUT"
"$GODOT" --headless --path "$HERE" --import >/dev/null 2>&1 || true
"$GODOT" --headless --path "$HERE" --export-release Web "$OUT/bob.html"
gzip -9 -n -f "$OUT/bob.wasm"
# Godot writes these even with the PWA off; the homeserver does not serve them.
rm -f "$OUT"/bob.manifest.json "$OUT"/bob.service.worker.js "$OUT"/bob.offline.html
echo "Web build written to $OUT"
ls -la "$OUT"
