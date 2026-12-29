#!/bin/bash
set -euo pipefail
O="$1/projetos"
shift
mkdir -p "$O"
gh() { curl -sSfL --retry 4 --retry-delay 5 -o "$2" "https://github.com/$1"; }
for p in "$@"; do
  case "$p" in
    winutil) mkdir -p "$O/winutil"; gh ChrisTitusTech/winutil/releases/download/26.12.13/winutil.ps1 "$O/winutil/winutil.ps1" ;;
    win11debloat) gh Raphire/Win11Debloat/releases/download/2026.12.28-r2/Win11Debloat.zip /tmp/w.zip; mkdir -p "$O/win11debloat"; unzip -q /tmp/w.zip -d "$O/win11debloat" ;;
    winhance) mkdir -p "$O/winhance"; gh memstechtips/Winhance/releases/download/v26.12.20/Winhance.Installer.exe "$O/winhance/Winhance.Installer.exe"
      curl -sSfL -o "$O/winhance/recomendado.winhance" https://raw.githubusercontent.com/memstechtips/Winhance/v26.12.20/src/Winhance.UI/Features/Common/Resources/Configs/Winhance_Recommended_Config.winhance ;;
    atlas) git clone -q --depth 1 --branch 0.6.2 https://github.com/Atlas-OS/Atlas /tmp/atlas; mkdir -p "$O/atlas"; cp -r /tmp/atlas/package/. "$O/atlas/" ;;
    optimizer) mkdir -p "$O/optimizer"; gh hellzerg/optimizer/releases/download/18.1/Optimizer.exe "$O/optimizer/Optimizer.exe"
      for v in 10 11; do curl -sSfL -o "$O/optimizer/template-windows$v.json" "https://raw.githubusercontent.com/hellzerg/optimizer/18.1/templates/template-windows$v.json"; done ;;
    sophia11) gh farag2/Sophia-Script-for-Windows/releases/download/8.2.0/Sophia.Script.for.Windows.11.v8.2.0.zip /tmp/s.zip; mkdir -p "$O/sophia"; unzip -q /tmp/s.zip -d "$O/sophia" ;;
    sophia10) gh farag2/Sophia-Script-for-Windows/releases/download/8.2.0/Sophia.Script.for.Windows.10.v7.2.0.zip /tmp/s.zip; mkdir -p "$O/sophia"; unzip -q /tmp/s.zip -d "$O/sophia" ;;
    privacysexy) mkdir -p "$O/privacysexy"; curl -sSfL -o /tmp/windows.yaml https://raw.githubusercontent.com/undergroundwires/privacy.sexy/0.13.8/src/application/collections/windows.yaml
      python3 "$(dirname "$0")/compilar_privacysexy.py" /tmp/windows.yaml standard "$O/privacysexy/padrao.bat" ;;
  esac
  echo "$p: $(du -sh "$O" | cut -f1)"
done
find "$O" -type f \( -name '*.ps1' -o -name '*.exe' -o -name '*.bat' -o -name '*.winhance' \) -size -200M -exec sha256sum {} + | head -40
