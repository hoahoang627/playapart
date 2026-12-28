#!/bin/sh
# For the maintainer: tests, builds, signs with the Developer ID, has Apple notarize and publishes this version on GitHub.
# "./release.sh --try" does everything except the tag and the release. Needs Xcode signed in to the developer account
# (Xcode makes the signature and the upload: no password or key is stored here) and gh signed in to GitHub.
set -eu
cd "$(dirname "$0")"
APP_NAME=SoundSplit; HELPER_NAME=SoundSplitHelper; BUNDLE_ID=com.hoahoang.soundsplit; DEVELOPMENT_CERTIFICATE="Apple Development"
REPOSITORY=hoahoang627/soundsplit; BRANCH=main; CHECK=test
# .releases is hidden on purpose: Finder would otherwise offer its copies of the app next to the installed one.
NOTARY_TRIES=30; NOTARY_PAUSE=20        # Apple's check: seconds to minutes
VERSION=$(./build.sh --version); TAG="v$VERSION"
fail() { echo "release: $1" >&2; exit 1; }

TRY=0; [ "${1:-}" = "--try" ] && TRY=1
OUT=".releases/$VERSION"; [ "$TRY" = 0 ] || OUT=".releases/try"   # a try never replaces the files of a published version
ARCHIVE="$OUT/$APP_NAME.xcarchive"
[ -z "$(git status --porcelain)" ] || fail "commit your changes first"
if [ "$TRY" = 0 ]; then
  git fetch -q origin "$BRANCH" --tags
  [ "$(git rev-parse HEAD)" = "$(git rev-parse "origin/$BRANCH")" ] || fail "publish from an up-to-date $BRANCH"
  ! git rev-parse -q --verify "refs/tags/$TAG" > /dev/null || fail "$TAG exists: raise VERSION in build.sh"
  passed=$(gh api "repos/$REPOSITORY/commits/$(git rev-parse HEAD)/check-runs" --jq "[.check_runs[] | select(.name == \"$CHECK\" and .conclusion == \"success\")] | length")
  [ "$passed" -gt 0 ] || fail "GitHub's tests haven't passed on this commit (yet)"
fi
# The team: "git config release.team <id>" in this clone, else the one of this Mac's development certificate.
TEAM=$(git config --get release.team || true)
[ -n "$TEAM" ] || TEAM=$(security find-certificate -c "$DEVELOPMENT_CERTIFICATE" -p | openssl x509 -noout -subject -nameopt multiline | awk -F' = ' '/organizationalUnitName/ { print $2 }')
[ -n "$TEAM" ] || fail "no $DEVELOPMENT_CERTIFICATE certificate: sign in under Xcode › Settings › Accounts"

./test.sh
UNIVERSAL=1 SIGN_IDENTITY=- ./build.sh
rm -rf "$OUT"; mkdir -p "$ARCHIVE/Products/Applications" "$ARCHIVE/dSYMs"
ditto ".build/$APP_NAME.app" "$ARCHIVE/Products/Applications/$APP_NAME.app"
ditto ".build/$APP_NAME.dSYM" "$ARCHIVE/dSYMs/$APP_NAME.app.dSYM"
ditto ".build/$HELPER_NAME.dSYM" "$ARCHIVE/dSYMs/$HELPER_NAME.dSYM"
PLIST_HEAD='<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"><plist version="1.0"><dict>'
cat > "$ARCHIVE/Info.plist" <<PLIST
$PLIST_HEAD
<key>ApplicationProperties</key><dict>
<key>ApplicationPath</key><string>Applications/$APP_NAME.app</string>
<key>Architectures</key><array><string>arm64</string><string>x86_64</string></array>
<key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
<key>CFBundleShortVersionString</key><string>$VERSION</string>
<key>CFBundleVersion</key><string>$VERSION</string>
<key>SigningIdentity</key><string></string>
<key>Team</key><string>$TEAM</string></dict>
<key>ArchiveVersion</key><integer>2</integer>
<key>CreationDate</key><date>$(date -u +%Y-%m-%dT%H:%M:%SZ)</date>
<key>Name</key><string>$APP_NAME</string>
<key>SchemeName</key><string>$APP_NAME</string>
</dict></plist>
PLIST
cat > "$OUT/upload.plist" <<PLIST
$PLIST_HEAD
<key>method</key><string>developer-id</string>
<key>destination</key><string>upload</string>
<key>signingStyle</key><string>automatic</string>
<key>teamID</key><string>$TEAM</string>
</dict></plist>
PLIST
LOG="$OUT/release.log"
xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportOptionsPlist "$OUT/upload.plist" -exportPath "$OUT/uploaded" \
  -allowProvisioningUpdates > "$LOG" 2>&1 || { tail -20 "$LOG" >&2; fail "signing or uploading failed"; }
echo "sent to Apple, waiting for its check"
tries=0
until rm -rf "$OUT/notarized" && xcodebuild -exportNotarizedApp -archivePath "$ARCHIVE" -exportPath "$OUT/notarized" >> "$LOG" 2>&1; do
  tries=$((tries + 1)); [ "$tries" -lt "$NOTARY_TRIES" ] || { tail -20 "$LOG" >&2; fail "Apple hasn't approved it"; }
  sleep "$NOTARY_PAUSE"
done

APP="$OUT/notarized/$APP_NAME.app"
codesign --verify --strict --deep "$APP"
for signed in "$APP" "$APP/Contents/MacOS/$HELPER_NAME"; do
  codesign -dv "$signed" 2>&1 | grep -qx "TeamIdentifier=$TEAM" || fail "$signed: signed by another team than $TEAM"
  codesign -dv "$signed" 2>&1 | grep -q "flags=.*runtime" || fail "$signed: not hardened"
done
codesign -dv "$APP/Contents/MacOS/$HELPER_NAME" 2>&1 | grep -qx "Identifier=$BUNDLE_ID.helper" || fail "the helper has another name than the app trusts"
xcrun stapler validate -q "$APP" || fail "the approval isn't attached to the app"
spctl --assess --type execute "$APP" || fail "macOS would refuse this app"
for name in "$APP_NAME" "$HELPER_NAME"; do
  [ "$(lipo -archs "$APP/Contents/MacOS/$name" | tr ' ' '\n' | sort | xargs)" = "arm64 x86_64" ] || fail "$name: not built for both kinds of Mac"
done
ditto -c -k --keepParent "$APP" "$OUT/$APP_NAME.zip"
(cd "$OUT" && shasum -a 256 "$APP_NAME.zip" > "$APP_NAME.zip.sha256")
# Kept: the zip with its checksum, the log, and the symbols to read crash reports with.
mv "$ARCHIVE/dSYMs/$APP_NAME.app.dSYM" "$OUT/$APP_NAME.dSYM"; mv "$ARCHIVE/dSYMs/$HELPER_NAME.dSYM" "$OUT/"
rm -rf "$ARCHIVE" "$OUT/notarized" "$OUT/uploaded" "$OUT/upload.plist"
echo "ready: $OUT/$APP_NAME.zip"
[ "$TRY" = 0 ] || exit 0
# GitHub makes the tag together with the release, so that a failure leaves nothing half done.
gh release create "$TAG" "$OUT/$APP_NAME.zip" "$OUT/$APP_NAME.zip.sha256" --repo "$REPOSITORY" --target "$(git rev-parse HEAD)" --title "$APP_NAME $VERSION" --generate-notes
