#!/bin/zsh
# Builds MD Reader and installs it into /Applications.
#
# The app is signed without a developer certificate. Signed that way, macOS
# identifies it by the exact bytes of the build, so after every rebuild it
# would ask again for access to Documents, Desktop and Downloads. Signing
# it here with a requirement on the bundle identifier makes every build
# count as the same app, and the answers given once are kept.
set -euo pipefail

cd "${0:A:h}/.."
identifier="com.ilyavoitenko.MDReader"
built="build/Build/Products/Release/MDReader.app"
installed="/Applications/MDReader.app"

xcodebuild -project MDReader.xcodeproj -scheme MDReader -configuration Release \
    -derivedDataPath build build 2>/dev/null | grep -E " error: |\*\* BUILD" || true
[[ -d "$built" ]] || { echo "Build failed." >&2; exit 1; }

codesign --force --sign - --identifier "$identifier" \
    -r="designated => identifier \"$identifier\"" "$built"

osascript -e "tell application id \"$identifier\" to quit" 2>/dev/null || true
sleep 1
rm -rf "$installed"
ditto "$built" "$installed"
echo "Installed $installed"
