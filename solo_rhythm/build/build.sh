#!/bin/bash
# Build SoloRhythm.dylib (arm64 + arm64e, iOS 15+) on a macOS runner.
set -euo pipefail
cd "$(dirname "$0")/.."

SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
echo "SDK: $SDK"
xcodebuild -version

clang -arch arm64 -arch arm64e \
  -isysroot "$SDK" \
  -miphoneos-version-min=15.0 \
  -dynamiclib \
  -install_name @rpath/SoloRhythm.dylib \
  -fobjc-arc \
  -O2 -Wall \
  -framework UIKit -framework Foundation -framework QuartzCore -framework CoreGraphics \
  SoloRhythm/SoloRhythm.m \
  -o SoloRhythm.dylib

# ldid for the ad-hoc signature jailbreak loaders expect.
if ! command -v ldid >/dev/null 2>&1; then
  brew install ldid
fi
ldid -S SoloRhythm.dylib

file SoloRhythm.dylib
lipo -info SoloRhythm.dylib
ls -lh SoloRhythm.dylib
