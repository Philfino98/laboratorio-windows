param([string]$Modo = 'RunDefaults')
$p = (Get-ChildItem C:\trat\projetos\win11debloat -Recurse -Filter Win11Debloat.ps1 | Select-Object -First 1).DirectoryName
Set-Location $p
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Win11Debloat.ps1 -Silent "-$Modo"
"Win11Debloat terminou com $LASTEXITCODE"
Get-ChildItem $p -Recurse -Filter *.log | ForEach-Object { $_.FullName; Get-Content $_.FullName -Tail 40 }
