#!/usr/bin/env bash
# Build Bob's slim Godot web export template into engine/.
#
#   godot/tools/build_engine.sh            (needs git, python3, ~3 GB disk)
#
# The stock web template carries 3D, physics servers, navigation, XR, the
# advanced GUI controls and ~40 modules Bob never uses: 32 MB of wasm,
# 9.5 MB gzipped. engine/bob_engine.py switches all of that off. Run this
# only when the Godot version or engine/bob_engine.py changes, then
# godot/tools/export_web.sh, and commit engine/ and web/ together.
# A feature the game starts to use (a 3D node, a physics body, an image
# format, RichTextLabel...) must be switched back on here first, or the
# web build fails where the desktop editor works.
#
# Takes ~40 min on 4 cores. Godot's own sources and emsdk are fetched
# into $WORK (default /tmp/bob-engine).
set -euo pipefail

GODOT_VERSION="${GODOT_VERSION:-4.8}"
# Emscripten version Godot's own web CI uses for this release
# (.github/workflows/web_builds.yml, EM_VERSION).
EM_VERSION="${EM_VERSION:-6.0.12}"
WORK="${WORK:-/tmp/bob-engine}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

mkdir -p "$WORK"
cd "$WORK"
if [ ! -d "godot-$GODOT_VERSION-stable" ]; then
	curl -sSfL -o godot.tar.xz \
		"https://github.com/godotengine/godot/releases/download/$GODOT_VERSION-stable/godot-$GODOT_VERSION-stable.tar.xz"
	tar xf godot.tar.xz
fi
if [ ! -d emsdk ]; then
	git clone -q --depth 1 https://github.com/emscripten-core/emsdk.git
fi
emsdk/emsdk install "$EM_VERSION" >/dev/null
emsdk/emsdk activate "$EM_VERSION" >/dev/null
# shellcheck disable=SC1091
source emsdk/emsdk_env.sh >/dev/null 2>&1
python3 -m pip install -q scons zstandard

cd "godot-$GODOT_VERSION-stable"
# target, optimize and lto must be on the command line: the web platform
# sets its own defaults for them, which win over a profile file.
scons platform=web target=template_release optimize=size lto=full \
	profile="$HERE/engine/bob_engine.py" -j"$(nproc)"

cp bin/godot.web.template_release.wasm32.nothreads.zip \
	"$HERE/engine/web_nothreads_release.zip"
echo "Engine written to $HERE/engine/web_nothreads_release.zip"
ls -la "$HERE/engine"
