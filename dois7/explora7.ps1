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
    'conta' { Provisionar; foreach ($p in @(Get-AppxPackage -Name $Pacote)) { try { Remove-AppxPackage -Package $p.PackageFullName -ErrorAction Stop; 'TIREI pela conta' } catch { "ERRO conta: $_" } }; Mostrar }
    'sid' { Provisionar; foreach ($p in @(Get-AppxPackage -AllUsers -Name $Pacote)) { try { Remove-AppxPackage -Package $p.PackageFullName -User $sid -ErrorAction Stop; 'TIREI pelo SID' } catch { "ERRO sid: $_" } }; Mostrar }
    'sidmarca' {
        Provisionar
        foreach ($p in @(Get-AppxPackage -AllUsers -Name $Pacote)) { try { Remove-AppxPackage -Package $p.PackageFullName -User $sid -ErrorAction Stop; 'TIREI pelo SID' } catch { "ERRO sid: $_" }; try { New-Item -Path "$loja\EndOfLife\$sid\$($p.PackageFullName)" -Force -ErrorAction Stop | Out-Null; 'MARQUEI' } catch { "ERRO marca: $_" } }
        Mostrar
    }
    'depois' { foreach ($p in @(Get-AppxPackage -Name $Pacote)) { try { Remove-AppxPackage -Package $p.PackageFullName -ErrorAction Stop; 'TIREI pela conta' } catch { "ERRO conta: $_" } }; Mostrar }
    'eventos' {
        foreach ($log in 'Microsoft-Windows-AppXDeploymentServer/Operational', 'Microsoft-Windows-AppReadiness/Admin', 'Microsoft-Windows-AppReadiness/Operational', 'Microsoft-Windows-AppXDeployment/Operational') {
            "--- $log"
            Get-WinEvent -LogName $log -MaxEvents 4000 -ErrorAction SilentlyContinue | Where-Object { $_.Message -match [regex]::Escape($Pacote) } | Select-Object -First 60 | Sort-Object TimeCreated | ForEach-Object { $m = ($_.Message -replace '\s+', ' '); "$($_.TimeCreated.ToString('HH:mm:ss')) $($_.Id) $($m.Substring(0, [Math]::Min(420, $m.Length)))" }
        }
    }
}
"FIM $Fase $((Get-Date).ToString('HH:mm:ss'))"
