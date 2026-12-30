param([string]$Saida, [switch]$Tentar, [switch]$SemApps)
$ErrorActionPreference = 'SilentlyContinue'
$ProgressPreference = 'SilentlyContinue'
$a = [IO.File]::ReadAllText('C:\trat\acoes.json', [Text.Encoding]::UTF8) | ConvertFrom-Json
$sid = (Get-CimInstance Win32_UserAccount -Filter "Name='lab'").SID
$raizes = @{ HKLM = [Microsoft.Win32.Registry]::LocalMachine; HKCU = [Microsoft.Win32.Registry]::Users.OpenSubKey($sid); HKCR = [Microsoft.Win32.Registry]::ClassesRoot }
function Valor([string]$caminho, [string]$nome) {
    $i = $caminho.IndexOf('\')
    $k = $raizes[$caminho.Substring(0, $i)].OpenSubKey($caminho.Substring($i + 1))
    if ($null -eq $k) { return $null }
    $v = $k.GetValue($nome, $null, 'DoNotExpandEnvironmentNames')
    if ($null -eq $v) { $k.Close(); return $null }
    $t = "$($k.GetValueKind($nome))"; $k.Close()
    if ($v -is [byte[]]) { $v = [BitConverter]::ToString($v) }
    elseif ($v -is [int]) { $v = [BitConverter]::ToUInt32([BitConverter]::GetBytes($v), 0) }
    elseif ($v -is [string[]]) { $v = $v -join '|' }
    return "${t}:$v"
}
$o = [ordered]@{ quando = (Get-Date).ToString('s'); ligado = (Get-CimInstance Win32_OperatingSystem).LastBootUpTime.ToString('s') }
$r = [ordered]@{}
foreach ($x in $a.registro) { $r["$($x[0])|$($x[1])"] = Valor $x[0] $x[1] }
$o.registro = $r
$s = [ordered]@{}
$vivos = @{}; Get-CimInstance Win32_Service | ForEach-Object { $vivos[$_.Name] = $_ }
foreach ($n in $a.servicos) {
    $k = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey("SYSTEM\CurrentControlSet\Services\$n")
    if ($null -eq $k) { $s[$n] = $null; continue }
    $d = [ordered]@{ inicio = [int]$k.GetValue('Start'); atraso = [int]$k.GetValue('DelayedAutostart'); estado = "$($vivos[$n].State)"; copias = @($vivos.Keys | Where-Object { $_ -match "^$([regex]::Escape($n))_[0-9a-f]+$" } | ForEach-Object { "$($vivos[$_].State)" }) }
    $k.Close()
    $acl = Get-Acl "HKLM:\SYSTEM\CurrentControlSet\Services\$n"
    $d.acesso = "$($acl.Sddl)"
    if ($Tentar -and $d.inicio -eq 4) {
        & sc.exe start $n | Out-Null; $d.ligar = $LASTEXITCODE
        & sc.exe config $n start= demand | Out-Null; $d.mudar = $LASTEXITCODE
        Start-Sleep -Milliseconds 150; $d.depois = "$((Get-CimInstance Win32_Service -Filter "Name='$n'").State)"
    }
    $s[$n] = $d
}
$o.servicos = $s
$t = [ordered]@{}
$ag = New-Object -ComObject Schedule.Service; $ag.Connect()
foreach ($n in $a.tarefas) {
    $p = $n.Substring(0, $n.LastIndexOf('\')); if (-not $p) { $p = '\' }
    $q = $null
    try { $q = $ag.GetFolder($p).GetTask($n.Substring($n.LastIndexOf('\') + 1)) } catch { }
    if ($null -eq $q) { $t[$n] = $null; continue }
    $t[$n] = [ordered]@{ ligada = [bool]$q.Enabled }
    if ($Tentar -and -not $q.Enabled) { & schtasks.exe /run /tn $n 2>&1 | Out-Null; $t[$n].rodar = $LASTEXITCODE; Start-Sleep -Milliseconds 100; $t[$n].estado = [int]$ag.GetFolder($p).GetTask($n.Substring($n.LastIndexOf('\') + 1)).State }
}
$o.tarefas = $t
if (-not $SemApps) {
    $l = [ordered]@{}; $m = @{}
    foreach ($p in @(Get-AppxPackage -AllUsers)) { if ($a.pacotes -contains $p.Name) { $q = 'guardado'; foreach ($u in $p.PackageUserInformation) { if ("$($u.InstallState)" -eq 'Installed') { $q = 'instalado' } }; if ($m[$p.Name] -ne 'instalado') { $m[$p.Name] = $q } } }
    foreach ($n in $a.pacotes) { $l[$n] = $m[$n] }
    $o.pacotes = $l
}
$e = [ordered]@{}
$e.plano = [regex]::Match((& powercfg.exe /getactivescheme | Out-String), '[0-9a-fA-F-]{36}').Value.ToLower()
$e.planos = @([regex]::Matches((& powercfg.exe /list | Out-String), '[0-9a-fA-F-]{36}') | ForEach-Object { $_.Value.ToLower() } | Sort-Object)
if (-not ('Prova.Energia' -as [type])) { Add-Type -Namespace Prova -Name Energia -MemberDefinition '[DllImport("powrprof.dll")] public static extern uint PowerGetEffectiveOverlayScheme(out Guid g); [DllImport("user32.dll")] public static extern bool SystemParametersInfo(int a, int b, int[] c, int d);' }
$g = [Guid]::Empty; $null = [Prova.Energia]::PowerGetEffectiveOverlayScheme([ref]$g); $e.modo = "$g"
$e.hibernacao = Test-Path -LiteralPath 'C:\hiberfil.sys'
$cs = Get-CimInstance Win32_ComputerSystem
$e.memoria = "automatica=$($cs.AutomaticManagedPagefile) $(@(Get-CimInstance Win32_PageFileSetting | ForEach-Object { "$($_.Name) $($_.InitialSize)-$($_.MaximumSize)" }) -join ',')"
$e.memoria_em_uso = "$(@(Get-CimInstance Win32_PageFileUsage | ForEach-Object { $_.AllocatedBaseSize }) -join ',')"
$e.compressao = [bool](Get-MMAgent).MemoryCompression
$p = Get-MpPreference; $e.vacinas = "$($p.SignatureFallbackOrder) $($p.SignatureUpdateInterval)"
$e.trim = (& fsutil.exe behavior query DisableDeleteNotify | Out-String) -match 'NTFS DisableDeleteNotify = 0|DisableDeleteNotify = 0'
$e.onedrive = @("C:\Users\lab\AppData\Local\Microsoft\OneDrive\OneDrive.exe", 'C:\Program Files\Microsoft OneDrive\OneDrive.exe', 'C:\Program Files (x86)\Microsoft OneDrive\OneDrive.exe' | Where-Object { Test-Path -LiteralPath $_ }).Count -gt 0
$e.atalhos_edge = @('C:\Users\Public\Desktop', 'C:\Users\lab\Desktop', 'C:\ProgramData\Microsoft\Windows\Start Menu\Programs', 'C:\Users\lab\AppData\Roaming\Microsoft\Windows\Start Menu\Programs', 'C:\Users\lab\AppData\Roaming\Microsoft\Internet Explorer\Quick Launch' | Where-Object { Test-Path -LiteralPath (Join-Path $_ 'Microsoft Edge.lnk') })
$e.copilot = Test-Path -LiteralPath 'C:\Program Files (x86)\Microsoft\Copilot\Application\copilotapp.exe'
$e.menu_classico = $null -ne $raizes.HKCU.OpenSubKey('Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32')
$e.links_gamebar = @('ms-gamebar', 'ms-gamebarservices', 'ms-gamingoverlay' | ForEach-Object { $k = $raizes.HKCU.OpenSubKey("Software\Classes\$_\shell\open\command"); if ($k) { "$($k.GetValue(''))" } else { '' } })
$e.placa_rede = @(Get-NetAdapter -Physical | ForEach-Object { "$((Get-NetAdapterPowerManagement -Name $_.Name).AllowComputerToTurnOffDevice)" })
$i = [ordered]@{}
$cv = 'Software\Microsoft\Windows\CurrentVersion'
foreach ($f in @(@('HKCU', "$cv\Run", 'Run'), @('HKLM', "$cv\Run", 'Run'), @('HKLM', 'SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run', 'Run32'))) {
    $k = $raizes[$f[0]].OpenSubKey($f[1]); if (-not $k) { continue }
    $ap = $raizes[$f[0]].OpenSubKey("$cv\Explorer\StartupApproved\$($f[2])")
    foreach ($n in $k.GetValueNames()) { if (-not $n) { continue }; $b = if ($ap) { $ap.GetValue($n) }; $i["$($f[0]) $n"] = if ($b -and ($b[0] -band 1)) { 'nao abre' } else { 'abre' } }
}
foreach ($f in @(@('HKCU', 'C:\Users\lab\AppData\Roaming\Microsoft\Windows\Start Menu\Programs\Startup'), @('HKLM', 'C:\ProgramData\Microsoft\Windows\Start Menu\Programs\StartUp'))) {
    $ap = $raizes[$f[0]].OpenSubKey("$cv\Explorer\StartupApproved\StartupFolder")
    foreach ($q in @(Get-ChildItem -LiteralPath $f[1] -File -Force | Where-Object Name -ne 'desktop.ini')) { $b = if ($ap) { $ap.GetValue($q.Name) }; $i["$($f[0]) pasta $($q.Name)"] = if ($b -and ($b[0] -band 1)) { 'nao abre' } else { 'abre' } }
}
$k = $raizes.HKCU.OpenSubKey('Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\SystemAppData')
foreach ($n in $k.GetSubKeyNames()) { $k2 = $k.OpenSubKey($n); foreach ($m2 in $k2.GetSubKeyNames()) { $k3 = $k2.OpenSubKey($m2); $v = $k3.GetValue('State'); if ($null -ne $v) { $i["loja $n $m2"] = "estado $v" } } }
$e.inicio = $i
$o.especiais = $e
$o.processos = @(Get-Process | Group-Object ProcessName | Sort-Object Name | ForEach-Object { "$($_.Name) $($_.Count)" })
$o.seguranca = [ordered]@{ defender = [bool](Get-MpComputerStatus).RealTimeProtectionEnabled; firewall = "$(@(Get-NetFirewallProfile | ForEach-Object { $_.Enabled }) -join ' ')"; uac = (Valor 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'EnableLUA'); smartscreen = (Valor 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' 'EnableSmartScreen') }
[IO.File]::WriteAllText($Saida, ($o | ConvertTo-Json -Depth 7 -Compress), (New-Object Text.UTF8Encoding $false))
'ok'
