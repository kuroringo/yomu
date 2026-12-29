#!/bin/bash
# Test, build and sign build/Yomu.app. With --install, also put it in /Applications.
set -euo pipefail
cd "$(dirname "$0")/.."

[ -d web/node_modules ] || (cd web && npm ci --ignore-scripts)
(cd web && npm run --silent build && node --test --test-reporter=dot)
swift test --quiet
swift build -c release --quiet

app=build/Yomu.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$(swift build -c release --show-bin-path)/Yomu" "$app/Contents/MacOS/"
cp Resources/Info.plist "$app/Contents/"
cp -R Resources/AppIcon.icns Resources/config Resources/web Resources/themes "$app/Contents/Resources/"
xattr -cr "$app"
codesign --force --options runtime --timestamp=none --sign "Developer ID Application: Makoto Takekawa (MJQ6G6J9XF)" "$app"
codesign --verify --strict "$app"

if [ "${1:-}" = --install ]; then
  if pgrep -qx Yomu; then echo "Yomu is running; quit it first" >&2; exit 1; fi
  rm -rf /Applications/Yomu.app
  ditto "$app" /Applications/Yomu.app
  echo /Applications/Yomu.app
else
  echo "$app"
fi
