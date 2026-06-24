#!/bin/bash
# Construit AppMixer puis l'installe dans /Applications (remplace la version existante).
set -euo pipefail
cd "$(dirname "$0")"

./build.sh release

APP="/Applications/AppMixer.app"
echo "▸ Installation dans /Applications…"
osascript -e 'tell application "AppMixer" to quit' 2>/dev/null || pkill -x AppMixer 2>/dev/null || true
sleep 1
rm -rf "$APP"
cp -R ".build/release/AppMixer.app" "$APP"
xattr -cr "$APP"                       # supprime les attributs étendus (sinon codesign refuse)
codesign --force --deep --sign - \
    --entitlements ".build/release/AppMixer.entitlements" "$APP"

echo "✓ Installé : $APP"
open "$APP"
