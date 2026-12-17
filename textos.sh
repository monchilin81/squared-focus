#!/bin/zsh
# Saca del código todos los textos que se enseñan y los añade a Recursos/Localizable.xcstrings.
# Después hay que traducir al inglés los nuevos (los que salgan sin «en»).
set -e
cd "${0:A:h}"
tmp=$(mktemp -d)
swift build -Xswiftc -emit-localized-strings -Xswiftc -emit-localized-strings-path -Xswiftc "$tmp" >/dev/null
[[ -f Recursos/Localizable.xcstrings ]] || printf '{"sourceLanguage":"es","strings":{},"version":"1.0"}' > Recursos/Localizable.xcstrings
xcrun xcstringstool sync Recursos/Localizable.xcstrings --stringsdata ${(f)"$(ls "$tmp"/*.stringsdata | grep -v Ensayo)"}
rm -rf "$tmp"
python3 -c "
import json; d=json.load(open('Recursos/Localizable.xcstrings'))
faltan=[k for k,v in d['strings'].items() if 'en' not in v.get('localizations',{}) and v.get('shouldTranslate',True)]
print(len(d['strings']),'textos,',len(faltan),'sin inglés'); [print('  ',repr(k)) for k in faltan]"
