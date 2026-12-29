#!/bin/bash
set -euo pipefail
R="$(cd "$(dirname "$0")/.." && pwd)"
O="$1"
shift
mkdir -p "$O/bin" "$O/tratamentos"
mcs -langversion:5 -target:winexe -platform:x64 -optimize+ -r:System.Windows.Forms.dll -r:System.Drawing.dll -out:"$O/bin/carga.exe" "$R/testes/carga.cs"
mcs -langversion:5 -target:exe -platform:x64 -optimize+ -out:"$O/bin/medidor.exe" "$R/testes/medidor.cs"
mcs -langversion:5 -unsafe -target:winexe -platform:x64 -optimize+ -out:"$O/bin/pressao.exe" "$R/testes/pressao.cs"
com_marca() { printf '\xef\xbb\xbf' > "$2"; sed '1s/^\xef\xbb\xbf//' "$1" >> "$2"; }
for f in estado saude abrir atualizar jogos loja alvos; do com_marca "$R/testes/$f.ps1" "$O/bin/$f.ps1"; done
cp "$R/testes/chaves.json" "$R/testes/quadros_d3d11.cs" "$O/bin/"
for f in "$R"/tratamentos/*; do b="$(basename "$f")"; case "$b" in *.ps1) com_marca "$f" "$O/tratamentos/$b" ;; *) cp -r "$f" "$O/tratamentos/" ;; esac; done
curl -sSfL --retry 4 -o /tmp/extra.7z https://github.com/ip7z/7zip/releases/download/25.01/7z2501-extra.7z
7z e -y -o"$O/bin" /tmp/extra.7z x64/7za.exe >/dev/null
curl -sSfL --retry 4 -o "$O/bin/7z.msi" https://github.com/ip7z/7zip/releases/download/25.01/7z2501-x64.msi
curl -sSfL --retry 4 -o /tmp/ds.zip https://github.com/microsoft/diskspd/releases/download/v2.2/DiskSpd.ZIP
python3 -c "import sys,zipfile; z=zipfile.ZipFile('/tmp/ds.zip'); open(sys.argv[1],'wb').write(z.read([n for n in z.namelist() if n.lower().replace(chr(92),'/')=='amd64/diskspd.exe'][0]))" "$O/bin/diskspd.exe"
sha256sum "$O"/bin/*
[ $# -gt 0 ] && bash "$R/vm/projetos.sh" "$O" "$@"
rm -rf "$O.zipado" && mkdir -p "$O.zipado" && (cd "$O" && zip -q -r -1 "$O.zipado/f.zip" .)
xorriso -as mkisofs -quiet -J -R -iso-level 3 -V FERR -o "$O.iso" "$O.zipado"
ls -la "$O.iso"
