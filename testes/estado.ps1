param([string]$Saida)
$ErrorActionPreference = 'SilentlyContinue'
$ProgressPreference = 'SilentlyContinue'
$o = [ordered]@{}
$v = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
$o.versao = "$($v.EditionID) $($v.DisplayVersion) $($v.CurrentBuild).$($v.UBR)"
$o.quando = (Get-Date).ToString('s')
$o.servicos = @(Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Services' | ForEach-Object { $p = Get-ItemProperty $_.PSPath; if ($null -ne $p.Start) { , @($_.PSChildName, [int]$p.Start, [int]$p.DelayedAutostart, [int]$p.Type) } })
$r = @{}; Get-Service | Where-Object Status -eq 'Running' | ForEach-Object { $r[$_.Name] = 1 }
$o.ativos = @($r.Keys | Sort-Object)
$o.tarefas = @(Get-ScheduledTask | ForEach-Object { , @(($_.TaskPath + $_.TaskName), "$($_.State)") })
$o.apps = @(Get-AppxPackage -AllUsers | ForEach-Object { , @($_.Name, "$($_.Version)", [int]$_.IsFramework) })
$o.provisionados = @(Get-AppxProvisionedPackage -Online | ForEach-Object DisplayName)
$o.processos = @(Get-Process | Group-Object ProcessName | ForEach-Object { , @($_.Name, $_.Count) })
$o.mmagent = Get-MMAgent | Select-Object ApplicationLaunchPrefetching, ApplicationPreLaunch, MemoryCompression, OperationAPI, PageCombining, MaxOperationAPIFiles
$o.bcd = (bcdedit /enum '{current}' | Out-String)
$o.plano = (powercfg /getactivescheme | Out-String).Trim()
$o.planos = (powercfg /list | Out-String)
$o.tcp = (netsh int tcp show global | Out-String)
$o.tcp_modelo = (netsh int tcp show supplemental | Out-String)
$o.adaptador = @(Get-NetAdapterAdvancedProperty | ForEach-Object { , @($_.DisplayName, "$($_.DisplayValue)", $_.RegistryKeyword) })
$o.ligacoes = @(Get-NetAdapterBinding | Where-Object Enabled | ForEach-Object ComponentID)
$o.defender = Get-MpComputerStatus | Select-Object AMServiceEnabled, AMRunningMode, RealTimeProtectionEnabled, IsTamperProtected, AntivirusSignatureVersion, AntivirusSignatureLastUpdated, NISEnabled, BehaviorMonitorEnabled
$o.firewall = @(Get-NetFirewallProfile | ForEach-Object { , @($_.Name, "$($_.Enabled)") })
$o.recursos = @(Get-WindowsOptionalFeature -Online | Where-Object State -eq 'Enabled' | ForEach-Object FeatureName)
$o.capacidades = @(Get-WindowsCapability -Online | Where-Object State -eq 'Installed' | ForEach-Object Name)
$o.disco_usado_gb = [math]::Round((Get-PSDrive C).Used / 1GB, 3)
$o.devguard = Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard | Select-Object VirtualizationBasedSecurityStatus, SecurityServicesConfigured, SecurityServicesRunning
$sid = (Get-CimInstance Win32_UserAccount -Filter "Name='lab'").SID
$lista = Get-Content 'C:\trat\bin\chaves.json' -Raw -Encoding UTF8 | ConvertFrom-Json
$raiz = @{ HKLM = [Microsoft.Win32.Registry]::LocalMachine; HKCU = [Microsoft.Win32.Registry]::Users.OpenSubKey($sid); HKU = [Microsoft.Win32.Registry]::Users; HKCR = [Microsoft.Win32.Registry]::ClassesRoot }
$reg = New-Object System.Collections.Generic.List[object]
foreach ($g in $lista) {
    $i = $g.k.IndexOf('\')
    $h = $g.k.Substring(0, $i)
    $k = $null
    try { $k = $raiz[$h].OpenSubKey($g.k.Substring($i + 1)) } catch { }
    if ($null -eq $k) { continue }
    $n = @{}; foreach ($x in $k.GetValueNames()) { $n[$x.ToLower()] = $x }
    $l = New-Object System.Collections.Generic.List[object]
    foreach ($nome in $g.v) {
        $q = if ($nome -eq '(Padrão)') { '' } else { $nome }
        if (-not $n.ContainsKey($q.ToLower())) { continue }
        $d = $k.GetValue($q, $null, 'DoNotExpandEnvironmentNames')
        $t = "$($k.GetValueKind($q))"
        if ($d -is [byte[]]) { $d = ([BitConverter]::ToString($d) -replace '-', '').ToLower(); if ($d.Length -gt 200) { $d = $d.Substring(0, 200) + '…' } }
        elseif ($d -is [string[]]) { $d = $d -join '|' }
        elseif ($d -is [int]) { $d = [BitConverter]::ToUInt32([BitConverter]::GetBytes($d), 0) }
        $l.Add(@($nome, $t, "$d"))
    }
    $reg.Add(@($g.k, $l.ToArray()))
    $k.Close()
}
$o.registro = $reg.ToArray()
$j = $o | ConvertTo-Json -Depth 8 -Compress
[IO.File]::WriteAllText($Saida, $j, [Text.UTF8Encoding]::new($false))
"ok $($reg.Count) chaves"
