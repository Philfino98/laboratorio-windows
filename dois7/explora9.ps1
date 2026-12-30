param([string]$Fase)
$ErrorActionPreference = 'Continue'
$v = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
"VERSAO $($v.DisplayVersion) $($v.CurrentBuild).$($v.UBR)"
$de = (Get-Date).AddHours(-2)
'--- sistema'
Get-WinEvent -FilterHashtable @{ LogName = 'System'; StartTime = $de; Id = 1074, 6006, 6008, 41, 7043, 7000, 7001, 7009, 7011, 7022, 7023, 7024, 7031, 7034, 10010, 109, 13, 12, 19, 20, 43 } -ErrorAction SilentlyContinue | Sort-Object TimeCreated | Select-Object -Last 90 | ForEach-Object { $m = ($_.Message -replace '\s+', ' '); "$($_.TimeCreated.ToString('HH:mm:ss')) $($_.Id) $($_.ProviderName) $($m.Substring(0, [Math]::Min(260, $m.Length)))" }
'--- pendencias'
foreach ($k in 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\PackagesPending', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') { "$k $(Test-Path $k)" }
'--- cbs'
Get-Content C:\Windows\Logs\CBS\CBS.log -Tail 4000 -ErrorAction SilentlyContinue | Select-String -Pattern 'Error|Failed|shutdown|Startup|Reboot|poqexec|preshutdown|Trusted Installer' | Select-Object -Last 120 | ForEach-Object { "$_".Substring(0, [Math]::Min(230, "$_".Length)) }
'--- agenda de desligar'
Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control' | Select-Object PreshutdownOrder, WaitToKillServiceTimeout | Format-List | Out-String
"FIM $Fase"
