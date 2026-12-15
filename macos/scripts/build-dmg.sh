#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="0.1.0"
APP="dist/업무관리.app"
DMG="dist/업무관리-$VERSION.dmg"
RW="dist/rw.dmg"
STAGE="dist/staging"
VOL="업무관리 설치"

swift build -c release --arch arm64
BIN="$(swift build -c release --arch arm64 --show-bin-path)/WorklogPanel"

rm -rf "$APP" "$STAGE" "$DMG" "$RW"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$STAGE/.background"
cp "$BIN" "$APP/Contents/MacOS/업무관리"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$APP"

swift scripts/make-dmg-background.swift dist/bg.png 1 >/dev/null
swift scripts/make-dmg-background.swift dist/bg@2x.png 2 >/dev/null
tiffutil -cathidpicheck dist/bg.png dist/bg@2x.png -out "$STAGE/.background/bg.tiff" 2>/dev/null
rm -f dist/bg.png dist/bg@2x.png

cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"

if [ -e "/Volumes/$VOL" ]; then echo "먼저 '$VOL' 디스크를 꺼내세요" >&2; exit 1; fi
hdiutil create -volname "$VOL" -srcfolder "$STAGE" -ov -format UDRW "$RW" >/dev/null
MP="$(hdiutil attach "$RW" -readwrite -noverify -noautoopen | grep -o "/Volumes/.*$" | head -1)"

osascript - "$VOL" <<'OSA' || echo "warning: Finder window layout skipped (allow Finder automation to style the dmg window)" >&2
on run argv
    tell application "Finder"
        tell disk (item 1 of argv)
            open
            delay 1
            set w to container window
            set current view of w to icon view
            set toolbar visible of w to false
            set statusbar visible of w to false
            set bounds of w to {200, 120, 760, 528}
            set o to icon view options of w
            set arrangement of o to not arranged
            set icon size of o to 104
            set text size of o to 13
            set background picture of o to file ".background:bg.tiff"
            set position of item "업무관리.app" to {150, 184}
            set position of item "Applications" to {410, 184}
            set bounds of w to {200, 120, 760, 528}
            update without registering applications
            delay 1
            close
            open
            delay 1
            set bounds of container window to {200, 120, 760, 528}
            delay 1
            close
        end tell
    end tell
end run
OSA

cp Resources/VolumeIcon.icns "$MP/.VolumeIcon.icns"
xcrun SetFile -a C "$MP"
rm -rf "$MP/.fseventsd"
sync
hdiutil detach "$MP" >/dev/null
hdiutil convert "$RW" -format UDZO -o "$DMG" >/dev/null
rm -rf "$RW" "$STAGE"
echo "$DMG"
