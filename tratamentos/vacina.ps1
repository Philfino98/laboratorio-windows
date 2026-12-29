param([string]$Fase = 'esperar', [int]$Minutos = 100, [int]$Intervalo = 1)
$ErrorActionPreference = 'Continue'
function Agora { $m = Get-MpComputerStatus; "$(Get-Date -Format 'HH:mm:ss') | versao $($m.AntivirusSignatureVersion) | criada $($m.AntivirusSignatureLastUpdated) | tempo real $($m.RealTimeProtectionEnabled)" }
$exe = (Get-ChildItem 'C:\ProgramData\Microsoft\Windows Defender\Platform\*\MpCmdRun.exe', 'C:\Program Files\Windows Defender\MpCmdRun.exe' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 1).FullName
Agora
$ini = Get-Date
if ($Fase -eq 'custo') {
    function Rede { [long](Get-NetAdapterStatistics | Measure-Object ReceivedBytes -Sum).Sum }
    function Cpu { $t = 0; Get-Process MsMpEng, MpCmdRun, MpSigStub, 'mpam*', 'AM_*' -ErrorAction SilentlyContinue | ForEach-Object { $t += $_.CPU }; $t }
    function Medir($nome, $argumentos) {
        Start-Sleep 60
        $r = Rede; $c = Cpu; $d = (Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory; $t = Get-Date
        $o = & $exe $argumentos.Split(' ') 2>&1 | Out-String
        "CUSTO | $nome | baixou $([math]::Round(((Rede) - $r) / 1MB, 1)) MB | $([int]((Get-Date) - $t).TotalSeconds) s | processador $([math]::Round((Cpu) - $c, 1)) s | codigo $LASTEXITCODE | $(($o -replace '\s+', ' ').Trim())"
        Agora
    }
    Get-Process MsMpEng | Select-Object Name, CPU, WorkingSet64 | Format-List | Out-String
    & $exe -RemoveDefinitions -All 2>&1 | Out-String; Agora
    Medir 'MMPC a partir da vacina antiga' '-SignatureUpdate -MMPC'
    Medir 'MMPC de novo, sem nada novo' '-SignatureUpdate -MMPC'
    & $exe -RemoveDefinitions -All 2>&1 | Out-String; Agora
    Medir 'Windows Update a partir da vacina antiga' '-SignatureUpdate'
    Medir 'Windows Update de novo, sem nada novo' '-SignatureUpdate'
    Set-MpPreference -SignatureFallbackOrder 'MMPC | MicrosoftUpdateServer'
    Medir 'ordem MMPC primeiro, sem nada novo' '-SignatureUpdate'
    return
}
if ($Fase -eq 'agenda') {
    $reg = 'HKLM:\SOFTWARE\Microsoft\Windows Defender\Signature Updates'
    function Tentativa {
        $p = Get-ItemProperty $reg -ErrorAction SilentlyContinue
        foreach ($n in 'SignatureUpdateLastAttempted', 'SignaturesLastUpdated', 'LastFallbackTime') {
            $v = $p.$n
            if ($v -is [byte[]] -and $v.Length -ge 8) { "$n $([DateTime]::FromFileTime([BitConverter]::ToInt64($v, 0)).ToString('dd/MM HH:mm:ss'))" }
        }
    }
    if ($Intervalo -gt 0) { Set-MpPreference -SignatureUpdateInterval $Intervalo }
    Get-MpPreference | Select-Object SignatureFallbackOrder, SignatureUpdateInterval, SignatureUpdateCatchupInterval, SignatureScheduleDay, RandomizeScheduleTaskTimes, SchedulerRandomizationTime, DisableUpdateOnStartupWithoutEngine | Format-List | Out-String
    Get-Service wuauserv, WaaSMedicSvc, WinDefend | Select-Object Name, StartType, Status | Format-Table | Out-String
    "ligado desde $((Get-CimInstance Win32_OperatingSystem).LastBootUpTime.ToString('dd/MM HH:mm:ss'))"
    $fim = (Get-Date).AddMinutes($Minutos)
    while ((Get-Date) -lt $fim) { "$(Agora) | $((Tentativa) -join ' | ')"; Start-Sleep 300 }
    "$(Agora) | $((Tentativa) -join ' | ')"
    Get-ItemProperty $reg | Format-List | Out-String
    Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-Windows Defender/Operational'; Id = 2000, 2001, 2002, 2003, 2010, 2011, 2012 } -ErrorAction SilentlyContinue | Sort-Object TimeCreated | Select-Object -Last 25 | ForEach-Object { $t = $_.Message -replace '\s+', ' '; "EVENTO $($_.TimeCreated.ToString('dd/MM HH:mm:ss')) | $($_.Id) | $($t.Substring(0, [Math]::Min(420, $t.Length)))" }
    foreach ($l in 'C:\Windows\Temp\MpCmdRun.log', 'C:\Windows\ServiceProfiles\NetworkService\AppData\Local\Temp\MpCmdRun.log', 'C:\Windows\ServiceProfiles\LocalService\AppData\Local\Temp\MpCmdRun.log', 'C:\Windows\System32\config\systemprofile\AppData\Local\Temp\MpCmdRun.log') {
        if (Test-Path $l) { "REGISTRO $l"; Get-Content $l | Select-Object -Last 260 } else { "REGISTRO $l nao existe" }
    }
    Get-ScheduledTask -TaskPath '\Microsoft\Windows\Windows Defender\' | ForEach-Object { $i = $_ | Get-ScheduledTaskInfo; "TAREFA $($_.TaskName) | $($_.State) | ultima $($i.LastRunTime) | resultado $($i.LastTaskResult)" }
    return
}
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
