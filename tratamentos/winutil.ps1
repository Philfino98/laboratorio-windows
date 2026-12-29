param([string]$Preset = 'Standard')
Set-Location C:\trat\projetos\winutil
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\winutil.ps1 -Preset $Preset
"winutil terminou com $LASTEXITCODE"
Get-ChildItem "$env:LOCALAPPDATA\winutil\logs", "$env:ProgramData\WinUtil" -Recurse -ErrorAction SilentlyContinue | Select-Object -Last 5 -ExpandProperty FullName
