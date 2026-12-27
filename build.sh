#!/bin/sh
# Builds .build/SoundSplit.app and .build/SoundSplit.zip; installs nothing.
# Signed with SIGN_IDENTITY when set, else with this Mac's "Apple Development" certificate, else ad hoc. With an ad hoc
# signature macOS forgets the permission to press Control Center's buttons at every rebuild.
# UNIVERSAL=1: for Apple silicon and Intel (needs Xcode, not only its command line tools). --version: prints the version.
set -eu
cd "$(dirname "$0")"
APP_NAME=SoundSplit; BUNDLE_ID=com.hoahoang.soundsplit; VERSION=1.0.1; OLDEST_MACOS=14.0
DEVELOPMENT_CERTIFICATE="Apple Development"; AD_HOC=-
APP=".build/$APP_NAME.app"
if [ "${1:-}" = "--version" ]; then echo "$VERSION"; exit 0; fi
if [ "${UNIVERSAL:-0}" = 1 ]; then ARCHS="--arch arm64 --arch x86_64"; else ARCHS=""; fi
swift build -c release $ARCHS
BUILT=$(swift build -c release $ARCHS --show-bin-path)
rm -rf "$APP" ".build/$APP_NAME.zip" ".build/$APP_NAME.dSYM"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BUILT/$APP_NAME" "$APP/Contents/MacOS/"
dsymutil "$BUILT/$APP_NAME" -o ".build/$APP_NAME.dSYM" 2>/dev/null   # to read crash reports with; not part of the app
strip -x "$APP/Contents/MacOS/$APP_NAME"
cp LICENSE "$APP/Contents/Resources/"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
<key>CFBundleName</key><string>$APP_NAME</string>
<key>CFBundleExecutable</key><string>$APP_NAME</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$VERSION</string>
<key>CFBundleVersion</key><string>$VERSION</string>
<key>LSMinimumSystemVersion</key><string>$OLDEST_MACOS</string>
<key>LSUIElement</key><true/>
<key>NSLocalNetworkUsageDescription</key><string>SoundSplit looks for the AirPlay devices you can send sound and picture to.</string>
<key>NSBonjourServices</key><array><string>_airplay._tcp</string><string>_raop._tcp</string></array>
</dict></plist>
PLIST
plutil -lint "$APP/Contents/Info.plist" > /dev/null
IDENTITY="${SIGN_IDENTITY:-}"
if [ -z "$IDENTITY" ]; then
  if security find-identity -v -p codesigning 2>/dev/null | grep -q "$DEVELOPMENT_CERTIFICATE"; then IDENTITY="$DEVELOPMENT_CERTIFICATE"; else IDENTITY="$AD_HOC"; fi
fi
if ! codesign --force --options runtime --sign "$IDENTITY" "$APP"; then
  [ -z "${SIGN_IDENTITY:-}" ] || exit 1   # a certificate asked for by name must be the one used
  echo "signing with $IDENTITY failed (more than one such certificate?): signing ad hoc" >&2
  IDENTITY="$AD_HOC"; codesign --force --options runtime --sign "$IDENTITY" "$APP"
fi
codesign --verify --strict "$APP"
ditto -c -k --keepParent "$APP" ".build/$APP_NAME.zip"
echo "built $APP (signed: $IDENTITY)"
