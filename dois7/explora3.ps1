param([string]$Fase)
$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
switch ($Fase) {
    'sozinhos' {
        foreach ($p in @(Get-AppxPackage -AllUsers)) {
            $m = Join-Path "$($p.InstallLocation)" 'AppxManifest.xml'
            try { $t = [IO.File]::ReadAllText($m) } catch { continue }
            if ($t -match '<\w+:AutoUpdate') { "atualiza sozinho: $($p.Name) $($p.Version)" }
        }
        "provisionados: $(@(Get-AppxProvisionedPackage -Online | ForEach-Object DisplayName) -join ', ')"
        "sem provisao: $(@(Get-AppxPackage | Where-Object { -not $_.IsFramework -and -not $_.NonRemovable -and $_.SignatureKind -eq 'Store' } | ForEach-Object Name | Where-Object { $_ -notin @(Get-AppxProvisionedPackage -Online | ForEach-Object DisplayName) }) -join ', ')"
    }
    'winget' {
        $w = "$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe"
        if (-not (Test-Path $w)) { Add-AppxPackage -RegisterByFamilyName -MainPackage 'Microsoft.DesktopAppInstaller_8wekyb3d8bbwe'; Start-Sleep 5 }
        & $w --version
        & $w upgrade --id Microsoft.AppInstaller --source winget --accept-package-agreements --accept-source-agreements --silent 2>&1 | Select-Object -Last 2
        Start-Sleep 20
        & $w --version
        foreach ($c in '9N3RK8ZV2ZR8', '9NTXGKQ8P7N0', '9WZDNCRFHWD2', '9NBLGGH42THS', '9NBLGGH4QGHW', '9WZDNCRFJBH4', 'XP8BT8DW290MPQ', '9NZTWSQNTD0S', '9N95Q1ZZPMH4') { "=== $c"; & $w show --id $c --source msstore --accept-source-agreements --disable-interactivity 2>&1 | Where-Object { "$_".Trim() -and "$_" -notmatch '^\s*[-\\|/]\s*$' } | Select-Object -First 5 }
        '=== busca'; & $w search 'Cross Device Experience Host' --source msstore --accept-source-agreements --disable-interactivity 2>&1 | Select-Object -Last 6
        & $w search 'Widgets Platform Runtime' --source msstore --accept-source-agreements --disable-interactivity 2>&1 | Select-Object -Last 6
        & $w search 'Solitaire' --source msstore --accept-source-agreements --disable-interactivity 2>&1 | Select-Object -Last 12
    }
    'temas' { & sc.exe config Themes start= disabled; & sc.exe stop Themes; "tema agora $((Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes').CurrentTheme)" }
    'tema' { "tema agora $((Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes').CurrentTheme) | claro $((Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize').AppsUseLightTheme) | servico $((Get-Service Themes).Status)" }
    'onenote' {
        $p = Get-AppxPackage -Name Microsoft.Office.OneNote | Select-Object -First 1
        "antes $($p.PackageFullName) | impressao $((Get-Service Spooler).Status)"
        Remove-AppxPackage -Package $p.PackageFullName
        & sc.exe config Spooler start= disabled | Out-Null; Stop-Service Spooler -Force
        $m = Join-Path $p.InstallLocation 'AppxManifest.xml'
        try { Add-AppxPackage -DisableDevelopmentMode -Register $m -ErrorAction Stop; 'registrou sem impressao' } catch { "sem impressao: $("$($_.Exception.Message)" -replace '\s+', ' ')" }
        & sc.exe config Spooler start= auto | Out-Null; Start-Service Spooler
        try { Add-AppxPackage -DisableDevelopmentMode -Register $m -ErrorAction Stop; 'registrou com impressao' } catch { "com impressao: $("$($_.Exception.Message)" -replace '\s+', ' ')" }
        & sc.exe config Spooler start= disabled | Out-Null; Stop-Service Spooler -Force
        "ficou $((Get-AppxPackage -Name Microsoft.Office.OneNote).PackageFullName)"
        & sc.exe config Spooler start= auto | Out-Null; Start-Service Spooler
    }
}
"FIM $Fase"
