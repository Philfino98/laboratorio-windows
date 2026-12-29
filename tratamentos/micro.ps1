param([Parameter(Mandatory)][string]$Qual)
$ErrorActionPreference = 'Stop'
function Gravar($k, $n, $t, $v, [switch]$PodeRecusar) {
    try {
        if (-not (Test-Path "Registry::$k")) { New-Item "Registry::$k" -Force | Out-Null }
        New-ItemProperty "Registry::$k" -Name $n -PropertyType $t -Value $v -Force | Out-Null
    } catch { if ($PodeRecusar) { "recusado: $k : $n : $_"; return }; throw }
    $lido = (Get-ItemProperty "Registry::$k" -Name $n).$n
    $igual = if ($t -eq 'DWord') { ([int64]$lido -band 4294967295) -eq ([int64]$v -band 4294967295) } else { (@($lido) -join ',') -eq (@($v) -join ',') }
    if (-not $igual) { throw "$k : $n ficou $lido e era para ser $v" }
    "$k : $n = $lido"
}
function Bcd { $r = & bcdedit.exe $args; if ($LASTEXITCODE) { throw "bcdedit $args : $r" }; $r }
$L = 'HKEY_LOCAL_MACHINE'; $U = 'HKEY_CURRENT_USER'
$prio = "$L\SYSTEM\CurrentControlSet\Control\PriorityControl"
$mm = "$L\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile"
switch ($Qual) {
    'svchost' { Gravar "$L\SYSTEM\CurrentControlSet\Control" SvcHostSplitThresholdInKB DWord 0x1000000 }
    'sysmain' { Set-Service SysMain -StartupType Disabled; Stop-Service SysMain -Force; Get-Service SysMain | Select-Object Name, StartType, Status }
    'compressao' { Disable-MMAgent -MemoryCompression; Get-MMAgent }
    'visuais' {
        Gravar "$U\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects" VisualFXSetting DWord 3
        Gravar "$U\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize" EnableTransparency DWord 0
        Gravar "$U\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" TaskbarAnimations DWord 0
        Gravar "$U\Control Panel\Desktop\WindowMetrics" MinAnimate String '0'
        Gravar "$U\Control Panel\Desktop" UserPreferencesMask Binary ([byte[]](0x90, 0x12, 0x03, 0x80, 0x10, 0, 0, 0))
        Gravar "$U\Software\Microsoft\Windows\DWM" EnableAeroPeek DWord 0
        Gravar "$U\Control Panel\Desktop" MenuShowDelay String '0'
    }
    'telemetria' {
        Set-Service DiagTrack -StartupType Disabled; Stop-Service DiagTrack -Force
        Set-Service dmwappushservice -StartupType Disabled
        Gravar "$L\SOFTWARE\Policies\Microsoft\Windows\DataCollection" AllowTelemetry DWord 0
        foreach ($t in '\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser', '\Microsoft\Windows\Application Experience\ProgramDataUpdater', '\Microsoft\Windows\Application Experience\StartupAppTask', '\Microsoft\Windows\Autochk\Proxy', '\Microsoft\Windows\Customer Experience Improvement Program\Consolidator', '\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip', '\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector', '\Microsoft\Windows\Feedback\Siuf\DmClient', '\Microsoft\Windows\Feedback\Siuf\DmClientOnScenarioDownload') { & cmd.exe /c "schtasks /change /tn `"$t`" /disable 2>&1" }
    }
    'widgets' {
        Gravar "$L\SOFTWARE\Policies\Microsoft\Dsh" AllowNewsAndInterests DWord 0 -PodeRecusar
        Gravar "$L\SOFTWARE\Policies\Microsoft\Edge" StartupBoostEnabled DWord 0
        Gravar "$L\SOFTWARE\Policies\Microsoft\Edge" BackgroundModeEnabled DWord 0
        Gravar "$U\Software\Policies\Microsoft\Windows\Explorer" DisableSearchBoxSuggestions DWord 1
        Gravar "$L\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy" LetAppsRunInBackground DWord 2
        'Microsoft.Copilot', 'MicrosoftWindows.Client.WebExperience' | ForEach-Object { Get-AppxPackage -AllUsers $_ } | ForEach-Object { $_.Name; Remove-AppxPackage -Package $_.PackageFullName -AllUsers }
    }
    'pesquisa' { Set-Service WSearch -StartupType Disabled; Stop-Service WSearch -Force; Get-Service WSearch | Select-Object Name, StartType, Status }
    'servicosmanuais' {
        $ErrorActionPreference = 'Continue'
        $f = (Get-ChildItem C:\trat\projetos\sparkle -Recurse -Filter apply.ps1 | Where-Object { $_.DirectoryName -match 'set-services-to-manual' } | Select-Object -First 1).FullName
        & $f
    }
    'prio2A' { Gravar $prio Win32PrioritySeparation DWord 0x2A }
    'prio26' { Gravar $prio Win32PrioritySeparation DWord 0x26 }
    'prio16' { Gravar $prio Win32PrioritySeparation DWord 0x16 }
    'prio18' { Gravar $prio Win32PrioritySeparation DWord 0x18 }
    'mmcss10' {
        Gravar $mm SystemResponsiveness DWord 10
        Gravar "$mm\Tasks\Games" 'GPU Priority' DWord 8; Gravar "$mm\Tasks\Games" Priority DWord 6; Gravar "$mm\Tasks\Games" 'Scheduling Category' String High; Gravar "$mm\Tasks\Games" 'SFIO Priority' String High
    }
    'mmcss0' { Gravar $mm SystemResponsiveness DWord 0 }
    'relogio' { Bcd /set disabledynamictick yes; Bcd /set useplatformtick yes; Bcd /enum '{current}' }
    'plataforma' { Bcd /set useplatformclock true; Bcd /enum '{current}' }
    'timerglobal' { Gravar "$L\SYSTEM\CurrentControlSet\Control\Session Manager\kernel" GlobalTimerResolutionRequests DWord 1 }
    'nagle' {
        Get-ChildItem "Registry::$L\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces" | ForEach-Object { Gravar $_.Name TcpAckFrequency DWord 1; Gravar $_.Name TCPNoDelay DWord 1; Gravar $_.Name TcpDelAckTicks DWord 0 }
    }
    'limiterede' { Gravar $mm NetworkThrottlingIndex DWord ([BitConverter]::ToInt32([byte[]](255, 255, 255, 255), 0)) }
    'autotuning' { netsh int tcp set global autotuninglevel=disabled; if ($LASTEXITCODE) { throw 'netsh recusou' }; netsh int tcp show global }
    'paginacao' {
        $m = "$L\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management"
        Gravar $m DisablePagingExecutive DWord 1; Gravar $m LargeSystemCache DWord 1
    }
    'apps' {
        $ErrorActionPreference = 'Continue'
        $a = 'Clipchamp.Clipchamp', 'Microsoft.BingNews', 'Microsoft.BingWeather', 'Microsoft.BingSearch', 'Microsoft.GetHelp', 'Microsoft.Getstarted', 'Microsoft.Microsoft3DViewer', 'Microsoft.MicrosoftOfficeHub', 'Microsoft.MicrosoftSolitaireCollection', 'Microsoft.MixedReality.Portal', 'Microsoft.Office.OneNote', 'Microsoft.OutlookForWindows', 'Microsoft.People', 'Microsoft.PowerAutomateDesktop', 'Microsoft.SkypeApp', 'Microsoft.Todos', 'Microsoft.Windows.DevHome', 'Microsoft.WindowsFeedbackHub', 'Microsoft.WindowsMaps', 'Microsoft.YourPhone', 'Microsoft.ZuneMusic', 'Microsoft.ZuneVideo', 'MicrosoftCorporationII.MicrosoftFamily', 'MicrosoftCorporationII.QuickAssist', 'MSTeams', 'MicrosoftTeams', 'microsoft.windowscommunicationsapps', 'Microsoft.549981C3F5F10', '7EE7776C.LinkedInforWindows', 'Microsoft.Copilot', 'MicrosoftWindows.CrossDevice', 'Microsoft.Wallet', 'Microsoft.Messaging', 'Microsoft.OneConnect', 'Microsoft.Print3D'
        foreach ($n in $a) {
            Get-AppxPackage -AllUsers $n | ForEach-Object { "app $($_.PackageFullName)"; Remove-AppxPackage -Package $_.PackageFullName -AllUsers -ErrorAction Continue }
            Get-AppxProvisionedPackage -Online | Where-Object DisplayName -eq $n | ForEach-Object { "modelo $($_.PackageName)"; Remove-AppxProvisionedPackage -Online -PackageName $_.PackageName | Out-Null }
        }
    }
    'politica1' { Gravar "$L\SOFTWARE\Policies\Microsoft\Windows\DataCollection" AllowTelemetry DWord 1 }
    'politica0' { Gravar "$L\SOFTWARE\Policies\Microsoft\Windows\DataCollection" AllowTelemetry DWord 0 }
    'opcional' { Gravar "$L\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection" AllowTelemetry DWord 1 }
    'diagtrack' { Set-Service DiagTrack -StartupType Disabled; Stop-Service DiagTrack -Force; Get-Service DiagTrack | Select-Object Name, StartType, Status }
    'sandbox' { Gravar "$L\SYSTEM\CurrentControlSet\Control\Session Manager\Environment" MP_FORCE_USE_SANDBOX String '1' }
    'redeprotegida' {
        Set-MpPreference -EnableNetworkProtection Enabled
        $x = (Get-MpPreference).EnableNetworkProtection
        if ($x -ne 1) { throw "a proteção de rede ficou em $x" }
        "HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows Defender : EnableNetworkProtection = $x"
    }
    default { throw "tratamento desconhecido: $Qual" }
}
