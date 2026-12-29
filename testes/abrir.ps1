param([string]$Saida)
$ErrorActionPreference = 'SilentlyContinue'
$o = [ordered]@{}
function Abrir($n, $arq, $arg, $proc) {
    Get-Process $proc | Stop-Process -Force; Start-Sleep 1
    $t = [Diagnostics.Stopwatch]::StartNew()
    try { if ($arg) { Start-Process $arq $arg -ErrorAction Stop } else { Start-Process $arq -ErrorAction Stop } } catch { $o[$n] = "falhou: $($_.Exception.Message)"; return }
    $j = $null
    while ($t.Elapsed.TotalSeconds -lt 40 -and -not $j) { Start-Sleep -Milliseconds 50; $j = Get-Process $proc | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1 }
    $o[$n] = if ($j) { [math]::Round($t.Elapsed.TotalMilliseconds) } else { 'sem janela em 40 s' }
    Start-Sleep 2; Get-Process $proc | Stop-Process -Force
}
Abrir 'bloco_de_notas' 'notepad.exe' '' 'notepad'
Abrir 'paint' 'mspaint.exe' '' 'mspaint'
Abrir 'gerenciador_tarefas' 'taskmgr.exe' '' 'taskmgr'
Abrir 'mapa_de_caracteres' 'charmap.exe' '' 'charmap'
Abrir 'prompt' 'conhost.exe' 'cmd.exe /k' 'conhost'
Abrir 'edge' 'msedge.exe' '--no-first-run about:blank' 'msedge'
Abrir 'configuracoes' 'ms-settings:display' '' 'ApplicationFrameHost'
Abrir 'loja' 'ms-windows-store:' '' 'WinStore.App'
Abrir 'seguranca' 'windowsdefender:' '' 'SecHealthUI'
Abrir 'calculadora' 'calc.exe' '' 'CalculatorApp'
Start-Process 'ms-settings:windowsupdate'; Start-Sleep 8
Start-Process explorer.exe 'C:\'; Start-Sleep 5
$o.pesquisa = @(Get-Process SearchHost, SearchApp | ForEach-Object ProcessName) -join ' '
$o.menu_iniciar = @(Get-Process StartMenuExperienceHost | ForEach-Object ProcessName) -join ' '
[IO.File]::WriteAllText($Saida, ($o | ConvertTo-Json -Compress), [Text.UTF8Encoding]::new($false))
