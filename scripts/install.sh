#!/bin/bash
# Builds Prompt Enhancer and copies it to the Applications folder.
#   scripts/install.sh                build and install
#   scripts/install.sh --build-only   leave the app in ./build
#   TEAM_ID=XXXXXXXXXX scripts/install.sh   sign with your Apple ID team, so macOS remembers permissions between builds
set -euo pipefail
cd "$(dirname "$0")/.."

name="Prompt Enhancer"
signing=(CODE_SIGN_IDENTITY=-)
if [[ -n "${TEAM_ID:-}" ]]; then
  signing=(DEVELOPMENT_TEAM="$TEAM_ID" CODE_SIGN_IDENTITY="Apple Development" -allowProvisioningUpdates)
fi

xcodebuild -project PromptEnhancer.xcodeproj -scheme PromptEnhancer -configuration Release \
  -destination 'generic/platform=macOS' -derivedDataPath build/DerivedData "${signing[@]}" -quiet build

rm -rf "build/$name.app"
ditto "build/DerivedData/Build/Products/Release/$name.app" "build/$name.app"
[[ "${1:-}" == "--build-only" ]] && { echo "Built build/$name.app"; exit 0; }

osascript -e "quit app \"$name\"" >/dev/null 2>&1 || true
rm -rf "/Applications/$name.app"
ditto "build/$name.app" "/Applications/$name.app"
open "/Applications/$name.app"
echo "Installed /Applications/$name.app"
