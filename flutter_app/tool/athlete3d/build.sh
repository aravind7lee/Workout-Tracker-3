#!/usr/bin/env bash
# Bundles the viewer with three.js 0.170.0. Needs node and, in $TOOLS, an npm
# folder with three@0.170.0 rollup@3 @rollup/plugin-node-resolve@15 @rollup/plugin-terser@0.4.
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
OUT="$HERE/../../assets/athlete3d"
mkdir -p "$OUT"
cp "$HERE/viewer.js" "$HERE/rollup.config.mjs" "$TOOLS/"
(cd "$TOOLS" && OUT="$OUT/athlete3d.js" npx rollup -c rollup.config.mjs)
cp "$HERE/index.html" "$OUT/index.html"
