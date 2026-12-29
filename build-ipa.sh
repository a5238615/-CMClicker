#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

ICON_DIR="TapTipFree/Assets.xcassets/AppIcon.appiconset"
if [ ! -f "$ICON_DIR/AppIcon1024.png" ] && [ -f "$ICON_DIR/AppIcon1024.png.base64.txt" ]; then
  base64 -D -i "$ICON_DIR/AppIcon1024.png.base64.txt" -o "$ICON_DIR/AppIcon1024.png"
fi

xcodebuild \
  -project TapTipFree.xcodeproj \
  -scheme TapTipFree \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  build

APP_PATH="$(find build/Build/Products/Release-iphoneos -maxdepth 1 -name '*.app' -print -quit)"
test -n "$APP_PATH"
rm -rf Payload TapTipFree-unsigned.ipa
mkdir Payload
cp -R "$APP_PATH" Payload/
ditto -c -k --sequesterRsrc --keepParent Payload TapTipFree-unsigned.ipa
ls -lh TapTipFree-unsigned.ipa

# Retry cloud build
# Retry cloud build again
# Retry v1.1 build
# Retry v1.1 build morning
# Retry refresh-all build
