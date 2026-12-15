#!/bin/sh
# Uploads dist/ZugAlert-<version>.zip to CurseForge as a release for WoW: Forever.
# The API token is read from ~/.curseforge-token (never stored in this repository).
# The changelog sent is the top section of CHANGELOG.md.
# Release type: RELEASE_TYPE=alpha|beta|release (default release).
set -e
cd "$(dirname "$0")/.."
PROJECT_ID=1872882
GAME_VERSION_ID=17053   # WoW Forever 1.60.1; list: GET https://wow.curseforge.com/api/game/versions
TOKEN_FILE="$HOME/.curseforge-token"
RELEASE_TYPE="${RELEASE_TYPE:-release}"
[ -f "$TOKEN_FILE" ] || { echo "missing $TOKEN_FILE"; exit 1; }
ZIP=$(./scripts/package.sh | tail -1)
VERSION=$(sed -n 's/^## Version: //p' ZugAlert/ZugAlert.toc | tr -d '\r')
META=$(python3 -c "
import json, re, sys
log = open('CHANGELOG.md').read()
parts = re.split(r'(?m)^## ', log)
top = '## ' + parts[1] if len(parts) > 1 else log
print(json.dumps({'changelog': top, 'changelogType': 'markdown', 'displayName': 'Zug Alert $VERSION',
                  'gameVersions': [$GAME_VERSION_ID], 'releaseType': '$RELEASE_TYPE'}))")
curl -sS -f -H "X-Api-Token: $(cat "$TOKEN_FILE")" --form-string "metadata=$META" -F "file=@$ZIP" \
    "https://wow.curseforge.com/api/projects/$PROJECT_ID/upload-file"
echo
echo "uploaded $ZIP"
