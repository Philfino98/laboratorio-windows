param(
    [Parameter(Mandatory)][string]$Dll,
    [int]$Segundos = 60,
    [int]$Intervalo = 1,
    [string]$Saida = (Join-Path (Get-Location) 'sensores.csv')
)
$ErrorActionPreference = 'Stop'
$adm = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $adm) { throw 'Abra o PowerShell como administrador: temperatura e energia da CPU dependem disso.' }
$pasta = Split-Path (Resolve-Path $Dll)
[AppDomain]::CurrentDomain.add_AssemblyResolve({ param($o, $e) $n = Join-Path $pasta (($e.Name -split ',')[0] + '.dll'); if (Test-Path $n) { [Reflection.Assembly]::LoadFrom($n) } })
Add-Type -Path (Resolve-Path $Dll)
$pc = New-Object LibreHardwareMonitor.Hardware.Computer
$pc.IsCpuEnabled = $true; $pc.IsGpuEnabled = $true; $pc.IsMemoryEnabled = $true; $pc.IsBatteryEnabled = $true
$pc.Open()
try {
    $fim = (Get-Date).AddSeconds($Segundos)
    $linhas = while ((Get-Date) -lt $fim) {
        $agora = (Get-Date).ToString('s')
        foreach ($h in $pc.Hardware) {
            $h.Update(); foreach ($s in $h.SubHardware) { $s.Update() }
            foreach ($s in $h.Sensors) { if ("$($s.SensorType)" -in 'Temperature', 'Power', 'Clock', 'Load', 'Data', 'Fan', 'Throughput') { [pscustomobject]@{ quando = $agora; peca = $h.Name; tipo = "$($s.SensorType)"; sensor = $s.Name; valor = $s.Value } } }
        }
        Start-Sleep -Seconds $Intervalo
    }
}
finally { $pc.Close() }
$linhas | Export-Csv $Saida -NoTypeInformation -Encoding UTF8
$linhas | Where-Object { $null -ne $_.valor } | Group-Object peca, tipo, sensor | ForEach-Object { $s = $_.Group | Measure-Object valor -Average -Maximum; [pscustomobject]@{ Sensor = $_.Name; Media = [math]::Round($s.Average, 1); Maximo = [math]::Round($s.Maximum, 1) } } | Sort-Object Sensor | Format-Table -AutoSize
