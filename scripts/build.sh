#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ "$(uname -s)" == Darwin ]] || { echo "Build requires macOS and Xcode Command Line Tools."; exit 1; }
command -v xcrun >/dev/null
command -v python3 >/dev/null
mkdir -p dist build
APP="$PWD/dist/ChromaLens.app"
rm -rf "$APP" build/ChromaLens.iconset build/dmg-stage
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" build/ChromaLens.iconset build/dmg-stage
SDK="$(xcrun --sdk macosx --show-sdk-path)"
# Test the production color conversion and hands-free scan tracker first.
xcrun --sdk macosx swiftc -swift-version 5 Sources/ColorMath.swift Sources/StudioMath.swift Sources/ScanRecord.swift Sources/MusicTextTools.swift Tests/main.swift -o build/color-tests
./build/color-tests
# Compile both native slices without third-party dependencies.
for ARCH in arm64 x86_64; do
  xcrun --sdk macosx swiftc -swift-version 5 -sdk "$SDK" -target "${ARCH}-apple-macos13.0" -O \
    Sources/*.swift -o "build/ChromaLens-$ARCH"
done
lipo -create build/ChromaLens-arm64 build/ChromaLens-x86_64 -output "$APP/Contents/MacOS/ChromaLens"
cp scripts/Info.plist "$APP/Contents/Info.plist"
python3 scripts/icon.py build/icon.png
for SIZE in 16 32 128 256 512; do
  sips -z "$SIZE" "$SIZE" build/icon.png --out "build/ChromaLens.iconset/icon_${SIZE}x${SIZE}.png" >/dev/null
  RETINA=$((SIZE*2))
  sips -z "$RETINA" "$RETINA" build/icon.png --out "build/ChromaLens.iconset/icon_${SIZE}x${SIZE}@2x.png" >/dev/null
done
iconutil -c icns build/ChromaLens.iconset -o "$APP/Contents/Resources/ChromaLens.icns"
plutil -lint "$APP/Contents/Info.plist"
codesign --force --sign - --entitlements scripts/Entitlements.plist "$APP"
codesign --verify --deep --strict "$APP"
lipo -info "$APP/Contents/MacOS/ChromaLens"
ditto "$APP" build/dmg-stage/ChromaLens.app
ln -s /Applications build/dmg-stage/Applications
DMG="$PWD/dist/ChromaLens-0.3.1-universal.dmg"
rm -f "$DMG"
hdiutil create -volname "ChromaLens" -srcfolder build/dmg-stage -format UDZO -ov "$DMG"
hdiutil verify "$DMG"
(cd dist && shasum -a 256 "$(basename "$DMG")" > "$(basename "$DMG").sha256")
echo "Built $DMG"
