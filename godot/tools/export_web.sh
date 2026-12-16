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
#
# The engine is Bob's own slim build of Godot's web template
# (engine/, see godot/tools/build_engine.sh), not the stock one.
# bob.wasm is stored only compressed (.br and .gz, the homeserver picks
# what the browser accepts); bob.js and bob.pck also get a .br copy.
# Needs the brotli CLI (apt install brotli).
set -euo pipefail

GODOT="${1:-${GODOT:-godot}}"
command -v brotli >/dev/null || { echo "brotli not found (apt install brotli)" >&2; exit 1; }
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$HERE/../web"

# Godot looks the web template up by name in its template directory:
# put Bob's slim engine there (engine/web_nothreads_release.zip).
TPL="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/4.8.stable"
mkdir -p "$TPL" "$OUT"
cp "$HERE/../engine/web_nothreads_release.zip" "$TPL/web_nothreads_release.zip"
echo 4.8.stable > "$TPL/version.txt"
"$GODOT" --headless --path "$HERE" --import >/dev/null 2>&1 || true
"$GODOT" --headless --path "$HERE" --export-release Web "$OUT/bob.html"
for f in bob.wasm bob.js bob.pck; do
	brotli -q 11 -n -f -o "$OUT/$f.br" "$OUT/$f"
	chmod 644 "$OUT/$f.br"
done
gzip -9 -n -f "$OUT/bob.wasm"
# Chapter music stays out of the .pck (first load stays small); the game
# fetches music_<chapter>.ogg from next to the page once the player taps.
for f in "$HERE"/assets/music/*.ogg; do
	cp "$f" "$OUT/music_$(basename "$f")"
done
# Godot writes these even with the PWA off; the homeserver does not serve them.
rm -f "$OUT"/bob.manifest.json "$OUT"/bob.service.worker.js "$OUT"/bob.offline.html
echo "Web build written to $OUT"
ls -la "$OUT"
