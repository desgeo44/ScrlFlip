#!/bin/bash
# Builds ScrlFlip.app from Sources/ScrlFlip, installs it in /Applications and opens it.
# Requires Xcode or the Command Line Tools.
set -e
cd "$(dirname "$0")"

# Close any running copy first, otherwise "open" would just reuse the old one.
pkill -x ScrlFlip 2>/dev/null || true

# Built in a hidden folder, so Spotlight only finds the installed copy.
APP=".build/ScrlFlip.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

# Swift 6 language mode (strict concurrency checks). The target matches LSMinimumSystemVersion below.
swiftc -O -swift-version 6 -target "$(uname -m)-apple-macos13.0" \
    Sources/ScrlFlip/*.swift -o "$APP/Contents/MacOS/ScrlFlip"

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
    <key>CFBundleVersion</key><string>3</string>
    <key>CFBundleShortVersionString</key><string>1.1.1</string>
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

# Install. The login item points here, so it keeps working across rebuilds.
rm -rf /Applications/ScrlFlip.app
cp -R "$APP" /Applications/ScrlFlip.app
echo "Installed /Applications/ScrlFlip.app"
open /Applications/ScrlFlip.app
