param([string]$Acao = 'aplicar')
$ErrorActionPreference = 'Continue'
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding $false
$bat = Join-Path $PSScriptRoot '3-so-jogos.bat'
$servicos = 'SysMain', 'wuauserv', 'WaaSMedicSvc', 'UsoSvc', 'BITS', 'DoSvc', 'DiagTrack', 'Spooler', 'WSearch', 'InventorySvc', 'whesvc', 'WSAIFabricSvc', 'PcaSvc', 'WinDefend', 'mpssvc', 'XblAuthManager', 'GamingServices', 'bthserv'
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
    "defender | ordem $($p.SignatureFallbackOrder) | intervalo $($p.SignatureUpdateInterval)"
}
switch ($Acao) {
    'situacao' { Situacao; return }
    'antigo' {
        New-Item -ItemType Directory -Force 'C:\backup-reg' | Out-Null
        & sc.exe config SysMain start= disabled
        Stop-Service SysMain -Force
        Disable-MMAgent -MemoryCompression
        $k = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey('SYSTEM\CurrentControlSet\Services\SysMain', 'ReadWriteSubTree', 'ChangePermissions, ReadPermissions')
        $a = New-Object System.Security.AccessControl.RegistrySecurity
        $a.SetSecurityDescriptorSddlForm('D:P(A;CI;KR;;;SY)(A;CI;0x60019;;;BA)(A;CI;KR;;;BU)(A;CI;KR;;;AC)(A;CI;KR;;;OW)', 'Access')
        $k.SetAccessControl($a); $k.Close()
        Situacao
        return
    }
}
$env:SOJOGOS_ACAO = $Acao
$t = Get-Date
& cmd.exe /d /c "`"$bat`"" 2>&1 | ForEach-Object { "$_" }
"tempo: $([int]((Get-Date) - $t).TotalSeconds) s"
$r = Get-ChildItem 'C:\backup-so-jogos\relatorio-*.txt' | Where-Object LastWriteTime -ge $t | Sort-Object LastWriteTime | Select-Object -Last 1
if ($r) { Get-Content $r.FullName -Encoding UTF8 | Where-Object { $_ -match 'CONSEGUI|Erro inesperado' } | ForEach-Object { "FALHA $_" } }
elseif ($Acao -ne 'ler') { 'FALHA sem relatorio' }
Situacao
