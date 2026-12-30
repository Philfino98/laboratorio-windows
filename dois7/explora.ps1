param([string]$Fase)
$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$sid = (Get-CimInstance Win32_UserAccount -Filter "Name='lab'").SID
$pacotes = 'Clipchamp.Clipchamp', 'MSTeams', 'Microsoft.BingNews', 'Microsoft.BingWeather', 'Microsoft.BingSearch', 'Microsoft.GamingApp', 'Microsoft.GetHelp', 'Microsoft.MicrosoftSolitaireCollection', 'Microsoft.MicrosoftStickyNotes', 'Microsoft.OutlookForWindows', 'Microsoft.PowerAutomateDesktop', 'Microsoft.Todos', 'Microsoft.Windows.DevHome', 'Microsoft.WindowsAlarms', 'Microsoft.WindowsCamera', 'Microsoft.WindowsFeedbackHub', 'Microsoft.WindowsSoundRecorder', 'Microsoft.Xbox.TCUI', 'Microsoft.XboxGamingOverlay', 'Microsoft.XboxSpeechToTextOverlay', 'Microsoft.YourPhone', 'Microsoft.ZuneMusic', 'Microsoft.ZuneVideo', 'MicrosoftCorporationII.QuickAssist', 'MicrosoftWindows.Client.WebExperience', 'Microsoft.WidgetsPlatformRuntime', 'MicrosoftWindows.CrossDevice', 'Microsoft.549981C3F5F10', 'Microsoft.Getstarted', 'Microsoft.Microsoft3DViewer', 'Microsoft.MicrosoftOfficeHub', 'Microsoft.MixedReality.Portal', 'Microsoft.Office.OneNote', 'Microsoft.People', 'Microsoft.SkypeApp', 'Microsoft.Wallet', 'Microsoft.WindowsMaps', 'Microsoft.XboxApp', 'Microsoft.XboxGameOverlay', 'microsoft.windowscommunicationsapps'
function Quem($p) { @($p.PackageUserInformation | ForEach-Object { "$($_.UserSecurityId.Sid)$(if(-not $_.UserSecurityId.Sid){$_.UserSecurityId})=$($_.InstallState)" }) -join ' ' }
function Lista {
    $prov = @(Get-AppxProvisionedPackage -Online)
    foreach ($n in $pacotes) {
        $l = @(Get-AppxPackage -AllUsers $n)
        $q = @($prov | Where-Object DisplayName -eq $n)
        if ($l.Count + $q.Count -eq 0) { continue }
        "$n | provisionado $(@($q | ForEach-Object Version) -join ',') | $(@($l | ForEach-Object { "$($_.Version) $($_.Status) [$(Quem $_)] $(if(Test-Path $_.InstallLocation){'pasta ok'}else{'sem pasta'})" }) -join ' ; ')"
    }
}
function Tamanho([string]$pasta) { [math]::Round((Get-ChildItem -LiteralPath $pasta -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum / 1MB, 1) }
"FASE $Fase $(Get-Date -Format s)"
if ($Fase -eq 'antes') {
    Lista
    $t = 0
    foreach ($n in $pacotes) { foreach ($p in @(Get-AppxPackage -AllUsers $n)) { $m = Tamanho $p.InstallLocation; $t += $m; "TAMANHO | $n | $m MB" } }
    "TAMANHO TOTAL | $t MB"
    'REDE'; Get-NetAdapter | Format-Table Name, InterfaceDescription, ifIndex, PhysicalMediaType, Status, Virtual, HardwareInterface | Out-String -Width 200
    Get-NetAdapterPowerManagement -Name '*' | Format-List | Out-String
    Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}' -ErrorAction SilentlyContinue | ForEach-Object { $q = Get-ItemProperty $_.PSPath; if ($q.DriverDesc) { "$($_.PSChildName) $($q.DriverDesc) PnPCapabilities=$($q.PnPCapabilities) *PM: $(@($q.PSObject.Properties | Where-Object Name -match 'Wake|PM|EEE|Power|Selective' | ForEach-Object { "$($_.Name)=$($_.Value)" }) -join ' ')" } }
    Get-CimInstance -Namespace root\wmi -ClassName MSPower_DeviceEnable -ErrorAction SilentlyContinue | Where-Object InstanceName -match 'VEN_8086|NET|PCI' | ForEach-Object { "MSPower_DeviceEnable $($_.InstanceName) Enable=$($_.Enable) Active=$($_.Active)" }
    'WPBT ' + (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager').DisableWpbtExecution
    'CRYPT ' + ((Get-Service CryptSvc | Select-Object Status, StartType | Out-String) -replace '\s+', ' ')
    'SENSO'; Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy' -ErrorAction SilentlyContinue | Out-String
    & manage-bde.exe -status C: 2>&1 | Out-String
}
if ($Fase -eq 'tirar') {
    foreach ($n in $pacotes) {
        foreach ($p in @(Get-AppxPackage -AllUsers $n)) {
            $t = Get-Date; $e = ''
            try { Remove-AppxPackage -Package $p.PackageFullName -ErrorAction Stop } catch { $e = $_.Exception.Message }
            "TIROU | $n | $([math]::Round(((Get-Date)-$t).TotalSeconds,1)) s | $e"
        }
    }
    Lista
    'no menu Iniciar:'; Get-StartApps | ForEach-Object { "  $($_.Name) | $($_.AppID)" }
}
if ($Fase -eq 'olhar') {
    Lista
    'PROCESSOS ' + (@(Get-Process | Group-Object ProcessName | ForEach-Object { "$($_.Name)x$($_.Count)" }) -join ' ')
    'EVENTOS'; Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-AppXDeploymentServer/Operational'; Level = 1, 2, 3; StartTime = (Get-Date).AddMinutes(-30) } -MaxEvents 15 -ErrorAction SilentlyContinue | ForEach-Object { "$($_.Id) $(($_.Message -replace '\s+',' ').Substring(0,[math]::Min(260,($_.Message -replace '\s+',' ').Length)))" }
}
if ($Fase -eq 'chave') {
    foreach ($n in 'Microsoft.MicrosoftSolitaireCollection', 'Microsoft.WindowsAlarms') { $p = Get-AppxPackage -AllUsers $n | Select-Object -First 1; if ($p) { New-Item "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Appx\AppxAllUserStore\Deprovisioned\$($p.PackageFamilyName)" -Force | Out-Null; "marquei $($p.PackageFamilyName)" } }
    $x = Start-Process "$env:SystemRoot\System32\MSchedExe.exe" 'Start' -PassThru; "manutencao pedida"
    Start-ScheduledTask -TaskPath '\Microsoft\Windows\AppxDeploymentClient\' -TaskName 'Pre-staged app cleanup' -ErrorAction SilentlyContinue
    Start-Sleep 240
    Lista
}
if ($Fase -eq 'voltar') {
    foreach ($n in $pacotes) {
        $l = @(Get-AppxPackage -AllUsers $n | Sort-Object { [version]$_.Version } -Descending)
        if ($l.Count -eq 0) { "VOLTOU | $n | nada guardado"; continue }
        foreach ($p in $l) {
            $t = Get-Date; $e = ''
            try { Add-AppxPackage -DisableDevelopmentMode -Register (Join-Path $p.InstallLocation 'AppxManifest.xml') -ErrorAction Stop } catch { $e = $_.Exception.Message }
            "VOLTOU | $n $($p.Version) | $([math]::Round(((Get-Date)-$t).TotalSeconds,1)) s | $(if(Get-AppxPackage $n){'instalado'}else{'NAO'}) | $e"
            if (Get-AppxPackage $n) { break }
        }
    }
    Lista
}
if ($Fase -eq 'rede') {
    foreach ($a in @(Get-NetAdapter -Physical)) {
        $pm = Get-NetAdapterPowerManagement -Name $a.Name
        "$($a.Name) antes $($pm.AllowComputerToTurnOffDevice)"
        try { Set-NetAdapterPowerManagement -Name $a.Name -AllowComputerToTurnOffDevice Disabled -NoRestart -ErrorAction Stop } catch { "erro $($_.Exception.Message)" }
        "$($a.Name) depois $((Get-NetAdapterPowerManagement -Name $a.Name).AllowComputerToTurnOffDevice)"
    }
    Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}' -ErrorAction SilentlyContinue | ForEach-Object { $q = Get-ItemProperty $_.PSPath; if ($q.DriverDesc -match 'Intel') { "$($_.PSChildName) $($q.DriverDesc) PnPCapabilities=$($q.PnPCapabilities)" } }
}
if ($Fase -eq 'rede2') { Get-NetAdapterPowerManagement -Name '*' | Format-List Name, AllowComputerToTurnOffDevice, SelectiveSuspend, DeviceSleepOnDisconnect | Out-String; Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}' -ErrorAction SilentlyContinue | ForEach-Object { $q = Get-ItemProperty $_.PSPath; if ($q.DriverDesc -match 'Intel') { "$($_.PSChildName) $($q.DriverDesc) PnPCapabilities=$($q.PnPCapabilities)" } } }
if ($Fase -eq 'temas') {
    & sc.exe config Themes start= disabled; & sc.exe stop Themes; & sc.exe config TapiSrv start= disabled; & sc.exe stop TapiSrv
}
if ($Fase -eq 'travou') {
    $src = 'using System; class P { static void Main() { System.Runtime.InteropServices.Marshal.WriteInt32((IntPtr)8, 1); } }'
    Set-Content C:\lab\cai.cs $src; & "$env:SystemRoot\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:exe /out:C:\lab\cai.exe C:\lab\cai.cs
    foreach ($modo in 'normal', 'Disabled', 'Disabled+LoggingDisabled') {
        $k = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting'
        if ($modo -match 'Disabled') { New-Item $k -Force | Out-Null; Set-ItemProperty $k Disabled 1 }
        if ($modo -match 'Logging') { Set-ItemProperty $k LoggingDisabled 1 }
        $i = Get-Date; $p = Start-Process C:\lab\cai.exe -PassThru; Start-Sleep 12; Get-Process cai -ErrorAction SilentlyContinue | Stop-Process -Force
        "WER $modo -> " + (@(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; StartTime = $i; Id = 1000, 1001, 1026 } -ErrorAction SilentlyContinue | ForEach-Object { "$($_.ProviderName) $($_.Id)" }) -join ', ')
    }
    Remove-Item $k -Recurse -Force
}
if ($Fase -eq 'servico') {
    foreach ($s in 'MapsBroker', 'TapiSrv', 'wisvc') {
        & sc.exe config $s start= disabled | Out-Null
        $o = (& sc.exe start $s | Out-String) -replace '\s+', ' '; "sc start $s -> $LASTEXITCODE $o"
        try { Start-Service $s -ErrorAction Stop; "$s LIGOU" } catch { "$s : $($_.Exception.Message)" }
    }
}
"FIM $Fase"
