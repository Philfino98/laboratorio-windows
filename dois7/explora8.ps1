param([string]$Fase)
$ErrorActionPreference = 'Continue'
$k = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\CrossDeviceResume\Configuration'
function Ver {
    $i = Get-Item $k -ErrorAction SilentlyContinue
    if ($i) { "VALORES $(@($i.GetValueNames() | ForEach-Object { "$_=$($i.GetValue($_)) ($($i.GetValueKind($_)))" }) -join ', ')" } else { 'VALORES sem chave' }
    foreach ($p in @(Get-CimInstance Win32_Process -Filter "Name='CrossDeviceResume.exe'")) { $pai = (Get-CimInstance Win32_Process -Filter "ProcessId=$($p.ParentProcessId)").Name; "PROCESSO $($p.ProcessId) pai=$pai $([int]($p.PrivatePageCount/1MB)) MB $($p.CommandLine) desde $($p.CreationDate.ToString('HH:mm:ss'))" }
    if (-not (Get-Process CrossDeviceResume -ErrorAction SilentlyContinue)) { 'PROCESSO nenhum' }
    "LIGADO $((Get-CimInstance Win32_OperatingSystem).LastBootUpTime.ToString('HH:mm:ss')) AGORA $((Get-Date).ToString('HH:mm:ss'))"
}
switch ($Fase) {
    'ver' { Ver }
    'desligar' { New-Item $k -Force -ErrorAction SilentlyContinue | Out-Null; foreach ($n in 'IsResumeAllowed', 'IsOneDriveResumeAllowed') { New-ItemProperty $k $n -PropertyType DWord -Value 0 -Force | Out-Null }; Start-Sleep 5; Ver; Get-Process CrossDeviceResume -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 40; Ver }
    'ligar' { foreach ($n in 'IsResumeAllowed', 'IsOneDriveResumeAllowed') { New-ItemProperty $k $n -PropertyType DWord -Value 1 -Force | Out-Null }; Start-Sleep 5; Ver }
}
"FIM $Fase"
