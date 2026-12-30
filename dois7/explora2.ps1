param([string]$Fase, [string]$Pacote = '', [string]$Modo = 'conta')
$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
function Estado([string]$n) {
    $p = @(Get-AppxPackage -AllUsers -Name $n | ForEach-Object { $q = $_; "$($q.Version) $($q.Status) [$(@($q.PackageUserInformation | ForEach-Object { "$($_.UserSecurityId)".Substring([Math]::Max(0, "$($_.UserSecurityId)".Length - 24)) + '=' + $_.InstallState }) -join ',')]" })
    $v = @(Get-AppxProvisionedPackage -Online | Where-Object DisplayName -eq $n | ForEach-Object Version) -join ','
    "$((Get-Date).ToString('HH:mm:ss')) $n | provisionado $v | $($p -join ' ; ')"
}
function Esperar($op) {
    Add-Type -AssemblyName System.Runtime.WindowsRuntime
    $m = [WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperationWithProgress`2' } | Select-Object -First 1
    $t = $m.MakeGenericMethod([Windows.Management.Deployment.DeploymentResult], [Windows.Management.Deployment.DeploymentProgress]).Invoke($null, @($op))
    try { [void]$t.Wait(120000); $r = $t.Result; "resultado '$($r.ErrorText)' 0x$('{0:X8}' -f $r.ExtendedErrorCode.HResult)" } catch { "erro $($_.Exception.InnerException.Message)" }
}
switch ($Fase) {
    'estado' { foreach ($n in $Pacote -split ',') { Estado $n } }
    'tirar' {
        foreach ($n in $Pacote -split ',') {
            foreach ($p in @(Get-AppxPackage -Name $n)) {
                if ($Modo -eq 'tudo') { Get-AppxProvisionedPackage -Online | Where-Object DisplayName -eq $n | ForEach-Object { try { Remove-AppxProvisionedPackage -Online -PackageName $_.PackageName -ErrorAction Stop | Out-Null; 'desprovisionado' } catch { "desprovisionar: $_" } }; try { Remove-AppxPackage -AllUsers -Package $p.PackageFullName -ErrorAction Stop } catch { "todos: $_" } }
                else { try { Remove-AppxPackage -Package $p.PackageFullName -ErrorAction Stop } catch { "conta: $_" } }
                if ($Modo -eq 'chave') { New-Item -Force "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Appx\AppxAllUserStore\Deprovisioned\$($p.PackageFamilyName)" | Out-Null; 'chave marcada' }
            }
            Estado $n
        }
    }
    'provisionar' {
        [void][Windows.Management.Deployment.PackageManager, Windows.Management.Deployment, ContentType = WindowsRuntime]
        $g = New-Object Windows.Management.Deployment.PackageManager
        foreach ($n in $Pacote -split ',') { $f = (Get-AppxPackage -Name $n | Select-Object -First 1).PackageFamilyName; "familia $f"; Esperar ($g.ProvisionPackageForAllUsersAsync($f)); Estado $n }
    }
    'desprovisionar' {
        [void][Windows.Management.Deployment.PackageManager, Windows.Management.Deployment, ContentType = WindowsRuntime]
        $g = New-Object Windows.Management.Deployment.PackageManager
        foreach ($n in $Pacote -split ',') { $f = (Get-AppxPackage -AllUsers -Name $n | Select-Object -First 1).PackageFamilyName; "familia $f"; Esperar ($g.DeprovisionPackageForAllUsersAsync($f)); Estado $n }
    }
    'voltar' {
        foreach ($n in $Pacote -split ',') {
            foreach ($p in @(Get-AppxPackage -AllUsers -Name $n)) { try { Add-AppxPackage -DisableDevelopmentMode -Register (Join-Path $p.InstallLocation 'AppxManifest.xml') -ErrorAction Stop } catch { "registrar: $_" } }
            Estado $n
        }
    }
    'winget' {
        $w = "$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe"
        & $w --version
        foreach ($c in $Pacote -split ',') { "=== $c"; & $w show --id $c --source msstore --accept-source-agreements --disable-interactivity 2>&1 | Select-Object -First 12 }
    }
    'instalar' {
        $w = "$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe"
        & $w install --id $Pacote --source msstore --accept-package-agreements --accept-source-agreements --silent 2>&1 | Select-Object -Last 4; "codigo $LASTEXITCODE"
    }
    'quem' {
        Get-ChildItem 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Appx\AppxAllUserStore' | ForEach-Object { "$($_.PSChildName): $(@(Get-ChildItem $_.PSPath).Count)" }
        Get-WinEvent -LogName 'Microsoft-Windows-AppXDeploymentServer/Operational' -MaxEvents 400 | Where-Object { $_.Message -match $Pacote -and $_.Id -in 400, 401, 404, 603, 607, 613, 639, 649, 658, 761, 762, 819, 822, 854, 855, 5505 } | Select-Object -First 22 | ForEach-Object { "$($_.TimeCreated.ToString('HH:mm:ss')) $($_.Id) $(($_.Message -replace '\s+', ' ').Substring(0, [Math]::Min(330, ($_.Message -replace '\s+', ' ').Length)))" }
    }
    'agenda' {
        Get-Command *AutoUpdateSettings* | ForEach-Object { "comando $($_.Name)" }
        foreach ($p in @(Get-AppxPackage -AllUsers | Where-Object { -not $_.IsFramework })) { $x = $null; try { $x = Get-AppxPackageAutoUpdateSettings -PackageFamilyName $p.PackageFamilyName -ErrorAction Stop } catch { continue }; if ($x) { "$($p.Name): $(($x | Format-List * | Out-String) -replace '\s+', ' ')" } }
        $k = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Appx'
        Get-ChildItem $k -Recurse -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -match 'MSTeams|AutoUpdate' } | ForEach-Object { "$($_.Name.Substring(66)) : $(@($_.GetValueNames() | ForEach-Object { "$_=$($n = $_; $n)" }) -join ', ')" } | Select-Object -First 40
        $p = Get-AppxPackage -AllUsers -Name MSTeams | Select-Object -First 1
        "pasta $($p.InstallLocation)"; Get-ChildItem $p.InstallLocation -Recurse -File | Sort-Object Length -Descending | Select-Object -First 25 | ForEach-Object { "$($_.Length) $($_.FullName.Substring($p.InstallLocation.Length))" }
        foreach ($f in @(Get-ChildItem $p.InstallLocation -Recurse -File -Include *.json, *.appinstaller, *.xml | Where-Object Length -lt 60000)) { "=== $($f.Name)"; ([IO.File]::ReadAllText($f.FullName) -replace '\s+', ' ').Substring(0, [Math]::Min(2500, ([IO.File]::ReadAllText($f.FullName) -replace '\s+', ' ').Length)) }
        Get-ScheduledTask | Where-Object { "$($_.TaskName) $($_.Actions.Execute) $($_.Actions.Arguments)" -match 'Teams' } | ForEach-Object { "$($_.TaskPath)$($_.TaskName)" }
    }
    'semagenda' { try { Remove-AppxPackageAutoUpdateSettings -PackageFamilyName "${Pacote}_8wekyb3d8bbwe" -ErrorAction Stop; 'tirei a agenda de atualizacao' } catch { "agenda: $_" } }
    'eventos' {
        foreach ($log in 'Microsoft-Windows-AppXDeploymentServer/Operational', 'Microsoft-Windows-AppReadiness/Admin', 'Microsoft-Windows-AppReadiness/Operational', 'Microsoft-Windows-Store/Operational') {
            "--- $log"
            Get-WinEvent -LogName $log -MaxEvents 3000 | Where-Object { $_.Message -match $Pacote } | Select-Object -First 45 | Sort-Object TimeCreated | ForEach-Object { $m = ($_.Message -replace '\s+', ' '); "$($_.TimeCreated.ToString('HH:mm:ss')) $($_.Id) $($m.Substring(0, [Math]::Min(420, $m.Length)))" }
        }
        'chaves:'
        foreach ($k in 'AppxAllUserStore\Applications', 'AppxAllUserStore\InboxApplications', 'AppxAllUserStore\Deprovisioned', 'AppxAllUserStore\EndOfLife', 'AppxAllUserStore\Config', 'AppxAllUserStore\Upgrade', 'AppxAllUserStore\DownlevelGather', 'AppxAllUserStore\Staged') { Get-ChildItem "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Appx\$k" -Recurse -ErrorAction SilentlyContinue | Where-Object PSChildName -match $Pacote | ForEach-Object { "$k\$($_.PSChildName)" } }
        Get-ChildItem 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\Orchestrator' -Recurse -ErrorAction SilentlyContinue | ForEach-Object { "$($_.Name.Substring(57)) : $(@($_.GetValueNames() | Select-Object -First 8 | ForEach-Object { $_ }) -join ', ')" } | Select-Object -First 60
        'tarefas:'; Get-ScheduledTask | Where-Object { "$($_.Actions.Execute) $($_.Actions.Arguments) $($_.TaskName)" -match "$Pacote|OfficeHub|Office|Copilot" } | ForEach-Object { "$($_.TaskPath)$($_.TaskName) | $($_.Actions.Execute) $($_.Actions.Arguments)" }
    }
    'manutencao' { Start-Process rundll32.exe 'advapi32.dll,ProcessIdleTasks' -Wait; & schtasks.exe /run /tn '\Microsoft\Windows\AppxDeploymentClient\Pre-staged app cleanup' 2>&1; & schtasks.exe /run /tn '\Microsoft\Windows\AppxDeploymentClient\UCPD velocity' 2>&1 }
}
"FIM $Fase"
