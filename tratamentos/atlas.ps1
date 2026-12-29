param([string]$Fase = 'instalar')
$p = 'C:\trat\projetos\atlas\Executables'
if ($Fase -eq 'preparar') {
    $j = 'C:\lab\atlas_preparo'
    New-Item -ItemType Directory -Force $j | Out-Null
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$p\AtlasModules\Scripts\Preparation\Update-Windows.ps1" -JobPath $j -OpenWindowsUpdate
    "preparo terminou com $LASTEXITCODE"
    Get-Content "$j\state.json" -ErrorAction SilentlyContinue
    Get-Content "$j\updates.log" -Tail 40 -ErrorAction SilentlyContinue
    return
}
Set-Location $p
& powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -Command "& '$p\AtlasModules\Scripts\Entry\Install-Atlas.ps1' -Option @('defender-enable','mitigations-default','auto-updates-disable','keyboard-shortcuts','disable-power-saving','disable-core-isolation') -Unattended -WindowsSecurityConfirmed"
"Atlas terminou com $LASTEXITCODE"
Get-ChildItem 'C:\Windows\AtlasModules\Logs', 'C:\ProgramData\AtlasOS' -Recurse -Include *.log, *.txt, *.json -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 6 | ForEach-Object { "== $($_.FullName)"; Get-Content $_.FullName -Tail 60 }
