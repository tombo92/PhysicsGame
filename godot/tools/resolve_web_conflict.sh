#!/usr/bin/env bash
# Resolve a merge conflict in the generated web/ build: take main's.
#
#   git merge origin/main
#   godot/tools/resolve_web_conflict.sh
#   git commit
#
# web/ is generated. Pull requests must not change it (CI refuses them): after
# a merge, CI exports the game and commits web/ to main. So in a conflict only
# main's web/ is right, and the branch gets it back unchanged.
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"
ref="${1:-origin/main}"
git checkout "$ref" -- web
git add -A web
echo "web/ now matches $ref. Resolve any other conflicts, then commit."
