#!/bin/bash
# Builds ScrlFlip.app from Sources/ScrlFlip, installs it in /Applications and opens it.
#   ./build.sh --dmg   builds it for Apple silicon and Intel and packs it into .build/ScrlFlip.dmg for a
#                      release instead: a disk image with the app and an Applications folder to drag it
#                      onto. Nothing is installed.
# Requires Xcode or the Command Line Tools.
set -e
cd "$(dirname "$0")"
DMG=0; [ "$1" = "--dmg" ] && DMG=1

# Close any running copy first, otherwise "open" would just reuse the old one.
[ $DMG = 0 ] && { pkill -x ScrlFlip 2>/dev/null || true; }

# Built in a hidden folder, so Spotlight only finds the installed copy.
APP=".build/ScrlFlip.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

# Swift 6 language mode (strict concurrency checks). The target matches LSMinimumSystemVersion below.
# A release is built for both kinds of Mac and joined into one universal binary.
if [ $DMG = 1 ]; then
    for ARCH in arm64 x86_64; do
        swiftc -O -swift-version 6 -target "$ARCH-apple-macos13.0" \
            Sources/ScrlFlip/*.swift -o ".build/ScrlFlip-$ARCH"
    done
    lipo -create .build/ScrlFlip-arm64 .build/ScrlFlip-x86_64 -output "$APP/Contents/MacOS/ScrlFlip"
    rm .build/ScrlFlip-arm64 .build/ScrlFlip-x86_64
else
    swiftc -O -swift-version 6 -target "$(uname -m)-apple-macos13.0" \
        Sources/ScrlFlip/*.swift -o "$APP/Contents/MacOS/ScrlFlip"
fi

# The app icons are drawn by Icon/make-icon.swift; each is only redrawn when its .icns is missing.
if [ ! -f Icon/AppIcon.icns ]; then swift Icon/make-icon.swift; fi
if [ ! -f Icon/AppIcon-Dark.icns ]; then APPEARANCE=dark swift Icon/make-icon.swift; fi
cp Icon/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
# The dark-mode icon. The app shows it by itself (About ScrlFlip > App icon).
cp Icon/AppIcon-Dark.icns "$APP/Contents/Resources/AppIcon-Dark.icns"

cat > "$APP/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>ScrlFlip</string>
    <key>CFBundleDisplayName</key><string>ScrlFlip</string>
    <key>CFBundleIdentifier</key><string>app.scrlflip.ScrlFlip</string>
    <key>CFBundleExecutable</key><string>ScrlFlip</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleVersion</key><string>6</string>
    <key>CFBundleShortVersionString</key><string>2.0</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
    <key>LSUIElement</key><true/>
    <key>NSAppleEventsUsageDescription</key><string>ScrlFlip hands what it announces to VoiceOver, so you hear it in your VoiceOver voice, after what VoiceOver is saying.</string>
</dict>
</plist>
EOF

# Signing. A throwaway ("ad-hoc") signature changes with every build, so macOS would treat each
# build as a new app (and announce its login item again). Instead the app is signed with a local,
# self-made certificate that stays the same. It lives in its own keychain in .signing/ (not your
# login keychain) and is created on the first build.
KEYCHAIN="$PWD/.signing/ScrlFlip.keychain-db"
KEYCHAIN_PASS="scrlflip-local-signing"
IDENTITY="ScrlFlip Local Signing"
if [ ! -f "$KEYCHAIN" ]; then
    echo "Creating the local signing certificate (one time)…"
    mkdir -p .signing
    TMP="$(mktemp -d)"
    openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -subj "/CN=$IDENTITY" \
        -addext "keyUsage=critical,digitalSignature" -addext "extendedKeyUsage=critical,codeSigning" \
        -keyout "$TMP/key.pem" -out "$TMP/cert.pem" 2>/dev/null
    openssl pkcs12 -export -inkey "$TMP/key.pem" -in "$TMP/cert.pem" -name "$IDENTITY" \
        -out "$TMP/identity.p12" -passout pass:scrlflip 2>/dev/null
    security create-keychain -p "$KEYCHAIN_PASS" "$KEYCHAIN"
    security set-keychain-settings "$KEYCHAIN"   # don't auto-lock
    security import "$TMP/identity.p12" -k "$KEYCHAIN" -P scrlflip -T /usr/bin/codesign >/dev/null
    security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$KEYCHAIN_PASS" "$KEYCHAIN" >/dev/null
    rm -rf "$TMP"
fi
security unlock-keychain -p "$KEYCHAIN_PASS" "$KEYCHAIN"
if codesign --force --sign "$IDENTITY" --keychain "$KEYCHAIN" "$APP" 2>/dev/null; then
    echo "Signed with the local certificate"
else
    echo "Local certificate didn't work; using a throwaway signature"
    codesign --force --sign - "$APP"
fi

# A release: the disk image. It opens as a small window, like the About window: the app on the left,
# Applications on the right, a chevron between them and "Drag ScrlFlip onto Applications" under them,
# over a faint isometric grid on a light ground (Finder can't switch a disk image's background with the system's
# appearance, and draws the icons' names in black, so it's always light). Finder lays the window out (the first run asks to let this Terminal control Finder). It isn't notarized (that
# needs a paid Apple Developer account), so macOS asks people to allow it in Privacy & Security the
# first time; the website's install guide walks through that.
if [ $DMG = 1 ]; then
    WORK="$(mktemp -d)"
    swift Icon/make-dmg-background.swift "$WORK" >/dev/null
    rm -f .build/ScrlFlip.dmg "$WORK/rw.dmg"
    hdiutil detach /Volumes/ScrlFlip -quiet 2>/dev/null || true
    hdiutil create -size 40m -fs HFS+ -volname ScrlFlip -type UDIF "$WORK/rw.dmg" >/dev/null
    hdiutil attach "$WORK/rw.dmg" -noautoopen >/dev/null
    VOL=/Volumes/ScrlFlip
    cp -R "$APP" "$VOL/"
    ln -s /Applications "$VOL/Applications"
    mkdir "$VOL/.background"
    tiffutil -cathidpicheck "$WORK/dmg-background.png" "$WORK/dmg-background@2x.png" \
        -out "$VOL/.background/background.tiff" 2>/dev/null
    # The disk shows the app icon in the window's title and on the desktop.
    cp Icon/AppIcon.icns "$VOL/.VolumeIcon.icns"
    SetFile -a C "$VOL"
    # 560 × 320 points inside; Finder's bounds include the title bar.
    osascript <<'APPLESCRIPT'
tell application "Finder"
    tell disk "ScrlFlip"
        open
        -- Finder ignores the window's size if it's set before the window has finished opening.
        delay 1
        set current view of container window to icon view
        set toolbar visible of container window to false
        set statusbar visible of container window to false
        set bounds of container window to {200, 120, 760, 468}
        set opts to icon view options of container window
        set arrangement of opts to not arranged
        set icon size of opts to 112
        set text size of opts to 13
        set background picture of opts to file ".background:background.tiff"
        set position of item "ScrlFlip.app" of container window to {150, 136}
        set position of item "Applications" of container window to {410, 136}
        set bounds of container window to {200, 120, 760, 468}
        update without registering applications
        delay 1
        close
        delay 1
    end tell
end tell
APPLESCRIPT
    sync
    rm -rf "$VOL/.fseventsd"
    hdiutil detach "$VOL" -quiet
    hdiutil convert "$WORK/rw.dmg" -format UDZO -imagekey zlib-level=9 -o .build/ScrlFlip.dmg >/dev/null
    rm -rf "$WORK"
    echo "Made .build/ScrlFlip.dmg"
    exit 0
fi

# Install. The login item points here, so it keeps working across rebuilds.
rm -rf /Applications/ScrlFlip.app
cp -R "$APP" /Applications/ScrlFlip.app
echo "Installed /Applications/ScrlFlip.app"
open /Applications/ScrlFlip.app
