param(
    [int]$Segundos = 30,
    [string[]]$Perfis = @('GeneralProfile', 'CPU', 'GPU'),
    [string]$Saida = (Join-Path (Get-Location) 'rastro.etl')
)
$ErrorActionPreference = 'Stop'
$adm = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $adm) { throw 'Abra o PowerShell como administrador: o WPR grava eventos do sistema.' }
$Perfis = @($Perfis | ForEach-Object { $_ -split ',' })
$wpr = Join-Path $env:SystemRoot 'System32\wpr.exe'
$ini = @(); foreach ($p in $Perfis) { $ini += '-start'; $ini += $p }
& $wpr -status | Out-String | Write-Host
& $wpr @ini -filemode
if ($LASTEXITCODE -ne 0) { throw "O WPR não começou (código $LASTEXITCODE). Se já houver uma gravação, encerre com: wpr -cancel" }
try { Start-Sleep -Seconds $Segundos } finally { & $wpr -stop $Saida 'Laboratorio de otimizacao' }
"{0}: {1:N0} MB" -f $Saida, ((Get-Item $Saida).Length / 1MB)
$xperf = Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\Windows Performance Toolkit\xperf.exe" -ErrorAction SilentlyContinue
if ($xperf) {
    $txt = [IO.Path]::ChangeExtension($Saida, '.dpcisr.txt')
    & $xperf.FullName -i $Saida -o $txt -a dpcisr
    "Interrupções por driver: $txt"
}
else { 'Para abrir o arquivo, instale o Windows Performance Toolkit (faz parte do Windows ADK) e use o Windows Performance Analyzer.' }
