#!/bin/bash
# Test, build and sign build/Yomu.app. With --install, also put it in /Applications.
#
# Signs with the Developer ID certificate in the keychain when there is one,
# otherwise ad hoc. Set YOMU_SIGN_IDENTITY to choose ("-" for ad hoc).
set -euo pipefail
cd "$(dirname "$0")/.."

# Node is needed only to change web/; its output is in the repository.
if command -v npm >/dev/null; then
  [ -d web/node_modules ] || (cd web && npm ci --ignore-scripts --no-fund --no-audit)
  (cd web && npm run --silent build && node --test --test-reporter=dot)
else
  echo "npm not found: using the bundled Resources/web/yomu.js"
fi
swift test --quiet
swift build -c release --quiet

app=build/Yomu.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$(swift build -c release --show-bin-path)/Yomu" "$app/Contents/MacOS/"
cp Resources/Info.plist "$app/Contents/"
cp -R Resources/AppIcon.icns Resources/config Resources/web Resources/themes Resources/THIRD-PARTY-NOTICES.txt LICENSE "$app/Contents/Resources/"
xattr -cr "$app"

identity=${YOMU_SIGN_IDENTITY:-$(security find-identity -v -p codesigning | awk '/Developer ID Application/ { print $2; exit }')}
codesign --force --options runtime --timestamp=none --sign "${identity:--}" "$app"
codesign --verify --strict "$app"

if [ "${1:-}" = --install ]; then
  if pgrep -qx Yomu; then echo "Yomu is running; quit it first" >&2; exit 1; fi
  rm -rf /Applications/Yomu.app
  ditto "$app" /Applications/Yomu.app
  echo /Applications/Yomu.app
else
  echo "$app"
fi
