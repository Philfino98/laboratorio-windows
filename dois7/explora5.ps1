param([string]$Fase)
$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
$raizes = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall'
function Copilotos { foreach ($r in $raizes) { foreach ($k in @(Get-ChildItem $r -ErrorAction SilentlyContinue)) { $p = Get-ItemProperty $k.PSPath; if ("$($p.DisplayName) $($p.InstallLocation) $($p.UninstallString)" -match 'Copilot') { [pscustomobject]@{ Chave = $k.Name; Nome = $p.DisplayName; Versao = $p.DisplayVersion; Local = $p.InstallLocation; Tirar = $p.UninstallString; Calado = $p.QuietUninstallString } } } } }
switch ($Fase) {
    'olhar' {
        foreach ($d in 'C:\Program Files (x86)\Microsoft', 'C:\Program Files\Microsoft', "$env:LOCALAPPDATA\Microsoft") { "$d : $(@(Get-ChildItem $d -Directory -ErrorAction SilentlyContinue | Where-Object Name -match 'Copilot|Edge' | ForEach-Object Name) -join ', ')" }
        foreach ($d in 'C:\Program Files (x86)\Microsoft\Copilot', 'C:\Program Files\Microsoft\Copilot', "$env:LOCALAPPDATA\Microsoft\Copilot") { if (Test-Path $d) { "--- $d"; Get-ChildItem $d -Recurse -Depth 3 -ErrorAction SilentlyContinue | Where-Object { $_.PSIsContainer -or $_.Extension -in '.exe', '.msix', '.msixbundle' } | Select-Object -First 60 | ForEach-Object { "$($_.Length) $($_.FullName)" } } }
        '--- desinstalar'; Copilotos | Format-List | Out-String -Width 400
        '--- abre com o Windows'
        foreach ($k in 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce') { $i = Get-Item $k -ErrorAction SilentlyContinue; if ($i) { foreach ($n in $i.GetValueNames()) { "$k | $n = $($i.GetValue($n))" } } }
        '--- active setup'
        foreach ($k in 'HKLM:\SOFTWARE\Microsoft\Active Setup\Installed Components', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Active Setup\Installed Components') { Get-ChildItem $k -ErrorAction SilentlyContinue | ForEach-Object { $p = Get-ItemProperty $_.PSPath; if ("$($p.StubPath)" -match 'Copilot|Edge') { "$($_.PSChildName) | $($p.'(default)') | $($p.StubPath)" } } }
        '--- tarefas'; Get-ScheduledTask | Where-Object { "$($_.TaskName) $($_.Actions.Execute) $($_.Actions.Arguments)" -match 'Copilot|OfficeHub|EdgeUpdate' } | ForEach-Object { "$($_.TaskPath)$($_.TaskName) $($_.State) | $($_.Actions.Execute) $($_.Actions.Arguments)" }
        '--- servicos'; Get-CimInstance Win32_Service | Where-Object { $_.PathName -match 'Copilot|EdgeUpdate' } | ForEach-Object { "$($_.Name) $($_.StartMode) $($_.State) | $($_.PathName)" }
        '--- edgeupdate'; foreach ($k in 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\ClientState', 'HKCU:\Software\Microsoft\EdgeUpdate\Clients') { Get-ChildItem $k -ErrorAction SilentlyContinue | ForEach-Object { $p = Get-ItemProperty $_.PSPath; "$($_.PSChildName) | $($p.name) | $($p.pv) | $($p.UninstallString) $($p.UninstallArguments)" } }
        '--- pacotes'; Get-AppxPackage -AllUsers | Where-Object { $_.Name -match 'Copilot|OfficeHub' } | ForEach-Object { "$($_.PackageFullName) | $($_.InstallLocation) | $(@($_.PackageUserInformation | ForEach-Object { $_.InstallState }) -join ',')" }
        '--- processos'; Get-CimInstance Win32_Process | Where-Object { "$($_.ExecutablePath)" -match 'Copilot|M365' } | ForEach-Object { "$($_.Name) $($_.CommandLine)" } | Select-Object -First 12
        '--- atalhos'; Get-ChildItem 'C:\ProgramData\Microsoft\Windows\Start Menu\Programs', "$env:APPDATA\Microsoft\Windows\Start Menu\Programs", 'C:\Users\Public\Desktop', "$env:USERPROFILE\Desktop" -Recurse -Filter *.lnk -ErrorAction SilentlyContinue | Where-Object Name -match 'Copilot' | ForEach-Object FullName
    }
    'tirar' {
        foreach ($c in @(Copilotos)) {
            "tirando $($c.Nome) | $($c.Tirar)"
            $m = [regex]::Match("$($c.Tirar)", '^\s*"?(?<e>.+?\.exe)"?\s*(?<a>.*)$')
            $a = ($m.Groups['a'].Value + ' --force-uninstall').Trim()
            $t = [Diagnostics.Stopwatch]::StartNew()
            $p = Start-Process $m.Groups['e'].Value $a -PassThru -WindowStyle Hidden
            if (-not $p.WaitForExit(180000)) { 'passou de 180 s'; Stop-Process -Id $p.Id -Force } else { "codigo $($p.ExitCode) em $([int]$t.Elapsed.TotalSeconds) s" }
        }
    }
    'pacote' {
        & "$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe" install --id 9NHT9RB2F4HD --source msstore --accept-package-agreements --accept-source-agreements --silent 2>&1 | Select-Object -Last 3; "codigo $LASTEXITCODE"
        for ($i = 0; $i -lt 30 -and -not (Get-AppxPackage Microsoft.Copilot); $i++) { Start-Sleep 4 }
        "pacote $((Get-AppxPackage Microsoft.Copilot).PackageFullName)"
    }
    'instalar' {
        $w = "$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe"
        if (-not (Test-Path $w)) { 'sem winget'; return }
        & $w upgrade --id Microsoft.AppInstaller --source winget --accept-package-agreements --accept-source-agreements --silent 2>&1 | Select-Object -Last 1; Start-Sleep 20
        & $w install --id XP9CXNGPPJ97XX --source msstore --accept-package-agreements --accept-source-agreements --silent 2>&1 | Select-Object -Last 3; "codigo $LASTEXITCODE"
    }
}
"FIM $Fase"
