#!/bin/bash
# Dev-time tool: renders Design/*.svg into the app icon, the menu bar template image and the
# DMG background. The results are committed, so building needs no librsvg.
# Requires rsvg-convert (brew install librsvg). Usage: Scripts/make-icons.sh
set -euo pipefail
cd "$(dirname "$0")/.."
command -v rsvg-convert >/dev/null || { echo "rsvg-convert missing: brew install librsvg" >&2; exit 1; }

CAT=Steady/Resources/Assets.xcassets
SET=$CAT/AppIcon.appiconset
mkdir -p "$SET"

entries=""
for spec in 16:1 16:2 32:1 32:2 128:1 128:2 256:1 256:2 512:1 512:2; do
  pt=${spec%:*}; sc=${spec#*:}; px=$((pt*sc))
  name="icon_${pt}x${pt}@${sc}x.png"
  rsvg-convert -w $px -h $px Design/AppIcon.svg -o "$SET/$name"
  entries+="    { \"filename\" : \"$name\", \"idiom\" : \"mac\", \"scale\" : \"${sc}x\", \"size\" : \"${pt}x${pt}\" },"$'\n'
done
printf '{\n  "images" : [\n%s\n  ],\n  "info" : { "author" : "xcode", "version" : 1 }\n}\n' "${entries%,$'\n'}" > "$SET/Contents.json"
echo "App icon written to $SET"

# Menu bar template image, 18 pt at 1x and 2x.
IS="$CAT/MenuBarIcon.imageset"
mkdir -p "$IS"
rsvg-convert -w 18 -h 18 Design/MenuBarIcon.svg -o "$IS/MenuBarIcon.png"
rsvg-convert -w 36 -h 36 Design/MenuBarIcon.svg -o "$IS/MenuBarIcon@2x.png"
cat > "$IS/Contents.json" <<J
{
  "images" : [
    { "filename" : "MenuBarIcon.png", "idiom" : "universal", "scale" : "1x" },
    { "filename" : "MenuBarIcon@2x.png", "idiom" : "universal", "scale" : "2x" }
  ],
  "info" : { "author" : "xcode", "version" : 1 },
  "properties" : { "template-rendering-intent" : "template" }
}
J
echo "Menu bar image written"

# DMG window background (640x420 pt), 1x+2x in one TIFF so Finder picks the right one.
TMP_BG=$(mktemp -d)
rsvg-convert -w 640 -h 420 Design/DMGBackground.svg -o "$TMP_BG/bg.png"
rsvg-convert -w 1280 -h 840 Design/DMGBackground.svg -o "$TMP_BG/bg@2x.png"
tiffutil -cathidpicheck "$TMP_BG/bg.png" "$TMP_BG/bg@2x.png" -out Design/DMGBackground.tiff 2>/dev/null
rm -rf "${TMP_BG:?}"
echo "DMG background written to Design/DMGBackground.tiff"
