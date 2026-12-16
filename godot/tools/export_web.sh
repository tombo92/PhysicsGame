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
# Optional 3D engine for 3D chapters (engine/web_nothreads_3d_release.zip,
# see build_engine.sh 3d): same export with the 3D template, only bob.js and
# bob.wasm are kept, in web/3d/. The pack and worklets are shared.
rm -rf "$OUT/3d"
if [ -f "$HERE/../engine/web_nothreads_3d_release.zip" ]; then
	TMP="$(mktemp -d)"
	cp "$HERE/../engine/web_nothreads_3d_release.zip" "$TPL/web_nothreads_release.zip"
	"$GODOT" --headless --path "$HERE" --export-release Web "$TMP/bob.html"
	cmp -s "$TMP/bob.pck" "$OUT/bob.pck" || { echo "3D export produced a different pack" >&2; exit 1; }
	mkdir -p "$OUT/3d"
	cp "$TMP/bob.js" "$TMP/bob.wasm" "$OUT/3d/"
	rm -rf "$TMP"
	cp "$HERE/../engine/web_nothreads_release.zip" "$TPL/web_nothreads_release.zip"
fi
for f in bob.wasm bob.js bob.pck 3d/bob.wasm 3d/bob.js; do
	[ -f "$OUT/$f" ] || continue
	brotli -q 11 -n -f -o "$OUT/$f.br" "$OUT/$f"
	chmod 644 "$OUT/$f.br"
done
gzip -9 -n -f "$OUT/bob.wasm"
[ -f "$OUT/3d/bob.wasm" ] && gzip -9 -n -f "$OUT/3d/bob.wasm"
# Chapter music is not part of the Godot project (godot/music/ has a
# .gdignore), so it never lands in the .pck: the first load stays small,
# and the export does not depend on how the file system orders the
# imported tracks. The game fetches music_<chapter>.ogg from next to the
# page once the player taps.
for f in "$HERE"/music/*.ogg; do
	cp "$f" "$OUT/music_$(basename "$f")"
done
# Godot writes these even with the PWA off; the homeserver does not serve them.
rm -f "$OUT"/bob.manifest.json "$OUT"/bob.service.worker.js "$OUT"/bob.offline.html
echo "Web build written to $OUT"
ls -la "$OUT" "$OUT/3d" 2>/dev/null
