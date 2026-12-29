#Requires -RunAsAdministrator
param(
    [ValidateSet('E', 'D', 'X')][string]$Perfil = 'E',
    [string]$Windows = 'Windows 11 Enterprise Evaluation',
    [int]$MemoriaGB = 4,
    [int]$Rodadas = 5,
    [switch]$Remover
)
$ErrorActionPreference = 'Stop'
Import-Module AutomatedLab
$nome = 'LabOtimizacao'

if ($Remover) { Import-Lab -Name $nome -NoValidation; Remove-Lab -Name $nome -Confirm:$false; return }

if ((Get-Lab -List) -notcontains $nome) {
    New-LabDefinition -Name $nome -DefaultVirtualizationEngine HyperV
    Set-LabInstallationCredential -Username lab -Password 'Lab-2026!'
    Add-LabVirtualNetworkDefinition -Name $nome -AddressSpace 192.168.77.0/24
    $PSDefaultParameterValues = @{
        'Add-LabMachineDefinition:Network'         = $nome
        'Add-LabMachineDefinition:Memory'          = $MemoriaGB * 1GB
        'Add-LabMachineDefinition:Processors'      = 4
        'Add-LabMachineDefinition:OperatingSystem' = $Windows
    }
    Add-LabMachineDefinition -Name CONTROLE
    Add-LabMachineDefinition -Name TRATADO
    Install-Lab
    Checkpoint-LabVM -All -SnapshotName limpo
}
else { Import-Lab -Name $nome -NoValidation }

Restore-LabVMSnapshot -All -SnapshotName limpo
Start-LabVM -All -Wait
Copy-LabFileItem -Path "$PSScriptRoot\..\..\tratamentos" -ComputerName TRATADO -DestinationFolderPath C:\lab
Invoke-LabCommand -ComputerName TRATADO -ActivityName "Perfil $Perfil" -ScriptBlock { param($p) & C:\lab\tratamentos\perfil.ps1 -Perfil $p } -ArgumentList $Perfil

$medir = {
    $i = Get-CimInstance Win32_OperatingSystem
    $c = (Get-Counter '\Processor(_Total)\% Processor Time' -SampleInterval 1 -MaxSamples 60).CounterSamples.CookedValue | Measure-Object -Average
    [pscustomobject]@{ ram_mb = [math]::Round(($i.TotalVisibleMemorySize - $i.FreePhysicalMemory) / 1KB); processos = @(Get-Process).Count; cpu_pct = [math]::Round($c.Average, 2) }
}
$tudo = foreach ($r in 1..$Rodadas) {
    foreach ($vm in 'CONTROLE', 'TRATADO') {
        Restart-LabVM -ComputerName $vm -Wait
        Start-Sleep -Seconds 300
        Invoke-LabCommand -ComputerName $vm -ActivityName "Medida $r" -ScriptBlock $medir -PassThru | Select-Object @{ n = 'vm'; e = { $vm } }, @{ n = 'rodada'; e = { $r } }, ram_mb, processos, cpu_pct
    }
}
$tudo | Export-Csv "$PSScriptRoot\resultado-$Perfil.csv" -NoTypeInformation -Encoding UTF8
$tudo | Group-Object vm | ForEach-Object { $g = $_; foreach ($m in 'ram_mb', 'processos', 'cpu_pct') { $s = $g.Group | Measure-Object $m -Average -Minimum -Maximum; [pscustomobject]@{ VM = $g.Name; Medida = $m; Media = [math]::Round($s.Average, 2); Minimo = $s.Minimum; Maximo = $s.Maximum } } } | Format-Table
