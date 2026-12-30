param([string]$Fase, [string]$Pacote = 'Microsoft.WidgetsPlatformRuntime')
$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
$loja = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Appx\AppxAllUserStore'
$sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
function Mostrar {
    foreach ($p in @(Get-AppxPackage -AllUsers -Name $Pacote)) { "PACOTE $($p.PackageFullName) $($p.Status) [$(@($p.PackageUserInformation | ForEach-Object { "$($_.UserSecurityId.Sid)$($_.UserSecurityId)=$($_.InstallState)" }) -join ',')]" }
    "PROVISIONADO $(@(Get-AppxProvisionedPackage -Online | Where-Object DisplayName -eq $Pacote | ForEach-Object PackageName) -join ',')"
    Get-ChildItem $loja -Recurse -ErrorAction SilentlyContinue | Where-Object { $_.Name -match [regex]::Escape($Pacote) } | ForEach-Object { "CHAVE $($_.Name.Substring($_.Name.IndexOf('AppxAllUserStore') + 17)) : $(@($k = $_; $k.GetValueNames() | ForEach-Object { "$_=$($k.GetValue($_))" }) -join ', ')" }
}
function Provisionar {
    Add-Type -AssemblyName System.Runtime.WindowsRuntime
    [void][Windows.Management.Deployment.PackageManager, Windows.Management.Deployment, ContentType = WindowsRuntime]
    $g = New-Object Windows.Management.Deployment.PackageManager
    $f = (Get-AppxPackage -AllUsers -Name $Pacote | Select-Object -First 1).PackageFamilyName
    $m = [WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperationWithProgress`2' } | Select-Object -First 1
    $t = $m.MakeGenericMethod([Windows.Management.Deployment.DeploymentResult], [Windows.Management.Deployment.DeploymentProgress]).Invoke($null, @($g.ProvisionPackageForAllUsersAsync($f)))
    [void]$t.Wait(120000); "PROVISIONEI $f '$($t.Result.ErrorText)'"
}
switch ($Fase) {
    'mostrar' { Mostrar }
    'inbox' { Get-ChildItem C:\Windows\InboxApps -File -ErrorAction SilentlyContinue | ForEach-Object { "$($_.Length) $($_.Name)" } }
    'semrede' { Get-NetAdapter | Disable-NetAdapter -Confirm:$false; Start-Sleep 4; Get-NetAdapter | ForEach-Object { "$($_.Name) $($_.Status)" } }
    'comrede' { Get-NetAdapter | Enable-NetAdapter -Confirm:$false; Start-Sleep 4; Get-NetAdapter | ForEach-Object { "$($_.Name) $($_.Status)" } }
    'conta' { Provisionar; foreach ($p in @(Get-AppxPackage -Name $Pacote)) { try { Remove-AppxPackage -Package $p.PackageFullName -ErrorAction Stop; 'TIREI pela conta' } catch { "ERRO conta: $_" } }; Mostrar }
    'sid' { Provisionar; foreach ($p in @(Get-AppxPackage -AllUsers -Name $Pacote)) { try { Remove-AppxPackage -Package $p.PackageFullName -User $sid -ErrorAction Stop; 'TIREI pelo SID' } catch { "ERRO sid: $_" } }; Mostrar }
    'sidmarca' {
        Provisionar
        foreach ($p in @(Get-AppxPackage -AllUsers -Name $Pacote)) { try { Remove-AppxPackage -Package $p.PackageFullName -User $sid -ErrorAction Stop; 'TIREI pelo SID' } catch { "ERRO sid: $_" }; try { New-Item -Path "$loja\EndOfLife\$sid\$($p.PackageFullName)" -Force -ErrorAction Stop | Out-Null; 'MARQUEI' } catch { "ERRO marca: $_" } }
        Mostrar
    }
    { $_ -in 'corrida', 'corridamarca' } {
        Stop-Service AppReadiness -Force -ErrorAction SilentlyContinue; & sc.exe config AppReadiness start= disabled
        Provisionar
        foreach ($p in @(Get-AppxPackage -Name $Pacote)) { try { Remove-AppxPackage -Package $p.PackageFullName -ErrorAction Stop; 'TIREI pela conta' } catch { "ERRO conta: $_" } }
        '--- antes da marca'; Mostrar
        if ($Fase -eq 'corridamarca') {
            foreach ($k in @(Get-ChildItem "$loja\Applications" | Where-Object { $_.PSChildName -like "$Pacote*" })) {
                $n = "$loja\$sid\$($k.PSChildName)"
                if (Test-Path $n) { 'ja tinha marca'; continue }
                New-Item -Path $n -Force | Out-Null
                Set-ItemProperty $n Path $k.GetValue('Path'); Set-ItemProperty $n Regions $k.GetValue('Regions')
                New-ItemProperty $n LastReturnValue -PropertyType DWord -Value 0 -Force | Out-Null; New-ItemProperty $n NumberOfAttempts -PropertyType DWord -Value 1 -Force | Out-Null
                'MARQUEI'
            }
        }
        & sc.exe config AppReadiness start= demand
        '--- no fim'; Mostrar
    }
    'tipos' { foreach ($k in @(Get-ChildItem "$loja\$sid" | Select-Object -First 4)) { "$($k.PSChildName): $(@($k.GetValueNames() | ForEach-Object { "$_ $($k.GetValueKind($_)) $($k.GetValue($_))" }) -join ' | ')" } }
    'volta' { foreach ($p in @(Get-AppxPackage -AllUsers -Name $Pacote)) { try { Add-AppxPackage -DisableDevelopmentMode -Register (Join-Path $p.InstallLocation 'AppxManifest.xml') -ErrorAction Stop; 'REGISTREI' } catch { "ERRO volta: $_" } }; Mostrar }
    'depois' { foreach ($p in @(Get-AppxPackage -Name $Pacote)) { try { Remove-AppxPackage -Package $p.PackageFullName -ErrorAction Stop; 'TIREI pela conta' } catch { "ERRO conta: $_" } }; Mostrar }
    'eventos' {
        foreach ($log in 'Microsoft-Windows-AppXDeploymentServer/Operational', 'Microsoft-Windows-AppReadiness/Admin', 'Microsoft-Windows-AppReadiness/Operational', 'Microsoft-Windows-AppXDeployment/Operational') {
            "--- $log"
            Get-WinEvent -LogName $log -MaxEvents 4000 -ErrorAction SilentlyContinue | Where-Object { $_.Message -match [regex]::Escape($Pacote) } | Select-Object -First 60 | Sort-Object TimeCreated | ForEach-Object { $m = ($_.Message -replace '\s+', ' '); "$($_.TimeCreated.ToString('HH:mm:ss')) $($_.Id) $($m.Substring(0, [Math]::Min(420, $m.Length)))" }
        }
    }
}
"FIM $Fase $((Get-Date).ToString('HH:mm:ss'))"
