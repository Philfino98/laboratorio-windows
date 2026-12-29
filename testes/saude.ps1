param([string]$Saida)
$ErrorActionPreference = 'SilentlyContinue'
$ProgressPreference = 'SilentlyContinue'
$o = [ordered]@{}
function T($n, [scriptblock]$b) { $t = Get-Date; try { $r = & $b } catch { $r = "erro: $($_.Exception.Message)" }; $o[$n] = $r; $o["${n}_s"] = [math]::Round(((Get-Date) - $t).TotalSeconds, 1) }
$ligou = (Get-CimInstance Win32_OperatingSystem).LastBootUpTime
T 'internet' { [Net.ServicePointManager]::SecurityProtocol = 'Tls12'; $a = (Invoke-WebRequest 'http://www.msftconnecttest.com/connecttest.txt' -UseBasicParsing -TimeoutSec 30).Content; $b = (Invoke-WebRequest 'https://www.microsoft.com/robots.txt' -UseBasicParsing -TimeoutSec 30).StatusCode; "$a | https $b" }
T 'dns' { @(Resolve-DnsName github.com -Type A | Where-Object IPAddress).Count }
T 'servicos_chave' { $h = [ordered]@{}; foreach ($n in 'WinDefend', 'MDCoreSvc', 'WdNisSvc', 'mpssvc', 'BFE', 'wscsvc', 'SecurityHealthService', 'wuauserv', 'UsoSvc', 'WaaSMedicSvc', 'BITS', 'DoSvc', 'CryptSvc', 'TrustedInstaller', 'AppXSvc', 'ClipSVC', 'InstallService', 'LicenseManager', 'Audiosrv', 'AudioEndpointBuilder', 'Dhcp', 'Dnscache', 'NlaSvc', 'netprofm', 'WlanSvc', 'bthserv', 'Spooler', 'EventLog', 'Schedule', 'Themes', 'WSearch', 'SysMain', 'DiagTrack', 'DPS', 'WdiServiceHost', 'TokenBroker', 'wlidsvc', 'XblAuthManager', 'GamingServices', 'SharedAccess', 'LanmanWorkstation', 'VSS', 'W32Time') { $s = Get-Service $n; if ($s) { $h[$n] = "$($s.StartType)/$($s.Status)" } else { $h[$n] = 'ausente' } }; $h }
T 'automaticos_parados' { @(Get-CimInstance Win32_Service | Where-Object { $_.StartMode -eq 'Auto' -and $_.State -ne 'Running' } | ForEach-Object { "$($_.Name) ($($_.ExitCode))" }) }
T 'defender' { $s = Get-MpComputerStatus; [ordered]@{ servico = $s.AMServiceEnabled; tempo_real = $s.RealTimeProtectionEnabled; tamper = $s.IsTamperProtected; assinatura = "$($s.AntivirusSignatureVersion)"; comportamento = $s.BehaviorMonitorEnabled; rede = $s.NISEnabled } }
T 'defender_atualiza' { $e = (Get-ChildItem 'C:\ProgramData\Microsoft\Windows Defender\Platform\*\MpCmdRun.exe', 'C:\Program Files\Windows Defender\MpCmdRun.exe' | Select-Object -First 1).FullName; if (-not $e) { 'MpCmdRun ausente' } else { $p = Start-Process $e '-SignatureUpdate' -PassThru -WindowStyle Hidden; if ($p.WaitForExit(240000)) { "codigo $($p.ExitCode)" } else { 'tempo esgotado' } } }
T 'defender_bloqueia_teste' { $x = 'X5O!P%@AP[4\PZX54(P^)7CC)7}$' + 'EICAR-STANDARD-' + 'ANTIVIRUS-TEST-FILE!$H+H*'; $f = 'C:\lab\teste_av.com'; try { [IO.File]::WriteAllText($f, $x) } catch { }; Start-Sleep 12; $ok = $true; if (Test-Path $f) { try { $z = [IO.File]::ReadAllText($f); $ok = $false } catch { } }; Remove-Item $f -Force; if ($ok) { 'bloqueou' } else { 'nao bloqueou' } }
T 'firewall' { @(Get-NetFirewallProfile | ForEach-Object { "$($_.Name)=$($_.Enabled)" }) -join ' ' }
T 'windows_update' { $u = New-Object -ComObject Microsoft.Update.Session; $b = $u.CreateUpdateSearcher(); $b.ServerSelection = 2; $r = $b.Search("IsInstalled=0 and IsHidden=0"); "resultado $($r.ResultCode), $($r.Updates.Count) disponiveis: " + ((@($r.Updates) | ForEach-Object { $_.Title }) -join ' ; ') }
T 'windows_update_politicas' { $p = Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; $q = Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; (($p, $q | ForEach-Object { $_.PSObject.Properties | Where-Object Name -notlike 'PS*' | ForEach-Object { "$($_.Name)=$($_.Value)" } }) -join ' ') }
T 'loja' { $a = Get-AppxPackage -AllUsers Microsoft.WindowsStore | Select-Object -First 1; if ($a) { "presente $($a.Version)" } else { 'ausente' } }
T 'winget' { $w = (Get-ChildItem 'C:\Program Files\WindowsApps\Microsoft.DesktopAppInstaller_*_x64__8wekyb3d8bbwe\winget.exe' | Select-Object -Last 1).FullName; if ($w) { 'presente' } else { 'ausente' } }
T 'instalar_msi' { $m = Get-ChildItem 'C:\trat\bin\*.msi' | Select-Object -First 1; $p = Start-Process msiexec.exe "/i `"$($m.FullName)`" /qn /norestart" -PassThru -Wait; $i = Test-Path 'C:\Program Files\7-Zip\7z.exe'; $q = Start-Process msiexec.exe "/x `"$($m.FullName)`" /qn /norestart" -PassThru -Wait; "instalar $($p.ExitCode), arquivo $i, remover $($q.ExitCode)" }
T 'audio' { $d = @(Get-PnpDevice -Class AudioEndpoint -PresentOnly | ForEach-Object { "$($_.FriendlyName)=$($_.Status)" }) -join ' ; '; "$((Get-Service Audiosrv).Status) | $d" }
T 'dispositivos_com_erro' { @(Get-PnpDevice -PresentOnly | Where-Object Status -ne 'OK' | ForEach-Object { "$($_.Class): $($_.FriendlyName) ($($_.Status))" }) }
T 'ponto_restauracao' { @(Get-ComputerRestorePoint).Count }
T 'eventos' { @(Get-WinEvent -FilterHashtable @{ LogName = 'System', 'Application'; Level = 1, 2; StartTime = $ligou } | Group-Object ProviderName, Id | Sort-Object Count -Descending | Select-Object -First 40 | ForEach-Object { , @($_.Name, $_.Count, ("$($_.Group[0].Message)" -replace '\s+', ' ').Substring(0, [math]::Min(220, ("$($_.Group[0].Message)" -replace '\s+', ' ').Length))) }) }
T 'eventos_total' { @(Get-WinEvent -FilterHashtable @{ LogName = 'System', 'Application'; Level = 1, 2; StartTime = $ligou }).Count }
T 'dism' { (dism /online /cleanup-image /scanhealth | Where-Object { $_ -match 'corruption|repairable|Error|completed' }) -join ' ' }
T 'sfc' { $env:SFC = 1; $r = (sfc /verifyonly | Out-String) -replace "`0", ''; (($r -split "`r?`n") | Where-Object { $_ -match 'Windows Resource Protection' }) -join ' ' }
$j = $o | ConvertTo-Json -Depth 6 -Compress
[IO.File]::WriteAllText($Saida, $j, [Text.UTF8Encoding]::new($false))
