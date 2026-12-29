param([string]$Saida)
$ErrorActionPreference = 'SilentlyContinue'
$o = New-Object System.Collections.Generic.List[object]
foreach ($i in 1..4) {
    Get-Process WinStore.App | Stop-Process -Force; Start-Sleep 3
    $t = [Diagnostics.Stopwatch]::StartNew()
    Start-Process 'ms-windows-store:'
    $j = $null
    while ($t.Elapsed.TotalSeconds -lt 90 -and -not $j) { Start-Sleep -Milliseconds 100; $j = Get-Process WinStore.App | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1 }
    $s = $t.Elapsed.TotalSeconds
    Start-Sleep 12
    $v = Get-Process WinStore.App | Select-Object -First 1
    $o.Add([ordered]@{ abertura_s = if ($j) { [math]::Round($s, 1) } else { 'sem janela em 90 s' }; vivo_depois = [bool]$v; titulo = "$($v.MainWindowTitle)"; memoria_mb = [math]::Round($v.WorkingSet64 / 1MB) })
}
[IO.File]::WriteAllText($Saida, (ConvertTo-Json @($o.ToArray()) -Compress), [Text.UTF8Encoding]::new($false))
