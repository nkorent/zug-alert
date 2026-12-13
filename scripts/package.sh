#!/bin/sh
# Builds dist/ZugAlert-<version>.zip, ready to upload to CurseForge or a GitHub release.
set -e
cd "$(dirname "$0")/.."
find ZugAlert -name '*.lua' -print0 | xargs -0 -n1 luac -p
luajit tests/run.lua
VERSION=$(sed -n 's/^## Version: //p' ZugAlert/ZugAlert.toc | tr -d '\r')
mkdir -p dist
rm -f "dist/ZugAlert-$VERSION.zip"
zip -q -r "dist/ZugAlert-$VERSION.zip" ZugAlert -x '*.DS_Store'
echo "dist/ZugAlert-$VERSION.zip"
