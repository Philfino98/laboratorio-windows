$ErrorActionPreference = 'Continue'
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding $false
$d = Get-Content (Join-Path $PSScriptRoot 'antigo.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$i = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
$onze = [int]$i.CurrentBuild -ge 22000
$so = 'Windows 10'; if ($onze) { $so = 'Windows 11' }
foreach ($p in 'C:\backup-reg', 'C:\backup-debloat', 'C:\backup-desempenho', 'C:\backup-neutralizar-edge\atalhos', "$env:ProgramData\OtimizacaoGonello") { New-Item -ItemType Directory -Force $p | Out-Null }
function Ler($c, $n) {
    $r = [pscustomobject]@{ Existia = $false; Valor = $null; Tipo = $null }
    if (Test-Path -LiteralPath $c) { $k = Get-Item -LiteralPath $c; if ($k.GetValueNames() -contains $n) { $r.Existia = $true; $r.Valor = $k.GetValue($n, $null, 'DoNotExpandEnvironmentNames'); $r.Tipo = $k.GetValueKind($n).ToString() } }
    $r
}
$fontes = @{ politicas = @{}; registro = @{}; notificacoes = @{}; criptografia = @{} }
$disco = @{}
$n = 0; $falhas = 0
foreach ($v in $d.valores) {
    if (($v.win -eq 'Win11' -and -not $onze) -or ($v.win -eq 'Win10' -and $onze)) { continue }
    $valor = $v.valor
    if ($valor -eq 'versao') { $valor = $so; if ($v.nome -eq 'TargetReleaseVersionInfo') { $valor = [string]$i.DisplayVersion } }
    $a = Ler $v.caminho $v.nome
    if ($v.fonte -eq 'disco') { $id = 'login'; if ($v.nome -like 'Ntfs*') { $id = 'ntfs' }; $disco[$id] = [pscustomobject]@{ ExistiaValor = $a.Existia; Valor = $a.Valor; TipoVal = $a.Tipo } }
    else { $fontes[$v.fonte][$v.caminho + '|' + $v.nome] = [pscustomobject]@{ Caminho = $v.caminho; Nome = $v.nome; Existia = $a.Existia; Valor = $a.Valor; Tipo = $a.Tipo } }
    try {
        if (-not (Test-Path -LiteralPath $v.caminho)) { New-Item -Path $v.caminho -Force -ErrorAction Stop | Out-Null }
        New-ItemProperty -LiteralPath $v.caminho -Name $v.nome -PropertyType $v.tipo -Value $valor -Force -ErrorAction Stop | Out-Null; $n++
    } catch { $falhas++; "nao gravou $($v.nome): $($_.Exception.Message)" }
}
foreach ($f in $fontes.Keys) { $fontes[$f] | Export-Clixml "C:\backup-reg\$f-estado-original.xml" -Depth 6 }
"valores gravados $n, recusados $falhas"
$t = @{}
foreach ($x in $d.tarefas) {
    $s = Get-ScheduledTask -TaskPath $x[0] -TaskName $x[1] -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $s) { continue }
    $t[$x[0] + $x[1]] = [pscustomobject]@{ Pasta = $x[0]; Nome = $x[1]; Estado = [string]$s.State }
    $s | Disable-ScheduledTask | Out-Null
}
$t | Export-Clixml 'C:\backup-reg\tarefas-estado-original.xml' -Depth 6
"tarefas desligadas $($t.Count)"
Disable-MMAgent -MemoryCompression
$sv = @{}
foreach ($nome in $d.servicos) {
    $c = "HKLM:\SYSTEM\CurrentControlSet\Services\$nome"
    if (-not (Test-Path $c)) { continue }
    $p = Get-ItemProperty $c
    $modo = @{ 2 = 'auto'; 3 = 'demand'; 4 = 'disabled' }[[int]$p.Start]
    if ([int]$p.Start -eq 2 -and [int]$p.DelayedAutostart -eq 1) { $modo = 'delayed-auto' }
    $acl = Get-Acl $c
    $sv[$nome] = [pscustomobject]@{ Nome = $nome; Modo = $modo; Sddl = $acl.GetSecurityDescriptorSddlForm('Owner, Access') }
    & sc.exe config $nome start= disabled | Out-Null
    if ([int](Get-ItemProperty $c).Start -ne 4) { try { Set-ItemProperty $c Start 4 -ErrorAction Stop } catch { "nao desligou $nome" } }
    Stop-Service $nome -Force -ErrorAction SilentlyContinue
    try {
        $k = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey("SYSTEM\CurrentControlSet\Services\$nome", 'ReadWriteSubTree', 'ChangePermissions, ReadPermissions')
        $a = New-Object System.Security.AccessControl.RegistrySecurity
        $a.SetSecurityDescriptorSddlForm('D:P(A;CI;KR;;;SY)(A;CI;0x60019;;;BA)(A;CI;KR;;;BU)(A;CI;KR;;;AC)(A;CI;KR;;;OW)', 'Access')
        $k.SetAccessControl($a); $k.Close()
    } catch { "nao travou ${nome}: $($_.Exception.Message)" }
}
$sv | Export-Clixml 'C:\backup-reg\servicos-estado-original.xml' -Depth 6
"servicos desligados $($sv.Count)"
$v = Ler 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' 'HibernateEnabled'
$disco['hibernacao'] = [pscustomobject]@{ EstavaLigada = (-not $v.Existia -or [int]$v.Valor -ne 0) }
& powercfg.exe /hibernate off
$disco | Export-Clixml 'C:\backup-desempenho\desempenho-estado.xml' -Depth 6
$apps = @{}
foreach ($x in @(@('todos', 'Microsoft.Todos'), @('feedback', 'Microsoft.WindowsFeedbackHub'), @('clipchamp', 'Clipchamp.Clipchamp'))) {
    $ps = @(Get-AppxPackage -AllUsers -Name $x[1]); $pr = @(Get-AppxProvisionedPackage -Online | Where-Object DisplayName -eq $x[1])
    if ($ps.Count + $pr.Count -eq 0) { continue }
    $l = New-Object System.Collections.ArrayList; foreach ($p in $ps) { if (@($l) -notcontains $p.PackageFamilyName) { [void]$l.Add($p.PackageFamilyName) } }
    foreach ($p in $pr) { Remove-AppxProvisionedPackage -Online -PackageName $p.PackageName | Out-Null; if ($l.Count -eq 0) { [void]$l.Add($p.DisplayName + '_' + ($p.PackageName -split '_')[-1]) } }
    foreach ($p in $ps) { Remove-AppxPackage -Package $p.PackageFullName -AllUsers -ErrorAction SilentlyContinue }
    $apps[$x[0]] = $l
}
$apps | Export-Clixml 'C:\backup-debloat\debloat-apps-estado.xml' -Depth 6
"aplicativos removidos $($apps.Count)"
$at = New-Object System.Collections.ArrayList; $n = 0
foreach ($base in "$env:PUBLIC\Desktop", "$env:USERPROFILE\Desktop", "$env:ProgramData\Microsoft\Windows\Start Menu\Programs") {
    $l = Join-Path $base 'Microsoft Edge.lnk'
    if (Test-Path $l) { $n++; $b = "C:\backup-neutralizar-edge\atalhos\${n}_Microsoft Edge.lnk"; Move-Item $l $b -Force; [void]$at.Add([pscustomobject]@{ Orig = $l; Bak = $b }) }
}
$ini = New-Object System.Collections.ArrayList
$k = Get-Item 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
foreach ($x in @($k.GetValueNames() | Where-Object { $_ -like 'MicrosoftEdgeAutoLaunch*' })) { [void]$ini.Add([pscustomobject]@{ Nome = $x; Valor = [string]$k.GetValue($x); Tipo = $k.GetValueKind($x).ToString() }); Remove-ItemProperty $k.PSPath $x }
@{ atalhos = $at; autoinicio = $ini } | Export-Clixml 'C:\backup-neutralizar-edge\neutralizar-estado.xml' -Depth 6
"atalhos do Edge guardados $($at.Count), inicio automatico $($ini.Count)"
$plano = [regex]::Match((& powercfg.exe /getactivescheme | Out-String), '[0-9a-fA-F-]{36}').Value.ToLower()
$ov = [string](Ler 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes' 'ActiveOverlayAcPowerScheme').Valor
$criado = $false
& powercfg.exe /duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61 $d.guid | Out-Null
& powercfg.exe /setactive $d.guid
if ((& powercfg.exe /getactivescheme | Out-String) -match $d.guid) { $criado = $true }
$cs = Get-CimInstance Win32_ComputerSystem
$pf = [pscustomobject]@{ Automatic = [bool]$cs.AutomaticManagedPagefile; Files = @(Get-CimInstance Win32_PageFileSetting | ForEach-Object { [pscustomobject]@{ Name = $_.Name; Initial = $_.InitialSize; Maximum = $_.MaximumSize } }) }
$reg = @(foreach ($x in @(@('HKCU:\Control Panel\Mouse', 'MouseSpeed', '0', 'String'), @('HKCU:\Control Panel\Mouse', 'MouseThreshold1', '0', 'String'), @('HKCU:\Control Panel\Mouse', 'MouseThreshold2', '0', 'String'), @('HKCU:\Software\Microsoft\Windows\DWM', 'EnableAeroPeek', 0, 'DWord'), @('HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers', 'HwSchMode', 2, 'DWord'))) {
    $a = Ler $x[0] $x[1]; New-ItemProperty -LiteralPath $x[0] -Name $x[1] -PropertyType $x[3] -Value $x[2] -Force | Out-Null
    [pscustomobject]@{ Path = $x[0]; Name = $x[1]; Exists = $a.Existia; Value = $a.Valor; Kind = $a.Tipo }
})
if ((Get-PSDrive C).Free -ge 34GB) {
    Set-CimInstance -InputObject $cs -Property @{ AutomaticManagedPagefile = $false }
    $p = Get-CimInstance Win32_PageFileSetting | Where-Object Name -like 'C:*' | Select-Object -First 1
    if (-not $p) { $p = New-CimInstance -ClassName Win32_PageFileSetting -Property @{ Name = 'C:\pagefile.sys' } }
    Set-CimInstance -InputObject $p -Property @{ InitialSize = [uint32]16384; MaximumSize = [uint32]32768 }
}
[pscustomobject]@{ Created = (Get-Date).ToString('s'); Registry = $reg; Pagefile = $pf; PowerScheme = $plano; PowerOverlay = $ov; DefragEnabled = $true; DesempenhoMaximoCriado = $criado } | ConvertTo-Json -Depth 6 | Set-Content "$env:ProgramData\OtimizacaoGonello\backup.json" -Encoding UTF8
@{} | Export-Clixml 'C:\backup-reg\servicos-liberados.xml'
@{ 'reg:historico_pesquisa' = [pscustomobject]@{ Id = 'reg:historico_pesquisa'; Nome = 'Historico da pesquisa'; Quando = '01/12/2026 10:00' }; 'reg:p_contatos' = [pscustomobject]@{ Id = 'reg:p_contatos'; Nome = 'Contatos'; Quando = '01/12/2026 10:00' } } | Export-Clixml 'C:\backup-reg\itens-reativados.xml'
"plano ativo antes $plano, criado $criado, memoria virtual automatica antes $($pf.Automatic)"
"estado do arquivo antigo simulado"
