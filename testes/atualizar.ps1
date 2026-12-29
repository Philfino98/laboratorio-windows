param([string]$Fase = 'instalar')
$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
$k = 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'
if ($Fase -eq 'instalar') {
    'PauseUpdatesExpiryTime', 'PauseFeatureUpdatesEndTime', 'PauseQualityUpdatesEndTime', 'PauseUpdatesStartTime', 'PauseFeatureUpdatesStartTime', 'PauseQualityUpdatesStartTime' | ForEach-Object { Remove-ItemProperty $k $_ -ErrorAction SilentlyContinue }
    $s = New-Object -ComObject Microsoft.Update.Session
    $b = $s.CreateUpdateSearcher()
    $b.ServerSelection = 2
    $r = $b.Search("IsInstalled=0 and IsHidden=0")
    $lista = New-Object -ComObject Microsoft.Update.UpdateColl
    foreach ($u in $r.Updates) {
        "ACHOU | $($u.Title) | $([math]::Round($u.MaxDownloadSize/1MB)) MB"
        if ($u.InstallationBehavior.CanRequestUserInput) { continue }
        if (-not $u.EulaAccepted) { $u.AcceptEula() }
        [void]$lista.Add($u)
    }
    if ($lista.Count -eq 0) { 'NADA'; return }
    $d = $s.CreateUpdateDownloader(); $d.Updates = $lista
    "BAIXOU | $($d.Download().ResultCode)"
    $i = $s.CreateUpdateInstaller(); $i.Updates = $lista
    $x = $i.Install()
    for ($n = 0; $n -lt $lista.Count; $n++) { "INSTALOU | $($x.GetUpdateResult($n).ResultCode) | 0x$('{0:X8}' -f $x.GetUpdateResult($n).HResult) | $($lista.Item($n).Title)" }
    "REINICIAR | $($x.RebootRequired)"
}
if ($Fase -eq 'fechar') {
    $e = (Get-ChildItem 'C:\ProgramData\Microsoft\Windows Defender\Platform\*\MpCmdRun.exe', 'C:\Program Files\Windows Defender\MpCmdRun.exe' -ErrorAction SilentlyContinue | Select-Object -First 1).FullName
    if ($e) { $p = Start-Process $e '-SignatureUpdate' -PassThru -Wait -WindowStyle Hidden; "DEFENDER | $($p.ExitCode)" }
    Get-CimInstance -Namespace root/CIMV2/mdm/dmmap -ClassName MDM_EnterpriseModernAppManagement_AppManagement01 | Invoke-CimMethod -MethodName UpdateScanMethod | Out-Null
    Start-Sleep 900
    "LOJA | $(@(Get-AppxPackage -AllUsers | Where-Object { -not $_.IsFramework }).Count) pacotes"
    dism /online /cleanup-image /startcomponentcleanup | Select-Object -Last 3
    $ate = (Get-Date).ToUniversalTime().AddDays(35).ToString('yyyy-MM-ddTHH:mm:ssZ'); $ini = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
    foreach ($n in 'PauseUpdatesExpiryTime', 'PauseFeatureUpdatesEndTime', 'PauseQualityUpdatesEndTime') { Set-ItemProperty $k $n $ate }
    foreach ($n in 'PauseUpdatesStartTime', 'PauseFeatureUpdatesStartTime', 'PauseQualityUpdatesStartTime') { Set-ItemProperty $k $n $ini }
    Start-Process rundll32.exe 'advapi32.dll,ProcessIdleTasks' -Wait
}
$v = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
"VERSAO | $($v.DisplayVersion) $($v.CurrentBuild).$($v.UBR)"
