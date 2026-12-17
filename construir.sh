#!/bin/zsh
# Compila Squared Focus y crea «build/Squared Focus.app», firmada solo para este Mac.
# Con «./construir.sh instalar», además la lleva a Aplicaciones.
set -e
cd "${0:A:h}"
swift build -c release
app="build/Squared Focus.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$(swift build -c release --show-bin-path)/SquaredFocus" "$app/Contents/MacOS/"
cp Recursos/*.shortcut "$app/Contents/Resources/"
cat > "$app/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.squaredfocus.app</string>
<key>CFBundleName</key><string>Squared Focus</string>
<key>CFBundleDisplayName</key><string>Squared Focus</string>
<key>CFBundleExecutable</key><string>SquaredFocus</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.12</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleDevelopmentRegion</key><string>es</string>
<key>CFBundleLocalizations</key><array><string>es</string></array>
<key>LSMinimumSystemVersion</key><string>15.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
P
codesign --force --options runtime --sign - "$app"
if [[ "$1" == instalar ]]; then
  # No sustituye la app mientras está abierta: podría haber una sesión en marcha.
  if pgrep -xq SquaredFocus; then echo "Squared Focus está abierta: ciérrala antes de instalar."; exit 1; fi
  destino="/Applications/Squared Focus.app"
  rm -rf "$destino" && mv "$app" "$destino" && app="$destino"
fi
echo "Lista: $app"
