param([string]$Saida)
$ErrorActionPreference = 'SilentlyContinue'
$ProgressPreference = 'SilentlyContinue'
$o = [ordered]@{}
$so = Get-CimInstance Win32_OperatingSystem
$o.memoria_em_uso_mb = [math]::Round(($so.TotalVisibleMemorySize - $so.FreePhysicalMemory) / 1024)
$o.processos = @(Get-Process).Count
$o.servicos_rodando = @(Get-Service | Where-Object Status -eq 'Running').Count
$o.fundo = [ordered]@{}
foreach ($n in 'Widgets', 'WidgetService', 'WidgetBoard', 'msedgewebview2', 'msedge', 'MicrosoftEdgeUpdate', 'OneDrive', 'PhoneExperienceHost', 'YourPhone', 'CrossDeviceService', 'CrossDeviceResume', 'SearchIndexer', 'SearchHost', 'SearchApp', 'spoolsv', 'GameBar', 'GameBarPresenceWriter', 'GameBarFTServer', 'XboxPcApp', 'ms-teams', 'Cortana', 'StartMenuExperienceHost', 'M365Copilot', 'Copilot', 'WebViewHost', 'compattelrunner', 'whesvc', 'WorkloadsSessionHost') { $c = @(Get-Process $n).Count; if ($c) { $o.fundo[$n] = $c } }
try {
    [void][Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime]
    [void][Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime]
    $n = [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier('{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}\WindowsPowerShell\v1.0\powershell.exe')
    $o.avisos_na_tela = "$($n.Setting)"
} catch { $o.avisos_na_tela = "erro $($_.Exception.Message)" }
Add-Type -AssemblyName System.Device
$g = New-Object System.Device.Location.GeoCoordinateWatcher; [void]$g.TryStart($false, [TimeSpan]::FromSeconds(4)); $o.localizacao = "$($g.Permission) $($g.Status)"
try { $o.impressoras = @(Get-Printer -ErrorAction Stop).Count } catch { $o.impressoras = "erro: $($_.Exception.Message)" }
$o.hibernar = (((& powercfg.exe /a | Out-String) -split 'not available')[0] -match '(?m)^\s+Hibernate')
try { $u = New-Object -ComObject Microsoft.Update.Session; $b = $u.CreateUpdateSearcher(); $b.ServerSelection = 2; $r = $b.Search('IsInstalled=0 and IsHidden=0'); $o.windows_update = "achou $($r.Updates.Count)" } catch { $o.windows_update = "bloqueado 0x$('{0:X8}' -f $_.Exception.InnerException.HResult) 0x$('{0:X8}' -f $_.Exception.HResult)" }
Get-Process msedge | Stop-Process -Force; Start-Sleep 2
Start-Process msedge.exe '--no-first-run --new-window about:blank'; Start-Sleep 14
$o.edge_aberto = @(Get-Process msedge).Count
Get-Process msedge | Where-Object { $_.MainWindowHandle -ne 0 } | ForEach-Object { [void]$_.CloseMainWindow() }
Start-Sleep 25
$o.edge_depois_de_fechar = @(Get-Process msedge).Count
$o.no_menu_iniciar = @(Get-StartApps | Sort-Object Name | ForEach-Object Name | Select-Object -Unique)
$o.explorador = [ordered]@{ extensoes = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced').HideFileExt }
[IO.File]::WriteAllText($Saida, ($o | ConvertTo-Json -Depth 5), (New-Object Text.UTF8Encoding $false))
