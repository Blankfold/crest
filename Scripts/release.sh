#!/bin/bash
# Builds a release DMG (PLAN section 10): clean universal Release build, ad-hoc signature with
# Hardened Runtime and the sandbox entitlements (no Apple Developer account, so NOT notarized),
# checks, styled window with an Applications shortcut, SHA-256. Packaging drives Finder, so
# run it logged in. Usage: Scripts/release.sh
set -euo pipefail
cd "$(dirname "$0")/.."

command -v xcodegen >/dev/null || { echo "xcodegen missing: brew install xcodegen" >&2; exit 1; }
if ! xcodebuild -version >/dev/null 2>&1; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
die() { echo "release: $*" >&2; exit 1; }

OUT=build/release
DERIVED=$OUT/DerivedData
STAGE=$OUT/dmg
VOL=Steady
[ -d "/Volumes/$VOL" ] && die "/Volumes/$VOL is already mounted; eject it first."
rm -rf "${OUT:?}"
mkdir -p "$STAGE"

Scripts/privacy-audit.sh
Scripts/profile-guard.sh
xcodegen generate --quiet

# - CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO keeps the debugging entitlement
#   (get-task-allow) out of the shipped app.
# - Stripping removes debug symbols, which carry local paths (and so the builder's
#   user name). The check after signing fails the release if any are left.
xcodebuild -project Steady.xcodeproj -scheme Steady -configuration Release \
  -destination 'generic/platform=macOS' -derivedDataPath "$DERIVED" -quiet \
  ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO \
  CODE_SIGN_IDENTITY=- CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO \
  DEPLOYMENT_POSTPROCESSING=YES STRIP_INSTALLED_PRODUCT=YES \
  clean build

APP=$STAGE/Steady.app
ditto "$DERIVED/Build/Products/Release/Steady.app" "$APP"

# Final ad-hoc signature with Hardened Runtime.
codesign --force --sign - --options runtime \
  --entitlements Steady/Resources/Steady.entitlements "$APP"

# Checks on exactly what gets packaged.
codesign --verify --strict --deep "$APP" || die "signature does not verify"
SIGNATURE=$(codesign -dvv "$APP" 2>&1)
grep -q 'flags=.*runtime' <<<"$SIGNATURE" || die "Hardened Runtime is off"
ENTITLED=$(codesign -d --entitlements - --xml "$APP" 2>/dev/null | plutil -convert json -o - - \
  | /usr/bin/python3 -I -c 'import json,sys; d=json.load(sys.stdin); print(" ".join(sorted(k for k,v in d.items() if v)))')
WANTED="com.apple.security.app-sandbox com.apple.security.files.user-selected.read-write"
[ "$ENTITLED" = "$WANTED" ] || die "unexpected entitlements: $ENTITLED"

if LC_ALL=C grep -rqaF -e "$HOME" -e "$PWD" "$APP"; then
  die "local paths found inside Steady.app, not packaging."
fi

ARCHS_BUILT=$(lipo -archs "$APP/Contents/MacOS/Steady")
for arch in arm64 x86_64; do
  [[ " $ARCHS_BUILT " == *" $arch "* ]] || die "missing $arch slice (got: $ARCHS_BUILT)"
done

Scripts/privacy-audit.sh --binary "$APP"

VERSION=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist")
DMG=Steady-$VERSION.dmg
ln -s /Applications "$STAGE/Applications"
mkdir "$STAGE/.background"
cp Design/DMGBackground.tiff "$STAGE/.background/background.tiff"

# Lay out the window in a writable image, then compress it. Icon positions and
# window size must match Design/DMGBackground.svg.
RW=$OUT/rw.dmg
hdiutil create -quiet -volname "$VOL" -srcfolder "$STAGE" -fs HFS+ -format UDRW "$RW"
hdiutil attach -quiet -noautoopen "$RW"
# Never leave the image mounted if the layout fails.
trap 'hdiutil detach -quiet "/Volumes/$VOL" 2>/dev/null || true' EXIT
osascript <<APPLESCRIPT
tell application "Finder"
  tell disk "$VOL"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set pathbar visible of container window to false
    -- 640x420 content plus the 28 pt title bar.
    set bounds of container window to {200, 120, 840, 568}
    set opts to icon view options of container window
    set arrangement of opts to not arranged
    set icon size of opts to 128
    set text size of opts to 13
    set background picture of opts to file ".background:background.tiff"
    set position of item "Steady.app" of container window to {180, 214}
    set position of item "Applications" of container window to {460, 214}
    update without registering applications
    delay 1
    close
  end tell
end tell
APPLESCRIPT
sync
hdiutil detach -quiet "/Volumes/$VOL"
trap - EXIT
hdiutil convert -quiet "$RW" -format UDZO -imagekey zlib-level=9 -o "$OUT/$DMG"
rm -f "${RW:?}"
hdiutil verify -quiet "$OUT/$DMG"

# Checksum file uses the bare file name, so `shasum -c` works next to the download.
(cd "$OUT" && shasum -a 256 "$DMG" > "$DMG.sha256")

echo
echo "Architectures: $ARCHS_BUILT"
echo "Signature:     ad-hoc, NOT notarized"
echo "DMG:           $OUT/$DMG"
echo "SHA-256:       $(cut -d' ' -f1 "$OUT/$DMG.sha256")"
