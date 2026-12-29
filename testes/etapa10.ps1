$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
$L = 'C:\lab\e10'
$R = [ordered]@{}
New-Item -ItemType Directory -Force $L | Out-Null
Start-Transcript "$L\registro.log" | Out-Null
function Salvar { [IO.File]::WriteAllText("$L\etapa10.json", ($R | ConvertTo-Json -Depth 12), (New-Object Text.UTF8Encoding($false))) }
function Passo($nome, [scriptblock]$b) {
    "==== $nome"
    $t = Get-Date
    try { $v = & $b; $R[$nome] = [ordered]@{ ok = $true; s = [math]::Round(((Get-Date) - $t).TotalSeconds, 1); resultado = $v } }
    catch { "FALHA: $_"; $R[$nome] = [ordered]@{ ok = $false; s = [math]::Round(((Get-Date) - $t).TotalSeconds, 1); resultado = "$_" } }
    Salvar
}
function Baixar($u, $d) { & curl.exe -sSfL --retry 4 -o $d $u; if ($LASTEXITCODE) { throw "curl $LASTEXITCODE $u" }; [ordered]@{ url = $u; bytes = (Get-Item $d).Length; sha256 = (Get-FileHash $d -Algorithm SHA256).Hash; assinatura = "$((Get-AuthenticodeSignature $d).Status)"; assinante = "$((Get-AuthenticodeSignature $d).SignerCertificate.Subject)" } }

Passo 'baixar' {
    @(
        Baixar 'https://aka.ms/dotnet/11.0/windowsdesktop-runtime-win-x64.exe' "$L\dotnet.exe"
        Baixar 'https://aka.ms/vc14/vc_redist.x64.exe' "$L\vc.exe"
        Baixar 'https://github.com/CXWorld/CapFrameX/releases/download/v1.9.3/release_1.9.3_portable.zip' "$L\cfx.zip"
        Baixar 'https://github.com/GameTechDev/PresentMon/releases/download/v2.6.1/PresentMon-2.6.1-x64.exe' "$L\PresentMon.exe"
        Baixar 'https://github.com/LibreHardwareMonitor/LibreHardwareMonitor/releases/download/v0.9.6/LibreHardwareMonitor.zip' "$L\lhm.zip"
        Baixar 'https://raw.githubusercontent.com/GameTechDev/PresentMon/02aa0982242107ff8241bf05e814ffea397663be/Tests/Gold/test_case_5.etl' "$L\captura_real.etl"
    )
}
Passo 'instalar' {
    $a = (Start-Process "$L\vc.exe" '/install /quiet /norestart' -Wait -PassThru).ExitCode
    $b = (Start-Process "$L\dotnet.exe" '/install /quiet /norestart' -Wait -PassThru).ExitCode
    Expand-Archive "$L\cfx.zip" "$L\cfx" -Force
    Expand-Archive "$L\lhm.zip" "$L\lhm" -Force
    [ordered]@{ vc = $a; dotnet = $b; capframex = @(Get-ChildItem "$L\cfx" -Recurse -Filter CapFrameX.exe | ForEach-Object FullName); lhm = @(Get-ChildItem "$L\lhm" -Recurse -Filter LibreHardwareMonitorLib.dll | ForEach-Object FullName) }
}
function Texto($f, $n = 0) {
    if (-not (Test-Path $f)) { return @() }
    $c = [IO.File]::Open($f, 'Open', 'Read', 'ReadWrite'); $sr = New-Object IO.StreamReader($c)
    $l = @($sr.ReadToEnd().TrimEnd() -split "`r?`n"); $sr.Close()
    if ($n -and $l.Count -gt $n) { $l = $l[($l.Count - $n)..($l.Count - 1)] }
    $l | Where-Object { $_ -ne '' }
}
Passo 'animacao' {
    $s = (& "$env:SystemRoot\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:exe "/out:$L\animacao.exe" C:\trat\testes\quadros_d3d11.cs 2>&1 | Out-String)
    $p = Start-Process "$L\animacao.exe" '1' -PassThru -RedirectStandardOutput "$L\animacao.txt"
    $null = $p.Handle
    Start-Sleep 12
    [ordered]@{ compilador = $s; vivo = -not $p.HasExited; saida = @(Texto "$L\animacao.txt") }
}
Start-Sleep 8

Passo 'presentmon_ao_vivo' {
    $o = [ordered]@{}
    foreach ($c in @{ n = 'completo'; a = '' }, @{ n = 'sem_tela'; a = ' --no_track_display --no_track_gpu --no_track_input' }) {
        $f = "$L\vivo_$($c.n).csv"
        $q = Start-Process "$L\PresentMon.exe" "--output_file $f --timed 8 --terminate_after_timed --stop_existing_session --session_name Laboratorio --no_console_stats$($c.a)" -Wait -PassThru -NoNewWindow -RedirectStandardOutput "$L\pm_$($c.n).txt" -RedirectStandardError "$L\pm_$($c.n)_erro.txt"
        $x = @(if (Test-Path $f) { Import-Csv $f })
        $o[$c.n] = [ordered]@{ codigo = $q.ExitCode; linhas = $x.Count; por_processo = @($x | Group-Object Application, PresentMode | ForEach-Object { "$($_.Name): $($_.Count)" }); texto = @(Texto "$L\pm_$($c.n).txt" 15) + @(Texto "$L\pm_$($c.n)_erro.txt" 15) }
    }
    $o
}
Passo 'presentmon' {
    Set-Location $L
    foreach ($e in 'antes', 'depois') { & C:\trat\local\medicao\medir-jogo.ps1 -PresentMon "$L\PresentMon.exe" -Processo animacao.exe -Etapa $e -Segundos 12 -Rodadas 3 -Atraso 1 -Saida "$L\medidas" -SemPausa -Extra '--no_track_display', '--no_track_gpu', '--no_track_input' 6>&1 | Out-Null }
    [ordered]@{
        rodadas = @(Get-ChildItem "$L\medidas\*.json" | ForEach-Object { $j = [IO.File]::ReadAllText($_.FullName) | ConvertFrom-Json; $j })
        colunas = [string]([IO.File]::ReadLines("$L\medidas\antes-01.csv") | Select-Object -First 1)
        comparar = (& C:\trat\local\medicao\comparar.ps1 -Antes antes -Depois depois -Pasta "$L\medidas" 3>&1 | Out-String -Width 220)
    }
}
Passo 'presentmon_captura_real' {
    & C:\trat\local\medicao\medir-jogo.ps1 -PresentMon "$L\PresentMon.exe" -Processo PresentBench.exe -Etapa real -Etl "$L\captura_real.etl" -Saida "$L\real" 6>&1 | Out-Null
    $script:real = "$L\real\real-01.csv"
    [ordered]@{
        resumo = ([IO.File]::ReadAllText("$L\real\real-01.json") | ConvertFrom-Json)
        modo = @(Import-Csv $real | Group-Object PresentRuntime, PresentMode | ForEach-Object { "$($_.Name): $($_.Count)" })
    }
}
Passo 'sensores' {
    $dll = (Get-ChildItem "$L\lhm" -Recurse -Filter LibreHardwareMonitorLib.dll | Select-Object -First 1).FullName
    $s = (& powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\trat\local\medicao\sensores.ps1 -Dll $dll -Segundos 6 -Saida "$L\sensores.csv" 2>&1 | Out-String -Width 200)
    [ordered]@{ linhas = @(Import-Csv "$L\sensores.csv" -ErrorAction SilentlyContinue).Count; texto = $s }
}
Passo 'wpr' {
    $s = (& powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\trat\local\medicao\rastro.ps1 -Segundos 10 -Perfis 'GeneralProfile,CPU' -Saida "$L\rastro.etl" 2>&1 | Out-String -Width 200)
    [ordered]@{ mb = [math]::Round((Get-Item "$L\rastro.etl" -ErrorAction SilentlyContinue).Length / 1MB, 1); texto = $s }
}
Passo 'pester' {
    [Net.ServicePointManager]::SecurityProtocol = 'Tls12'
    Install-PackageProvider NuGet -MinimumVersion 2.8.5.201 -Force | Out-Null
    Install-Module Pester -MinimumVersion 5.6 -Force -SkipPublisherCheck -Scope CurrentUser
    Import-Module Pester -MinimumVersion 5.6
    $c = New-PesterConfiguration; $c.Run.Path = 'C:\trat\local\otimizacoes'; $c.Run.PassThru = $true; $c.Output.Verbosity = 'None'
    $p = Invoke-Pester -Configuration $c
    [ordered]@{ pester = "$((Get-Module Pester).Version)"; powershell = "$($PSVersionTable.PSVersion)"; total = $p.TotalCount; passou = $p.PassedCount; falhou = $p.FailedCount; pulou = $p.SkippedCount; falhas = @($p.Failed | ForEach-Object { "$($_.ExpandedPath): $($_.ErrorRecord[0].Exception.Message)" } | Select-Object -First 20) }
}
Passo 'capframex' {
    $exe = (Get-ChildItem "$L\cfx" -Recurse -Filter CapFrameX.exe | Select-Object -First 1).FullName
    $cfg = Join-Path (Split-Path $exe) 'Portable\Config'
    New-Item -ItemType Directory -Force $cfg | Out-Null
    [IO.File]::WriteAllText("$cfg\AppSettings.json", '{ "McpEnabled": true }', (New-Object Text.UTF8Encoding($false)))
    $script:cfx = Start-Process $exe -WorkingDirectory (Split-Path $exe) -PassThru
    $null = $cfx.Handle
    $url = 'http://localhost:1337/mcp'; $ok = $false
    foreach ($i in 1..60) { Start-Sleep 2; try { $r = Invoke-RestMethod $url -Method Post -ContentType 'application/json' -Body '{"jsonrpc":"2.0","id":1,"method":"ping"}' -TimeoutSec 5; $ok = "$($r.jsonrpc)" -eq '2.0'; break } catch { } }
    [ordered]@{ respondeu = $ok; segundos = $i * 2; vivo = -not $cfx.HasExited; log = @(Get-ChildItem (Split-Path $exe) -Recurse -Filter *.log | ForEach-Object { Texto $_.FullName 25 }) }
}
function Mcp($nome, $arg = @{}) { Invoke-RestMethod 'http://localhost:1337/mcp' -Method Post -ContentType 'application/json; charset=utf-8' -TimeoutSec 120 -Body (@{ jsonrpc = '2.0'; id = 9; method = 'tools/call'; params = @{ name = $nome; arguments = $arg } } | ConvertTo-Json -Depth 8) }
Passo 'mcp_ferramentas' {
    $t = (Invoke-RestMethod 'http://localhost:1337/mcp' -Method Post -ContentType 'application/json' -Body '{"jsonrpc":"2.0","id":2,"method":"tools/list"}').result.tools
    [ordered]@{ total = $t.Count; nomes = @($t.name); com_anotacao = @($t | Where-Object { $_.PSObject.Properties.Name -contains 'annotations' }).Count }
}
Passo 'mcp_consultas' {
    $o = [ordered]@{}
    foreach ($n in 'cfx_ping', 'cfx_get_etw_status', 'cfx_get_current_system', 'cfx_list_processes', 'cfx_get_capture_status', 'cfx_list_records') { try { $x = Mcp $n; $o[$n] = "$($x.result.content[0].text)".Substring(0, [math]::Min(700, "$($x.result.content[0].text)".Length)) } catch { $o[$n] = "erro: $_" } }
    $o
}
Passo 'mcp_origem' {
    $o = [ordered]@{}
    foreach ($h in 'http://pagina-qualquer.example', 'null') {
        try { $x = Invoke-WebRequest 'http://localhost:1337/mcp' -Method Post -UseBasicParsing -ContentType 'text/plain' -Headers @{ Origin = $h } -Body '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"cfx_ping","arguments":{}}}'; $o[$h] = [ordered]@{ codigo = $x.StatusCode; cors = "$($x.Headers['Access-Control-Allow-Origin'])"; corpo = "$($x.Content)".Substring(0, [math]::Min(200, "$($x.Content)".Length)) } } catch { $o[$h] = "erro: $_" }
    }
    $o.escuta = @(Get-NetTCPConnection -State Listen -LocalPort 1337 -ErrorAction SilentlyContinue | ForEach-Object { "$($_.LocalAddress) processo $((Get-Process -Id $_.OwningProcess).ProcessName)" })
    $o
}
Passo 'mcp_leitura' {
    $msgs = @(
        '{"jsonrpc":"2.0","id":0,"method":"initialize","params":{"protocolVersion":"2025-06-18"}}', '{"jsonrpc":"2.0","method":"notifications/initialized"}', '{"jsonrpc":"2.0","id":1,"method":"tools/list"}',
        '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"cfx_ping","arguments":{}}}', '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"cfx_set_config","arguments":{}}}', '{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"cfx_start_capture","arguments":{}}}',
        '{"jsonrpc":"2.0","id":5,"method":"tools/call","params":{"name":"capframex_situacao","arguments":{}}}', '{"jsonrpc":"2.0","id":6,"method":"tools/call","params":{"name":"cfx_get_config","arguments":{}}}'
    )
    [IO.File]::WriteAllText("$L\entrada.txt", (($msgs -join "`n") + "`n"), (New-Object Text.UTF8Encoding($false)))
    cmd /c "type $L\entrada.txt | powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\trat\local\capframex\mcp-leitura.ps1 > $L\saida.txt 2> $L\erro.txt"
    $linhas = [IO.File]::ReadAllLines("$L\saida.txt", [Text.Encoding]::UTF8)
    $lista = ($linhas | Where-Object { $_ -match '"id":1,' } | Select-Object -First 1 | ConvertFrom-Json).result.tools
    [ordered]@{ liberadas = @($lista.name).Count; escrita_visivel = @($lista.name | Where-Object { $_ -match 'set_|start_|stop_|delete|create|update|edit_|import|rename|activate|toggle|open_' }); exemplo = ($lista | Select-Object -Skip 1 -First 1 | ConvertTo-Json -Depth 10 -Compress); respostas = @($linhas | Where-Object { $_ -notmatch '"id":1,' } | ForEach-Object { $_.Substring(0, [math]::Min(330, $_.Length)) }); erro = @(Texto "$L\erro.txt" 20) }
}
Passo 'mcp_captura' {
    $o = [ordered]@{}
    $def = (Invoke-RestMethod 'http://localhost:1337/mcp' -Method Post -ContentType 'application/json' -Body '{"jsonrpc":"2.0","id":2,"method":"tools/list"}').result.tools | Where-Object { $_.name -in 'cfx_start_capture', 'cfx_wait_for_capture_completion', 'cfx_get_metrics', 'cfx_list_records' }
    $o.esquemas = ($def | ConvertTo-Json -Depth 12 -Compress)
    try { $o.processos = "$((Mcp 'cfx_list_processes').result.content[0].text)" } catch { $o.processos = "erro: $_" }
    try { $x = Mcp 'cfx_start_capture' @{ processName = 'animacao'; captureSeconds = 10 }; $o.inicio = "$($x.result.content[0].text)" } catch { $o.inicio = "erro: $_" }
    Start-Sleep 16
    try { $o.fim = "$((Mcp 'cfx_wait_for_capture_completion' @{ timeoutSec = 60 }).result.content[0].text)" } catch { $o.fim = "erro: $_" }
    Start-Sleep 4
    try { $o.registros = "$((Mcp 'cfx_list_records').result.content[0].text)" } catch { $o.registros = "erro: $_" }
    $o.arquivos = @(Get-ChildItem "$L\cfx" -Recurse -Filter *.json | Where-Object { $_.FullName -match 'Captures' } | ForEach-Object { "$($_.FullName) $($_.Length)" })
    $script:registro = (Get-ChildItem "$L\cfx" -Recurse -Filter *.json | Where-Object { $_.FullName -match 'Captures' } | Select-Object -First 1).FullName
    if ($registro) { try { $o.metricas = "$((Mcp 'cfx_get_metrics' @{ id = $registro }).result.content[0].text)" } catch { $o.metricas = "erro: $_" } }
    $o
}
Passo 'mcp_captura_real' {
    $o = [ordered]@{}
    foreach ($n in 'cfx_get_record', 'cfx_get_metrics', 'cfx_find_stutters', 'cfx_get_low_fps_windows', 'cfx_analyze_bottleneck', 'cfx_diagnose_capture') { try { $x = Mcp $n @{ id = $real }; $o[$n] = "$($x.result.content[0].text)".Substring(0, [math]::Min(1500, "$($x.result.content[0].text)".Length)) } catch { $o[$n] = "erro: $_" } }
    if (-not $registro) { $script:registro = $real }
    $o
}
Passo 'mcp_metricas_pela_ponte' {
    if (-not $registro) { throw 'sem captura para ler' }
    $msgs = @(
        '{"jsonrpc":"2.0","id":0,"method":"initialize","params":{"protocolVersion":"2025-06-18"}}', '{"jsonrpc":"2.0","method":"notifications/initialized"}',
        (@{ jsonrpc = '2.0'; id = 2; method = 'tools/call'; params = @{ name = 'cfx_get_metrics'; arguments = @{ id = $registro } } } | ConvertTo-Json -Depth 6 -Compress)
    )
    [IO.File]::WriteAllText("$L\entrada2.txt", (($msgs -join "`n") + "`n"), (New-Object Text.UTF8Encoding($false)))
    cmd /c "type $L\entrada2.txt | powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\trat\local\capframex\mcp-leitura.ps1 > $L\saida2.txt 2> $L\erro2.txt"
    [ordered]@{ respostas = @(Texto "$L\saida2.txt" | ForEach-Object { $_.Substring(0, [math]::Min(1500, $_.Length)) }); erro = @(Texto "$L\erro2.txt" 20) }
}
function Claude($arg, $limite = 180) {
    $p = Start-Process $script:claude $arg -PassThru -WindowStyle Hidden -WorkingDirectory $L -RedirectStandardOutput "$L\cc.txt" -RedirectStandardError "$L\cc_erro.txt"
    $null = $p.Handle
    if (-not $p.WaitForExit($limite * 1000)) { $p.Kill(); return "passou de $limite s" }
    [ordered]@{ codigo = $p.ExitCode; saida = @(Texto "$L\cc.txt" 40); erro = @(Texto "$L\cc_erro.txt" 15) }
}
Passo 'claude_code' {
    $s = (& powershell.exe -NoProfile -ExecutionPolicy Bypass -Command 'irm https://claude.ai/install.ps1 | iex' 2>&1 | Out-String -Width 200)
    $script:claude = "$env:USERPROFILE\.local\bin\claude.exe"
    if (-not (Test-Path $claude)) { throw "instalador não criou $claude : $s" }
    [ordered]@{ instalador = $s; assinatura = "$((Get-AuthenticodeSignature $claude).Status)"; assinante = "$((Get-AuthenticodeSignature $claude).SignerCertificate.Subject)"; versao = Claude '--version' }
}
Passo 'claude_code_mcp' {
    $o = [ordered]@{}
    $o.ponte = Claude 'mcp add --scope user capframex-leitura -- powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\trat\local\capframex\mcp-leitura.ps1'
    $o.direto = Claude 'mcp add --scope user --transport http capframex-direto http://localhost:1337/mcp'
    $o.lista = Claude 'mcp list' 240
    $o.detalhe = Claude 'mcp get capframex-leitura' 120
    $o.remover = Claude 'mcp remove --scope user capframex-direto'
    $o
}
'fim' | Set-Content "$L\fim.txt"
Salvar
Stop-Transcript | Out-Null
