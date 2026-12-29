param([Parameter(Mandatory)][string]$Qual)
function R($k, $n, $t, $v) { if (-not (Test-Path "Registry::$k")) { New-Item "Registry::$k" -Force | Out-Null }; New-ItemProperty "Registry::$k" -Name $n -PropertyType $t -Value $v -Force | Out-Null; "$k : $n = $v" }
$L = 'HKEY_LOCAL_MACHINE'; $U = 'HKEY_CURRENT_USER'
$prio = "$L\SYSTEM\CurrentControlSet\Control\PriorityControl"
$mm = "$L\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile"
switch ($Qual) {
    'svchost' { R "$L\SYSTEM\CurrentControlSet\Control" SvcHostSplitThresholdInKB DWord 0x1000000 }
    'sysmain' { Set-Service SysMain -StartupType Disabled; Stop-Service SysMain -Force; Get-Service SysMain | Select-Object Name, StartType, Status }
    'compressao' { Disable-MMAgent -MemoryCompression; Get-MMAgent }
    'visuais' {
        R "$U\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects" VisualFXSetting DWord 3
        R "$U\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize" EnableTransparency DWord 0
        R "$U\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" TaskbarAnimations DWord 0
        R "$U\Control Panel\Desktop\WindowMetrics" MinAnimate String '0'
        R "$U\Control Panel\Desktop" UserPreferencesMask Binary ([byte[]](0x90, 0x12, 0x03, 0x80, 0x10, 0, 0, 0))
        R "$U\Software\Microsoft\Windows\DWM" EnableAeroPeek DWord 0
        R "$U\Control Panel\Desktop" MenuShowDelay String '0'
    }
    'telemetria' {
        Set-Service DiagTrack -StartupType Disabled; Stop-Service DiagTrack -Force
        Set-Service dmwappushservice -StartupType Disabled
        R "$L\SOFTWARE\Policies\Microsoft\Windows\DataCollection" AllowTelemetry DWord 0
        foreach ($t in '\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser', '\Microsoft\Windows\Application Experience\ProgramDataUpdater', '\Microsoft\Windows\Application Experience\StartupAppTask', '\Microsoft\Windows\Autochk\Proxy', '\Microsoft\Windows\Customer Experience Improvement Program\Consolidator', '\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip', '\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector', '\Microsoft\Windows\Feedback\Siuf\DmClient', '\Microsoft\Windows\Feedback\Siuf\DmClientOnScenarioDownload') { schtasks /change /tn $t /disable }
    }
    'widgets' {
        R "$L\SOFTWARE\Policies\Microsoft\Dsh" AllowNewsAndInterests DWord 0
        R "$L\SOFTWARE\Policies\Microsoft\Edge" StartupBoostEnabled DWord 0
        R "$L\SOFTWARE\Policies\Microsoft\Edge" BackgroundModeEnabled DWord 0
        R "$U\Software\Policies\Microsoft\Windows\Explorer" DisableSearchBoxSuggestions DWord 1
        R "$L\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy" LetAppsRunInBackground DWord 2
        Get-AppxPackage -AllUsers Microsoft.Copilot, MicrosoftWindows.Client.WebExperience | ForEach-Object { $_.Name; Remove-AppxPackage -Package $_.PackageFullName -AllUsers }
    }
    'pesquisa' { Set-Service WSearch -StartupType Disabled; Stop-Service WSearch -Force; Get-Service WSearch | Select-Object Name, StartType, Status }
    'servicosmanuais' {
        $f = (Get-ChildItem C:\trat\projetos\sparkle -Recurse -Filter apply.ps1 | Where-Object { $_.DirectoryName -match 'set-services-to-manual' } | Select-Object -First 1).FullName
        & $f
    }
    'prio2A' { R $prio Win32PrioritySeparation DWord 0x2A }
    'prio26' { R $prio Win32PrioritySeparation DWord 0x26 }
    'prio16' { R $prio Win32PrioritySeparation DWord 0x16 }
    'prio18' { R $prio Win32PrioritySeparation DWord 0x18 }
    'mmcss10' {
        R $mm SystemResponsiveness DWord 10
        R "$mm\Tasks\Games" 'GPU Priority' DWord 8; R "$mm\Tasks\Games" Priority DWord 6; R "$mm\Tasks\Games" 'Scheduling Category' String High; R "$mm\Tasks\Games" 'SFIO Priority' String High
    }
    'mmcss0' { R $mm SystemResponsiveness DWord 0 }
    'relogio' { bcdedit /set disabledynamictick yes; bcdedit /set useplatformtick yes; bcdedit /enum '{current}' }
    'plataforma' { bcdedit /set useplatformclock true; bcdedit /enum '{current}' }
    'timerglobal' { R "$L\SYSTEM\CurrentControlSet\Control\Session Manager\kernel" GlobalTimerResolutionRequests DWord 1 }
    'nagle' {
        Get-ChildItem "Registry::$L\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces" | ForEach-Object { R $_.Name TcpAckFrequency DWord 1; R $_.Name TCPNoDelay DWord 1; R $_.Name TcpDelAckTicks DWord 0 }
    }
    'limiterede' { R $mm NetworkThrottlingIndex DWord ([BitConverter]::ToInt32([byte[]](255, 255, 255, 255), 0)) }
    'autotuning' { netsh int tcp set global autotuninglevel=disabled; netsh int tcp show global }
    'paginacao' {
        $m = "$L\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management"
        R $m DisablePagingExecutive DWord 1; R $m LargeSystemCache DWord 1
    }
    'apps' {
        $a = 'Clipchamp.Clipchamp', 'Microsoft.BingNews', 'Microsoft.BingWeather', 'Microsoft.BingSearch', 'Microsoft.GetHelp', 'Microsoft.Getstarted', 'Microsoft.Microsoft3DViewer', 'Microsoft.MicrosoftOfficeHub', 'Microsoft.MicrosoftSolitaireCollection', 'Microsoft.MixedReality.Portal', 'Microsoft.Office.OneNote', 'Microsoft.OutlookForWindows', 'Microsoft.People', 'Microsoft.PowerAutomateDesktop', 'Microsoft.SkypeApp', 'Microsoft.Todos', 'Microsoft.Windows.DevHome', 'Microsoft.WindowsFeedbackHub', 'Microsoft.WindowsMaps', 'Microsoft.YourPhone', 'Microsoft.ZuneMusic', 'Microsoft.ZuneVideo', 'MicrosoftCorporationII.MicrosoftFamily', 'MicrosoftCorporationII.QuickAssist', 'MSTeams', 'MicrosoftTeams', 'microsoft.windowscommunicationsapps', 'Microsoft.549981C3F5F10', '7EE7776C.LinkedInforWindows', 'Microsoft.Copilot', 'MicrosoftWindows.CrossDevice', 'Microsoft.Wallet', 'Microsoft.Messaging', 'Microsoft.OneConnect', 'Microsoft.Print3D'
        foreach ($n in $a) {
            Get-AppxPackage -AllUsers $n | ForEach-Object { "app $($_.PackageFullName)"; Remove-AppxPackage -Package $_.PackageFullName -AllUsers -ErrorAction Continue }
            Get-AppxProvisionedPackage -Online | Where-Object DisplayName -eq $n | ForEach-Object { "modelo $($_.PackageName)"; Remove-AppxProvisionedPackage -Online -PackageName $_.PackageName | Out-Null }
        }
    }
    default { throw "tratamento desconhecido: $Qual" }
}
