#!/bin/sh
# Builds .build/PlayApart.app and .build/PlayApart.zip; installs nothing.
# Signed with SIGN_IDENTITY when set, else with this Mac's "Apple Development" certificate, else ad hoc. With an ad hoc
# signature macOS forgets the permission to press Control Center's buttons at every rebuild.
# UNIVERSAL=1: for Apple silicon and Intel (needs Xcode, not only its command line tools). --version: prints the version.
set -eu
cd "$(dirname "$0")"
# The id is from the app's first name, SoundSplit: with another one everybody would have to give the permission again.
APP_NAME=PlayApart; HELPER_NAME=PlayApartHelper; BUNDLE_ID=com.hoahoang.soundsplit; HELPER_ID=$BUNDLE_ID.helper; VERSION=1.3.0; OLDEST_MACOS=14.0
DEVELOPMENT_CERTIFICATE="Apple Development"; AD_HOC=-
APP=".build/$APP_NAME.app"
if [ "${1:-}" = "--version" ]; then echo "$VERSION"; exit 0; fi
if [ "${UNIVERSAL:-0}" = 1 ]; then ARCHS="--arch arm64 --arch x86_64"; else ARCHS=""; fi
swift build -c release $ARCHS
BUILT=$(swift build -c release $ARCHS --show-bin-path)
rm -rf "$APP" ".build/$APP_NAME.zip"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$APP/Contents/Library/LaunchDaemons"
for name in "$APP_NAME" "$HELPER_NAME"; do
  rm -rf ".build/$name.dSYM"
  cp "$BUILT/$name" "$APP/Contents/MacOS/"
  dsymutil "$BUILT/$name" -o ".build/$name.dSYM" 2>/dev/null   # to read crash reports with; not part of the app
  strip -x "$APP/Contents/MacOS/$name"
done
# The admin helper: macOS starts it as root when PlayApart asks, once the person has allowed it in System Settings.
cat > "$APP/Contents/Library/LaunchDaemons/$HELPER_ID.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Label</key><string>$HELPER_ID</string>
<key>BundleProgram</key><string>Contents/MacOS/$HELPER_NAME</string>
<key>MachServices</key><dict><key>$HELPER_ID</key><true/></dict>
<key>AssociatedBundleIdentifiers</key><array><string>$BUNDLE_ID</string></array>
</dict></plist>
PLIST
plutil -lint "$APP/Contents/Library/LaunchDaemons/$HELPER_ID.plist" > /dev/null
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
<key>NSLocalNetworkUsageDescription</key><string>PlayApart looks for the AirPlay devices you can send sound and picture to.</string>
<key>NSAudioCaptureUsageDescription</key><string>PlayApart holds the sound back until it matches the picture on your TV. It keeps and sends nothing.</string>
<key>NSBonjourServices</key><array><string>_airplay._tcp</string><string>_raop._tcp</string></array>
</dict></plist>
PLIST
plutil -lint "$APP/Contents/Info.plist" > /dev/null
IDENTITY="${SIGN_IDENTITY:-}"
if [ -z "$IDENTITY" ]; then
  if security find-identity -v -p codesigning 2>/dev/null | grep -q "$DEVELOPMENT_CERTIFICATE"; then IDENTITY="$DEVELOPMENT_CERTIFICATE"; else IDENTITY="$AD_HOC"; fi
fi
sign() {   # the helper first: the app's signature covers it
  codesign --force --options runtime --identifier "$HELPER_ID" --sign "$1" "$APP/Contents/MacOS/$HELPER_NAME" && codesign --force --options runtime --sign "$1" "$APP"
}
if ! sign "$IDENTITY"; then
  [ -z "${SIGN_IDENTITY:-}" ] || exit 1   # a certificate asked for by name must be the one used
  echo "signing with $IDENTITY failed (more than one such certificate?): signing ad hoc" >&2
  IDENTITY="$AD_HOC"; sign "$IDENTITY"
fi
codesign --verify --strict "$APP"
ditto -c -k --keepParent "$APP" ".build/$APP_NAME.zip"
echo "built $APP (signed: $IDENTITY)"
