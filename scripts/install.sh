#!/bin/sh
# Checks syntax, runs the tests, then copies the addon into the game folder.
set -e
cd "$(dirname "$0")/.."
DEST="/Applications/World of Warcraft/_forever_/Interface/AddOns/ZugAlert"
find ZugAlert -name '*.lua' -print0 | xargs -0 -n1 luac -p
luajit tests/run.lua
mkdir -p "$DEST"
rsync -a --delete ZugAlert/ "$DEST/"
echo "installed to $DEST"
