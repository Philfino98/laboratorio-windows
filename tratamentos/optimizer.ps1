param([int]$Win = 11)
$d = 'C:\trat\projetos\optimizer'
$j = Get-Content "$d\template-windows$Win.json" -Raw | ConvertFrom-Json
$sim = 'EnablePerformanceTweaks', 'DisableNetworkThrottling', 'DisableMediaPlayerSharing', 'DisableErrorReporting', 'DisableHomeGroup', 'DisableSuperfetch', 'DisableTelemetryTasks', 'DisableCompatibilityAssistant', 'DisableHibernation', 'DisableSMB1', 'DisableNTFSTimeStamp', 'DisableFaxService', 'DisableStickyKeys', 'DisableCloudClipboard', 'DisableQuickAccessHistory', 'DisableStartMenuAds', 'DisableMyPeople', 'DisableTelemetryServices', 'DisablePrivacyOptions', 'DisableCortana', 'DisableSensorServices', 'DisableWindowsInk', 'DisableSpellingTyping', 'DisableXboxLive', 'DisableGameBar', 'DisableInsiderService', 'EnableGamingMode', 'DisableWidgets', 'DisableChat', 'DisableStickers', 'DisableEdgeDiscoverBar', 'DisableEdgeTelemetry', 'DisableCoPilotAI', 'DisableNewsInterests', 'RemoveMenusDelay'
foreach ($n in $sim) { if ($j.Tweaks.PSObject.Properties[$n]) { $j.Tweaks.$n = $true; "ligado: $n" } else { "nao existe nesta versao: $n" } }
$c = "$d\lab.json"
[IO.File]::WriteAllText($c, ($j | ConvertTo-Json -Depth 8))
$p = Start-Process "$d\Optimizer.exe" "/config=$c" -PassThru -WorkingDirectory $d
if (-not $p.WaitForExit(1500000)) { 'tempo esgotado'; $p.Kill() }
"optimizer terminou com $($p.ExitCode)"
Get-ChildItem 'C:\ProgramData\Optimizer', $d -Recurse -Include *.log, *.txt -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName; Get-Content $_.FullName -Tail 150 }
