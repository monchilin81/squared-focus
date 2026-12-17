#!/bin/zsh
# Prepara Squared Focus para descargarla: la compila para Apple Silicon e Intel,
# la firma con el certificado «Developer ID Application», la manda a Apple a notarizar
# y deja «build/Squared-Focus.zip» listo para subirlo a GitHub Releases.
# Necesita, una sola vez, las credenciales guardadas en el llavero con:
#   xcrun notarytool store-credentials squared-focus --apple-id <correo> --team-id <equipo>
set -e
cd "${0:A:h}"
perfil="${PERFIL:-squared-focus}"
app="build/Squared Focus.app"
zip="build/Squared-Focus.zip"

# Se usa la huella del certificado (el nombre lleva tilde y da problemas al copiarlo).
identidad=$(security find-identity -v -p codesigning | grep -m1 "Developer ID Application" | awk '{print $2}')
if [[ -z "$identidad" ]]; then echo "Falta el certificado «Developer ID Application» en el llavero."; exit 1; fi

./construir.sh
# Binario universal (Apple Silicon e Intel) en lugar del de solo Apple Silicon.
swift build -c release --arch arm64 --arch x86_64
cp "$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/SquaredFocus" "$app/Contents/MacOS/SquaredFocus"

codesign --force --options runtime --timestamp --sign "$identidad" "$app"
codesign --verify --strict --verbose=2 "$app"

rm -f "$zip"
ditto -c -k --keepParent "$app" "$zip"
xcrun notarytool submit "$zip" --keychain-profile "$perfil" --wait
xcrun stapler staple "$app"
spctl --assess --type execute --verbose "$app"

# El zip final lleva la app con el resultado de la notarización dentro.
rm -f "$zip"
ditto -c -k --keepParent "$app" "$zip"
echo "Listo: $zip"
