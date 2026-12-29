param(
    [string]$Url = '',
    [string[]]$Permitir = @()
)

$ErrorActionPreference = 'Stop'
$leitura = @(
    'cfx_ping', 'cfx_list_records', 'cfx_get_record', 'cfx_search_records', 'cfx_get_metrics', 'cfx_compare_records',
    'cfx_get_frametimes', 'cfx_find_stutters', 'cfx_find_freezes', 'cfx_get_low_fps_windows', 'cfx_get_metric_over_time',
    'cfx_get_capture_timeline', 'cfx_get_capture_status', 'cfx_wait_for_capture_completion', 'cfx_analyze_bottleneck',
    'cfx_diagnose_capture', 'cfx_diagnose_general', 'cfx_correlate_sensors_with_frametime', 'cfx_get_runs_consistency',
    'cfx_find_regressions', 'cfx_find_outliers', 'cfx_detect_system_drift', 'cfx_get_sensor_summary', 'cfx_get_sensor_time_series',
    'cfx_get_live_sensor_snapshot', 'cfx_get_logged_sensors', 'cfx_get_pmd_summary', 'cfx_get_pmd_time_series', 'cfx_get_current_system',
    'cfx_get_etw_status', 'cfx_list_processes', 'cfx_get_config', 'cfx_get_overlay_config', 'cfx_get_overlay_entries', 'cfx_get_osd_options',
    'cfx_list_tile_profiles', 'cfx_get_tile_profile', 'cfx_list_tile_templates', 'cfx_list_tile_sources', 'cfx_list_sensor_sources',
    'cfx_get_tile_design_guide', 'cfx_render_tile_profile'
)
$Permitir = @($Permitir | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
$liberadas = @($leitura + $Permitir)

if (-not $Url) {
    $porta = '1337'
    if ($env:APPDATA) {
        $cfg = Join-Path $env:APPDATA 'CapFrameX\Configuration\AppSettings.json'
        if (Test-Path $cfg) {
            try { $lida = (Get-Content $cfg -Raw -Encoding UTF8 | ConvertFrom-Json).WebservicePort; if ("$lida" -match '^\d+$') { $porta = "$lida" } } catch { }
        }
    }
    $Url = "http://localhost:$porta/mcp"
}
$alvo = [Uri]$Url
if ($alvo.Host -notin 'localhost', '127.0.0.1', '::1', '[::1]') { throw 'Este intermediário só fala com o próprio computador.' }

$base = if ($env:LOCALAPPDATA) { $env:LOCALAPPDATA } else { [IO.Path]::GetTempPath() }
$pasta = Join-Path $base 'capframex-leitura'
$guardado = Join-Path $pasta 'ferramentas.json'
$utf8 = New-Object System.Text.UTF8Encoding($false)
$entrada = New-Object System.IO.StreamReader([Console]::OpenStandardInput(), $utf8)
$saida = New-Object System.IO.StreamWriter([Console]::OpenStandardOutput(), $utf8)
$saida.AutoFlush = $true
$saida.NewLine = "`n"

function Enviar($objeto) { $saida.WriteLine(($objeto | ConvertTo-Json -Depth 40 -Compress)) }

function Responder($id, $resultado) { Enviar ([ordered]@{ jsonrpc = '2.0'; id = $id; result = $resultado }) }

function Avisar($id, $texto) { Responder $id ([ordered]@{ content = @([ordered]@{ type = 'text'; text = $texto }); isError = $true }) }

function Repassar([string]$corpo) {
    $r = [System.Net.WebRequest]::Create($alvo)
    $r.Method = 'POST'
    $r.ContentType = 'application/json'
    $r.Accept = 'application/json'
    $r.Timeout = 180000
    $r.Proxy = $null
    $b = $utf8.GetBytes($corpo)
    $r.ContentLength = $b.Length
    $f = $r.GetRequestStream(); $f.Write($b, 0, $b.Length); $f.Close()
    $resposta = $r.GetResponse()
    try { $texto = (New-Object System.IO.StreamReader($resposta.GetResponseStream(), $utf8)).ReadToEnd() } finally { $resposta.Close() }
    if ($texto -notmatch '"jsonrpc"') { throw 'O CapFrameX está aberto, mas o servidor MCP dele está desligado. Nas opções do CapFrameX, na página Remote, ligue "Enable MCP server" e reinicie o programa.' }
    $texto
}

$situacao = [ordered]@{
    name        = 'capframex_situacao'
    description = 'Diz se o CapFrameX está aberto e quais ferramentas estão liberadas neste modo de leitura.'
    inputSchema = [ordered]@{ type = 'object'; properties = [ordered]@{} }
}

while ($null -ne ($linha = $entrada.ReadLine())) {
    if (-not $linha.Trim()) { continue }
    try { $m = $linha | ConvertFrom-Json } catch { continue }
    $temId = $m.PSObject.Properties.Name -contains 'id'
    try {
        switch ($m.method) {
            'initialize' {
                Responder $m.id ([ordered]@{
                        protocolVersion = "$($m.params.protocolVersion)"
                        capabilities    = [ordered]@{ tools = [ordered]@{ listChanged = $false } }
                        serverInfo      = [ordered]@{ name = 'capframex-leitura'; version = '1.0.0' }
                        instructions    = 'Somente consulta: capturas, métricas e diagnósticos do CapFrameX. Iniciar captura e mudar configuração estão bloqueados e dependem de autorização do usuário.'
                    })
            }
            'ping' { Responder $m.id ([ordered]@{}) }
            'tools/list' {
                $texto = $null
                try {
                    $texto = Repassar '{"jsonrpc":"2.0","id":1,"method":"tools/list"}'
                    New-Item -ItemType Directory -Force $pasta | Out-Null
                    [IO.File]::WriteAllText($guardado, $texto, $utf8)
                }
                catch { if (Test-Path $guardado) { $texto = [IO.File]::ReadAllText($guardado, $utf8) } }
                $lista = @($situacao)
                if ($texto) { $lista += @(($texto | ConvertFrom-Json).result.tools | Where-Object { $liberadas -contains $_.name }) }
                Responder $m.id ([ordered]@{ tools = $lista })
            }
            'tools/call' {
                $nome = "$($m.params.name)"
                if ($nome -eq 'capframex_situacao') {
                    $t = "CapFrameX aberto e com o servidor MCP ligado em $Url."
                    try { Repassar '{"jsonrpc":"2.0","id":1,"method":"ping"}' | Out-Null } catch { $t = if ($_.Exception.Message -match 'está desligado') { $_.Exception.Message } else { "CapFrameX fechado ou sem servidor em $Url. Abra o programa e tente de novo." } }
                    Responder $m.id ([ordered]@{ content = @([ordered]@{ type = 'text'; text = "$t Ferramentas liberadas: $($liberadas -join ', ')." }) })
                }
                elseif ($liberadas -notcontains $nome) {
                    Avisar $m.id "Bloqueado: '$nome' muda o CapFrameX ou inicia uma captura, e este modo é só de leitura. Peça autorização ao usuário; para liberar, ele acrescenta -Permitir $nome na configuração."
                }
                else { $saida.WriteLine((Repassar $linha).Trim()) }
            }
            default { if ($temId) { Enviar ([ordered]@{ jsonrpc = '2.0'; id = $m.id; error = [ordered]@{ code = -32601; message = "Método não disponível: $($m.method)" } }) } }
        }
    }
    catch { if ($temId) { Avisar $m.id $(if ($_.Exception.Message -match 'está desligado') { $_.Exception.Message } else { "Não consegui falar com o CapFrameX em $Url. Ele está aberto? Detalhe: $($_.Exception.Message)" }) } }
}
