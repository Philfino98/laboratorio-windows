param([string]$Config = 'recomendado')
$i = 'C:\trat\projetos\winhance\Winhance.Installer.exe'
$p = Start-Process $i '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP- /ALLUSERS' -PassThru
$p.WaitForExit(600000) | Out-Null
"instalador $($p.ExitCode)"
Get-Process Winhance* -ErrorAction SilentlyContinue | Stop-Process -Force
$e = (Get-ChildItem 'C:\Program Files\Winhance', 'C:\Program Files (x86)\Winhance', "$env:LOCALAPPDATA\Programs\Winhance" -Recurse -Filter Winhance.exe -ErrorAction SilentlyContinue | Select-Object -First 1).FullName
"executavel $e"
$o = 'C:\lab\winhance_saida.txt'
$p = Start-Process $e "--headless --config C:\trat\projetos\winhance\$Config.winhance" -PassThru -RedirectStandardOutput $o -RedirectStandardError "$o.erro"
if (-not $p.WaitForExit(2400000)) { 'tempo esgotado'; $p.Kill() }
"aplicacao $($p.ExitCode)"
Get-Content $o, "$o.erro" -Tail 80 -ErrorAction SilentlyContinue
Get-ChildItem 'C:\ProgramData\Winhance' -Recurse -Filter *.log -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 1 | ForEach-Object { $_.FullName; Get-Content $_.FullName -Tail 120 }
