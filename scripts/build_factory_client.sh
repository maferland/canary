#!/bin/bash
set -euo pipefail
helper=${1:?Provide a trusted absolute path to codefactory}
destination=${2:?Provide a new destination ending in .app}
[[ "$helper" = /* && -x "$helper" && "$destination" = /*.app && ! -e "$destination" ]]
cd "$(dirname "$0")/.."
swift build
bin=$(swift build --show-bin-path)
mkdir "$destination"
contents="$destination/Contents"
mkdir -p "$contents"/{MacOS,Helpers,Resources}
cp "$bin/Canary" "$contents/MacOS/"
cp -R "$bin/Canary_Canary.bundle" "$contents/Resources/"
cp "$helper" "$contents/Helpers/codefactory"
cat > "$contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.maferland.canary.factory</string>
<key>CFBundleExecutable</key><string>Canary</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleName</key><string>Canary</string>
<key>LSUIElement</key><true/>
<key>LSMinimumSystemVersion</key><string>14.0</string>
</dict></plist>
PLIST
codesign --force --sign - "$contents/Helpers/codefactory"
codesign --force --sign - "$destination"
codesign --verify --strict --deep "$destination"
