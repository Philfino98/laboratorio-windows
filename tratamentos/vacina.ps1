param([string]$Fase = 'esperar', [int]$Minutos = 100)
$ErrorActionPreference = 'Continue'
function Agora { $m = Get-MpComputerStatus; "$(Get-Date -Format 'HH:mm:ss') | versao $($m.AntivirusSignatureVersion) | criada $($m.AntivirusSignatureLastUpdated) | tempo real $($m.RealTimeProtectionEnabled)" }
$exe = (Get-ChildItem 'C:\ProgramData\Microsoft\Windows Defender\Platform\*\MpCmdRun.exe', 'C:\Program Files\Windows Defender\MpCmdRun.exe' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 1).FullName
Agora
$ini = Get-Date
& $exe -RemoveDefinitions -All 2>&1 | Out-String
"depois de voltar para a vacina antiga: $(Agora)"
Set-MpPreference -SignatureUpdateInterval 1
Get-MpPreference | Select-Object SignatureFallbackOrder, SignatureUpdateInterval, SignatureScheduleDay, SignatureDisableUpdateOnStartupWithoutEngine | Format-List | Out-String
Get-Service wuauserv, WaaSMedicSvc | Select-Object Name, StartType, Status | Format-Table | Out-String
$antes = (Get-MpComputerStatus).AntivirusSignatureVersion
$fim = (Get-Date).AddMinutes($Minutos)
while ((Get-Date) -lt $fim) { Start-Sleep 300; Agora; if ((Get-MpComputerStatus).AntivirusSignatureVersion -ne $antes) { 'MUDOU SOZINHA'; break } }
Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-Windows Defender/Operational'; Id = 2000, 2001, 2002, 2003, 2010, 2011, 2012; StartTime = $ini } -ErrorAction SilentlyContinue | Sort-Object TimeCreated | ForEach-Object { "$($_.TimeCreated.ToString('HH:mm:ss')) | $($_.Id) | $(($_.Message -replace '\s+', ' ').Substring(0, [Math]::Min(420, ($_.Message -replace '\s+', ' ').Length)))" }
"busca pedida agora, pela ordem padrao do Windows: $(Agora)"
& $exe -SignatureUpdate 2>&1 | Out-String
Agora
Get-Service wuauserv | Select-Object Name, StartType, Status | Format-Table | Out-String
