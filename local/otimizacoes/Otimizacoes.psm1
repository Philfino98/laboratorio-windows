Set-StrictMode -Version 2

$script:Protegidos = @(
    @{ motivo = 'Microsoft Defender'; padrao = '(?i)(windows defender.*(disable|submitsamples).*/d\s+"?[12]|sc\s+(config|delete)\s+"?(WinDefend|WdNisSvc|WdFilter|WdBoot|WdNisDrv|Sense|SecurityHealthService|wscsvc|MDCoreSvc)"?.*(disabled|delete|demand)|Set-MpPreference\s+.*-Disable\w+\s+(\$true|1)|Add-MpPreference\s+.*Exclusion)' }
    @{ motivo = 'Firewall do Windows'; padrao = '(?i)(netsh\s+(advfirewall|firewall)\s+.*(state\s+off|disable)|Set-NetFirewallProfile\s+.*-Enabled\s+(False|\$false)|sc\s+config\s+"?(MpsSvc|BFE)"?.*disabled)' }
    @{ motivo = 'Windows Update'; padrao = '(?i)(sc\s+(config|delete)\s+"?(wuauserv|UsoSvc|WaaSMedicSvc|BITS|cryptsvc|TrustedInstaller)"?.*disabled|"NoAutoUpdate".*/d\s+1|DisableWindowsUpdateAccess.*/d\s+1)' }
    @{ motivo = 'UAC'; padrao = '(?i)("EnableLUA".*/d\s+0|"ConsentPromptBehaviorAdmin".*/d\s+0)' }
    @{ motivo = 'SmartScreen'; padrao = '(?i)(SmartScreenEnabled.*(Off)|"EnableSmartScreen".*/d\s+0)' }
    @{ motivo = 'Secure Boot, TPM ou assinatura de drivers'; padrao = '(?i)(bcdedit.*(testsigning\s+on|nointegritychecks\s+on|loadoptions\s+DISABLE)|Clear-Tpm|Disable-TpmAutoProvisioning|\\SecureBoot\\)' }
    @{ motivo = 'Proteções da CPU'; padrao = '(?i)FeatureSettingsOverride' }
    @{ motivo = 'serviço essencial do sistema'; padrao = '(?i)sc\s+(config|delete)\s+"?(RpcSs|RpcEptMapper|DcomLaunch|SamSs|LSM|EventLog|PlugPlay|Power|ProfSvc|Schedule|SystemEventsBroker|Winmgmt|gpsvc|CoreMessagingRegistrar|BrokerInfrastructure|UserManager|StateRepository|AppXSvc|ClipSVC|Audiosrv|AudioEndpointBuilder|nsi|Dhcp|Dnscache)"?.*disabled' }
)

function Get-Biblioteca {
    param([string]$Caminho = (Join-Path $PSScriptRoot '..\..\biblioteca\biblioteca.json'))
    [IO.File]::ReadAllText((Resolve-Path $Caminho).Path, [Text.Encoding]::UTF8) | ConvertFrom-Json
}

function Get-Campo($Objeto, [string]$Nome) {
    if ($Objeto.PSObject.Properties.Name -contains $Nome) { return @($Objeto.$Nome | Where-Object { $null -ne $_ }) }
    return @()
}

function Test-ComandoSeguro {
    param([Parameter(Mandatory)][string]$Comando)
    foreach ($p in $script:Protegidos) {
        if ($Comando -match $p.padrao) { return [pscustomobject]@{ Seguro = $false; Motivo = $p.motivo } }
    }
    [pscustomobject]@{ Seguro = $true; Motivo = '' }
}

function Invoke-Externo {
    param([Parameter(Mandatory)][string]$Linha)
    if ($Linha -match '^(reg|sc) (.+)$') { $arq = "$env:SystemRoot\System32\$($Matches[1]).exe"; $arg = $Matches[2] }
    else { $arq = "$env:SystemRoot\System32\cmd.exe"; $arg = "/d /c $Linha" }
    $i = New-Object System.Diagnostics.ProcessStartInfo $arq, $arg
    $i.UseShellExecute = $false; $i.CreateNoWindow = $true; $i.RedirectStandardOutput = $true; $i.RedirectStandardError = $true
    $p = [System.Diagnostics.Process]::Start($i)
    $erro = $p.StandardError.ReadToEndAsync()
    $saida = $p.StandardOutput.ReadToEnd()
    $p.WaitForExit()
    [pscustomobject]@{ Codigo = $p.ExitCode; Saida = ($saida + $erro.Result).Trim() }
}

function ConvertFrom-Comando {
    param([Parameter(Mandatory)][string]$Comando)
    if ($Comando -match '^reg add "(?<k>[^"]+)" /v "(?<v>[^"]+)" /t (?<t>\w+) /d (?<d>.+?) /f$') {
        return [pscustomobject]@{ Tipo = 'registro'; Chave = $Matches.k; Valor = $Matches.v; TipoValor = $Matches.t; Dado = $Matches.d.Trim('"') }
    }
    if ($Comando -match '^sc config "(?<s>[^"]+)" start= (?<m>[\w-]+)$') {
        return [pscustomobject]@{ Tipo = 'servico'; Chave = $Matches.s; Valor = 'Start'; TipoValor = ''; Dado = $Matches.m }
    }
    [pscustomobject]@{ Tipo = 'outro'; Chave = $Comando; Valor = ''; TipoValor = ''; Dado = '' }
}

function Get-EstadoItem {
    param([Parameter(Mandatory)]$Item)
    if ($Item.Tipo -eq 'registro') {
        $p = 'Registry::' + ($Item.Chave -replace '^HKLM\\', 'HKEY_LOCAL_MACHINE\' -replace '^HKCU\\', 'HKEY_CURRENT_USER\' -replace '^HKCR\\', 'HKEY_CLASSES_ROOT\')
        $k = Get-Item -LiteralPath $p -ErrorAction SilentlyContinue
        if (-not $k -or $k.GetValueNames() -notcontains $Item.Valor) { return [pscustomobject]@{ Existe = $false; Dado = $null; TipoValor = $null } }
        return [pscustomobject]@{ Existe = $true; Dado = $k.GetValue($Item.Valor, $null, 'DoNotExpandEnvironmentNames'); TipoValor = "$($k.GetValueKind($Item.Valor))" }
    }
    if ($Item.Tipo -eq 'servico') {
        $k = Get-Item -LiteralPath "Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Services\$($Item.Chave)" -ErrorAction SilentlyContinue
        if (-not $k) { return [pscustomobject]@{ Existe = $false; Dado = $null; TipoValor = $null } }
        $s = $k.GetValue('Start'); $a = $k.GetValue('DelayedAutostart')
        $modo = switch ($s) { 0 { 'boot' } 1 { 'system' } 2 { if ($a -eq 1) { 'delayed-auto' } else { 'auto' } } 3 { 'demand' } 4 { 'disabled' } }
        return [pscustomobject]@{ Existe = $true; Dado = $modo; TipoValor = '' }
    }
    [pscustomobject]@{ Existe = $null; Dado = $null; TipoValor = $null }
}

function Get-ComandoVolta {
    param([Parameter(Mandatory)]$Item, [Parameter(Mandatory)]$Estado)
    if ($Item.Tipo -eq 'servico') {
        if (-not $Estado.Existe) { return $null }
        return 'sc config "{0}" start= {1}' -f $Item.Chave, $Estado.Dado
    }
    if ($Item.Tipo -eq 'registro') {
        if (-not $Estado.Existe) { return 'reg delete "{0}" /v "{1}" /f' -f $Item.Chave, $Item.Valor }
        $t = switch ($Estado.TipoValor) { 'DWord' { 'REG_DWORD' } 'QWord' { 'REG_QWORD' } 'String' { 'REG_SZ' } 'ExpandString' { 'REG_EXPAND_SZ' } 'MultiString' { 'REG_MULTI_SZ' } 'Binary' { 'REG_BINARY' } default { 'REG_SZ' } }
        $d = switch ($t) { 'REG_BINARY' { (@($Estado.Dado) | ForEach-Object { '{0:X2}' -f $_ }) -join '' } 'REG_MULTI_SZ' { '"' + (@($Estado.Dado) -join '\0') + '"' } 'REG_DWORD' { "$([int64]$Estado.Dado -band 4294967295)" } 'REG_QWORD' { "$($Estado.Dado)" } default { '"' + $Estado.Dado + '"' } }
        return 'reg add "{0}" /v "{1}" /t {2} /d {3} /f' -f $Item.Chave, $Item.Valor, $t, $d
    }
    $null
}

function Set-Ajuste {
    param(
        [Parameter(Mandatory)]$Ajuste,
        [Parameter(Mandatory)][string]$PastaEstado,
        [switch]$Confirmar
    )
    if ($Ajuste.cls -eq 'E') { throw "$($Ajuste.id) está na lista de não recomendadas e não pode ser aplicada." }
    $linhas = Get-Campo $Ajuste 'aplicar'
    foreach ($l in $linhas + (Get-Campo $Ajuste 'ps')) {
        $t = Test-ComandoSeguro $l
        if (-not $t.Seguro) { throw "$($Ajuste.id) recusada: mexe em $($t.Motivo)." }
    }
    if (-not $linhas.Count) { throw "$($Ajuste.id) é um passo manual." }
    if (-not $Confirmar) { return [pscustomobject]@{ Id = $Ajuste.id; Aplicado = $false; Comandos = $linhas; Motivo = 'simulação' } }
    $estado = @(foreach ($l in $linhas) { $i = ConvertFrom-Comando $l; if ($i.Tipo -ne 'outro') { [pscustomobject]@{ Item = $i; Estado = (Get-EstadoItem $i) } } })
    New-Item -ItemType Directory -Force $PastaEstado | Out-Null
    $arq = Join-Path $PastaEstado "$($Ajuste.id).json"
    if (-not (Test-Path $arq)) { [IO.File]::WriteAllText($arq, (ConvertTo-Json -InputObject @($estado) -Depth 6), (New-Object Text.UTF8Encoding($false))) }
    $feitos = 0
    foreach ($l in $linhas) {
        $r = Invoke-Externo $l
        if ($r.Codigo -ne 0 -and $l -notmatch '^sc (stop|start) ') {
            Restore-Ajuste -Ajuste $Ajuste -PastaEstado $PastaEstado -Confirmar | Out-Null
            throw "$($Ajuste.id): '$l' falhou ($($r.Codigo)) e o estado anterior foi restaurado."
        }
        $feitos++
    }
    [pscustomobject]@{ Id = $Ajuste.id; Aplicado = $true; Comandos = $linhas; Motivo = "$feitos comandos" }
}

function Restore-Ajuste {
    param(
        [Parameter(Mandatory)]$Ajuste,
        [Parameter(Mandatory)][string]$PastaEstado,
        [switch]$Confirmar
    )
    $arq = Join-Path $PastaEstado "$($Ajuste.id).json"
    $linhas = @()
    if (Test-Path $arq) {
        $lido = [IO.File]::ReadAllText($arq, [Text.Encoding]::UTF8) | ConvertFrom-Json
        $linhas = @(foreach ($x in @($lido)) { Get-ComandoVolta -Item $x.Item -Estado $x.Estado } ) | Where-Object { $_ }
        $linhas = @($linhas) + @(Get-Campo $Ajuste 'desfazer' | Where-Object { (ConvertFrom-Comando $_).Tipo -eq 'outro' -and $_ -notmatch '^reg delete' })
    }
    else { $linhas = Get-Campo $Ajuste 'desfazer' }
    if (-not $Confirmar) { return [pscustomobject]@{ Id = $Ajuste.id; Restaurado = $false; Comandos = $linhas } }
    foreach ($l in $linhas) { Invoke-Externo $l | Out-Null }
    if (Test-Path $arq) { Remove-Item $arq -Force }
    [pscustomobject]@{ Id = $Ajuste.id; Restaurado = $true; Comandos = $linhas }
}

Export-ModuleMember -Function Get-Biblioteca, Get-Campo, Test-ComandoSeguro, Invoke-Externo, ConvertFrom-Comando, Get-EstadoItem, Get-ComandoVolta, Set-Ajuste, Restore-Ajuste
