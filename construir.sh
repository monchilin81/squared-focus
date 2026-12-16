#!/bin/zsh
# Compila Squared Focus y crea «build/Squared Focus.app», firmada solo para este Mac.
set -e
cd "${0:A:h}"
swift build -c release
app="build/Squared Focus.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$(swift build -c release --show-bin-path)/SquaredFocus" "$app/Contents/MacOS/"
cat > "$app/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.squaredfocus.app</string>
<key>CFBundleName</key><string>Squared Focus</string>
<key>CFBundleDisplayName</key><string>Squared Focus</string>
<key>CFBundleExecutable</key><string>SquaredFocus</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.6</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleDevelopmentRegion</key><string>es</string>
<key>LSMinimumSystemVersion</key><string>15.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
P
codesign --force --options runtime --sign - "$app"
echo "Lista: $PWD/$app"
