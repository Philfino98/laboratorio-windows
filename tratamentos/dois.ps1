param([string]$Acao = 'aplicar')
$ErrorActionPreference = 'Continue'
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding $false
$arquivo = '2-desfazer.bat'
if ($Acao -eq 'aplicar') { $arquivo = '1-aplicar.bat' }
$bat = Join-Path $PSScriptRoot $arquivo
$servicos = 'SysMain', 'Themes', 'TapiSrv', 'wuauserv', 'WaaSMedicSvc', 'UsoSvc', 'BITS', 'DoSvc', 'DiagTrack', 'Spooler', 'WSearch', 'InventorySvc', 'whesvc', 'WSAIFabricSvc', 'PcaSvc', 'WinDefend', 'mpssvc', 'XblAuthManager', 'GamingServices', 'bthserv'
function Situacao {
    foreach ($s in $servicos) {
        $k = "HKLM:\SYSTEM\CurrentControlSet\Services\$s"
        if (-not (Test-Path $k)) { "servico $s | nao existe"; continue }
        $a = Get-Acl $k
        "servico $s | Start $((Get-ItemProperty $k).Start) | $((Get-Service $s -ErrorAction SilentlyContinue).Status) | protegida $($a.AreAccessRulesProtected) | dono $($a.Owner)"
    }
    "compressao de memoria | $((Get-MMAgent).MemoryCompression)"
    $m = Get-MpComputerStatus
    "defender | tempo real $($m.RealTimeProtectionEnabled) | vacina $($m.AntivirusSignatureVersion) de $($m.AntivirusSignatureLastUpdated)"
    $p = Get-MpPreference
    "defender | ordem $($p.SignatureFallbackOrder) | intervalo $($p.SignatureUpdateInterval) | indesejados $($p.PUAProtection)"
    "energia | $((& powercfg.exe /getactivescheme | Out-String).Trim()) | overlay $((Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes').ActiveOverlayAcPowerScheme)"
    "memoria virtual | automatica $((Get-CimInstance Win32_ComputerSystem).AutomaticManagedPagefile) | $(@(Get-CimInstance Win32_PageFileSetting | ForEach-Object { "$($_.Name) $($_.InitialSize)-$($_.MaximumSize)" }) -join ', ') | em uso $(@(Get-CimInstance Win32_PageFileUsage | ForEach-Object { "$($_.Name) $($_.AllocatedBaseSize) MB" }) -join ', ')"
    "widgets | politica $((Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh' -ErrorAction SilentlyContinue).AllowNewsAndInterests) | grupo $(Test-Path "$env:SystemRoot\System32\GroupPolicy\Machine\Registry.pol")"
}
if ($Acao -eq 'situacao') { Situacao; return }
$env:OTIM_ACAO = $Acao
$t = Get-Date
& cmd.exe /d /c "`"$bat`"" 2>&1 | ForEach-Object { "$_" }
"tempo: $([int]((Get-Date) - $t).TotalSeconds) s"
$r = Get-ChildItem 'C:\backup-jogos\relatorio-*.txt' -ErrorAction SilentlyContinue | Where-Object LastWriteTime -ge $t | Sort-Object LastWriteTime | Select-Object -Last 1
if ($r) { Get-Content $r.FullName -Encoding UTF8 | Where-Object { $_ -match 'CONSEGUI|Erro inesperado' } | ForEach-Object { "FALHA $_" } }
elseif ($Acao -ne 'ler') { 'FALHA sem relatorio' }
Situacao
