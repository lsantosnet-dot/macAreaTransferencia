#!/bin/bash
# Compila em Release, instala em /Applications, ativa a extensão do Finder e abre o app.
# Uso: scripts/install.sh            (assinatura local)
#      TEAM_ID=XXXXXXXXXX scripts/install.sh   (assinatura estável, recomendada)
set -euo pipefail
cd "$(dirname "$0")/.."

signing=()
if [[ -n "${TEAM_ID:-}" ]]; then
    signing=(DEVELOPMENT_TEAM="$TEAM_ID" CODE_SIGN_IDENTITY="Apple Development")
fi

xcodebuild -project QuickClip.xcodeproj -scheme QuickClip -configuration Release \
    -derivedDataPath build ${signing[@]+"${signing[@]}"} build

osascript -e 'quit app id "com.lsantosnet.QuickClip"' 2>/dev/null || true
rm -rf /Applications/QuickClip.app
cp -R build/Build/Products/Release/QuickClip.app /Applications/

# Remove o registro da cópia em build/, para o sistema usar só a de /Applications.
pluginkit -r build/Build/Products/Release/QuickClip.app/Contents/PlugIns/FinderSyncExtension.appex 2>/dev/null || true
pluginkit -a /Applications/QuickClip.app/Contents/PlugIns/FinderSyncExtension.appex
pluginkit -e use -i com.lsantosnet.QuickClip.FinderSync
open /Applications/QuickClip.app
killall Finder
