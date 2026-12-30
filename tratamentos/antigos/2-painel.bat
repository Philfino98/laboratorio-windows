@echo off
chcp 65001 >nul
set "OTIM_SCRIPT=%~f0"
fltmc >nul 2>&1
if %errorlevel% neq 0 (
  if /i "%~1"=="elevado" (
    echo Nao foi possivel obter permissao de administrador. Nada foi alterado.
    pause
    exit /b 1
  )
  echo Pedindo permissao de administrador...
  powershell -NoProfile -Command "try { Start-Process -FilePath $env:OTIM_SCRIPT -ArgumentList 'elevado' -Verb RunAs -ErrorAction Stop } catch { exit 1 }"
  if errorlevel 1 (
    echo Permissao de administrador negada. Nada foi alterado.
    pause
  )
  exit /b
)
echo Abrindo a janela do programa...
echo Deixe esta janela preta aberta ate o programa terminar.
powershell -NoProfile -ExecutionPolicy Bypass -Command "$c=[IO.File]::ReadAllText($env:OTIM_SCRIPT,[Text.Encoding]::UTF8); & ([scriptblock]::Create(($c -split ':::PSPAYLOAD:::')[-1]))"
if errorlevel 1 pause
exit /b
:::PSPAYLOAD:::
$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
try { Add-Type -AssemblyName System.ServiceProcess -ErrorAction Stop } catch { }
$pasta = 'C:\backup-reg'
$pastaApps = 'C:\backup-debloat'
$pastaDisco = 'C:\backup-desempenho'
$pastaEdge = 'C:\backup-neutralizar-edge'
$pastaPortao = 'C:\backup-edge'
$carimbo = Get-Date -Format 'yyyyMMdd-HHmmss'
$estadoRun = @{ Log = $null; Reiniciar = $false }
$problemas = New-Object System.Collections.ArrayList
$placar = [ordered]@{}
$filaGpo = New-Object System.Collections.ArrayList
$filaSoltar = New-Object System.Collections.ArrayList
$aplicadosDireto = New-Object System.Collections.ArrayList
$motivos = @{}
function Enviar($mensagem) {
    if ($null -ne $ponte) { $ponte.Fila.Enqueue($mensagem) }
}
function Tela([string]$texto, [string]$cor) {
    if (-not $cor) { $cor = 'Gray' }
    if ($null -ne $ponte) { Enviar @{ T = 'log'; Texto = $texto; Cor = $cor }; return }
    Write-Host ('  ' + $texto) -ForegroundColor $cor
}
function Gravar([string]$texto) {
    if ($estadoRun.Log) { try { [System.IO.File]::AppendAllText($estadoRun.Log, $texto + [Environment]::NewLine, [System.Text.Encoding]::UTF8) } catch { } }
}
function Titulo([string]$texto) {
    Gravar ''
    Gravar ('== ' + $texto + ' ==')
    Tela '' 'Gray'
    Tela ('=== ' + $texto + ' ===') 'Cyan'
}
function Aviso([string]$texto, [string]$cor) {
    if (-not $cor) { $cor = 'Gray' }
    Gravar ('  ' + $texto)
    Tela $texto $cor
}
function Linha([string]$tag, [string]$texto) {
    $cores = @{ 'OK' = 'Green'; 'JÁ ESTAVA' = 'DarkGreen'; 'AGUARDA' = 'Yellow'; 'PULOU' = 'DarkYellow'; 'NÃO EXISTE' = 'DarkGray'; 'FALHOU' = 'Red'; 'ERRO' = 'Red'; 'RESTAURADO' = 'Green'; 'REMOVIDO' = 'Green'; 'REATIVADO' = 'Green'; 'REATIVADA' = 'Green'; 'MANTIDA' = 'DarkGray'; 'MANTIDO' = 'Cyan'; 'INFO' = 'Cyan'; 'DE NOVO' = 'Yellow' }
    $cor = $cores[$tag]
    if (-not $cor) { $cor = 'Gray' }
    $linhaTexto = '[' + $tag.PadRight(10) + '] ' + $texto
    Gravar ('  ' + $linhaTexto)
    Tela $linhaTexto $cor
}
function Quantas([int]$n) {
    if ($n -eq 1) { return '1 opção' }
    return ([string]$n + ' opções')
}
function Flexao([int]$n, [string]$um, [string]$varios) {
    if ($n -eq 1) { return $um }
    return $varios
}
function NovaSecao([string]$nome) {
    if (-not $placar.Contains($nome)) { $placar[$nome] = [ordered]@{ ok = 0; ja = 0; pulou = 0; naoexiste = 0; falha = 0 } }
}
function Contar([string]$secao, [string]$tipo, [string]$texto) {
    NovaSecao $secao
    $placar[$secao][$tipo] = $placar[$secao][$tipo] + 1
    if ($tipo -eq 'falha') { [void]$problemas.Add($secao + ': ' + $texto) }
}
$souAdmin = (New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $souAdmin) {
    Write-Host ''
    Write-Host '  Este programa precisa de permissão de administrador. Abra de novo e clique em Sim quando o Windows perguntar.' -ForegroundColor Red
    Write-Host '  Nada foi alterado.' -ForegroundColor Red
    [void](Read-Host '  Pressione Enter para fechar')
    return
}
foreach ($pastaNova in @($pasta, $pastaApps, $pastaDisco, $pastaEdge)) {
    try { New-Item -ItemType Directory -Force -Path $pastaNova -ErrorAction Stop | Out-Null } catch {
        Write-Host ('  Não consegui criar ' + $pastaNova + ': ' + $_.Exception.Message + '. Nada foi alterado.') -ForegroundColor Red
        [void](Read-Host '  Pressione Enter para fechar')
        return
    }
}
$infoWin = $null
try { $infoWin = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop } catch { }
$build = 0
if ($null -ne $infoWin) { [void][int]::TryParse([string]$infoWin.CurrentBuild, [ref]$build) }
if ($build -le 0) { $build = [int][Environment]::OSVersion.Version.Build }
$ehWin11 = $build -ge 22000
$nomeWindows = 'Windows 10'
if ($ehWin11) { $nomeWindows = 'Windows 11' }
$versaoWindows = ''
if ($null -ne $infoWin) {
    $versaoWindows = [string]$infoWin.DisplayVersion
    if ($versaoWindows -notmatch '^\d{2}H\d$' -and [string]$infoWin.ReleaseId -match '^\d{4}$') { $versaoWindows = [string]$infoWin.ReleaseId }
}
$versaoConhecida = $versaoWindows -match '^(\d{2}H\d|\d{4})$'
$itens = @(
    [pscustomobject]@{ Uid = 'servico:DiagTrack'; Id = 'DiagTrack'; Aba = 'servicos'; Tipo = 'servico'; Estilo = 'desliga'; Nome = 'Telemetria do Windows'; Dica = 'Junta e envia dados de uso para a Microsoft.'; Aviso = ''; Fora = ''; Junto = @(); Servicos = @([pscustomobject]@{ Nome = 'DiagTrack'; P10 = 'auto'; P11 = 'auto' }) },
    [pscustomobject]@{ Uid = 'servico:WSearch'; Id = 'WSearch'; Aba = 'servicos'; Tipo = 'servico'; Estilo = 'desliga'; Nome = 'Windows Search (indexador)'; Dica = 'Lê seus arquivos em segundo plano. A busca continua funcionando, só mais lenta.'; Aviso = ''; Fora = ''; Junto = @(); Servicos = @([pscustomobject]@{ Nome = 'WSearch'; P10 = 'delayed-auto'; P11 = 'delayed-auto' }) },
    [pscustomobject]@{ Uid = 'servico:PcaSvc'; Id = 'PcaSvc'; Aba = 'servicos'; Tipo = 'servico'; Estilo = 'desliga'; Nome = 'Assistente de Compatibilidade'; Dica = 'Vigia programas antigos para sugerir correções.'; Aviso = ''; Fora = ''; Junto = @(); Servicos = @([pscustomobject]@{ Nome = 'PcaSvc'; P10 = 'demand'; P11 = 'delayed-auto' }) },
    [pscustomobject]@{ Uid = 'servico:MapsBroker'; Id = 'MapsBroker'; Aba = 'servicos'; Tipo = 'servico'; Estilo = 'desliga'; Nome = 'Mapas baixados'; Dica = 'Mantém mapas offline.'; Aviso = ''; Fora = ''; Junto = @(); Servicos = @([pscustomobject]@{ Nome = 'MapsBroker'; P10 = 'delayed-auto'; P11 = 'delayed-auto' }) },
    [pscustomobject]@{ Uid = 'servico:PrintNotify'; Id = 'PrintNotify'; Aba = 'servicos'; Tipo = 'servico'; Estilo = 'desliga'; Nome = 'Avisos de impressora'; Dica = 'Notificações da impressora.'; Aviso = ''; Fora = ''; Junto = @(); Servicos = @([pscustomobject]@{ Nome = 'PrintNotify'; P10 = 'demand'; P11 = 'demand' }) },
    [pscustomobject]@{ Uid = 'servico:Fax'; Id = 'Fax'; Aba = 'servicos'; Tipo = 'servico'; Estilo = 'desliga'; Nome = 'Fax'; Dica = 'Envio de fax pelo PC.'; Aviso = ''; Fora = ''; Junto = @(); Servicos = @([pscustomobject]@{ Nome = 'Fax'; P10 = 'demand'; P11 = 'demand' }) },
    [pscustomobject]@{ Uid = 'servico:Spooler'; Id = 'Spooler'; Aba = 'servicos'; Tipo = 'servico'; Estilo = 'desliga'; Nome = 'Impressão (spooler)'; Dica = 'Sem ele não dá para imprimir nem salvar com "Imprimir em PDF". Reative se precisar.'; Aviso = ''; Fora = ''; Junto = @(); Servicos = @([pscustomobject]@{ Nome = 'Spooler'; P10 = 'auto'; P11 = 'auto' }) },
    [pscustomobject]@{ Uid = 'servico:TrkWks'; Id = 'TrkWks'; Aba = 'servicos'; Tipo = 'servico'; Estilo = 'desliga'; Nome = 'Rastreamento de atalhos'; Dica = 'Segue atalhos de arquivos movidos na rede.'; Aviso = ''; Fora = ''; Junto = @(); Servicos = @([pscustomobject]@{ Nome = 'TrkWks'; P10 = 'auto'; P11 = 'auto' }) },
    [pscustomobject]@{ Uid = 'servico:RetailDemo'; Id = 'RetailDemo'; Aba = 'servicos'; Tipo = 'servico'; Estilo = 'desliga'; Nome = 'Modo vitrine de loja'; Dica = 'Demonstração para lojas.'; Aviso = ''; Fora = ''; Junto = @(); Servicos = @([pscustomobject]@{ Nome = 'RetailDemo'; P10 = 'demand'; P11 = 'demand' }) },
    [pscustomobject]@{ Uid = 'servico:wisvc'; Id = 'wisvc'; Aba = 'servicos'; Tipo = 'servico'; Estilo = 'desliga'; Nome = 'Programa Windows Insider'; Dica = 'Só serve para receber versões de teste do Windows.'; Aviso = ''; Fora = ''; Junto = @(); Servicos = @([pscustomobject]@{ Nome = 'wisvc'; P10 = 'demand'; P11 = 'demand' }) },
    [pscustomobject]@{ Uid = 'servico:WpcMonSvc'; Id = 'WpcMonSvc'; Aba = 'servicos'; Tipo = 'servico'; Estilo = 'desliga'; Nome = 'Controle dos pais'; Dica = 'Regras de família da Microsoft.'; Aviso = ''; Fora = ''; Junto = @(); Servicos = @([pscustomobject]@{ Nome = 'WpcMonSvc'; P10 = 'demand'; P11 = 'demand' }) },
    [pscustomobject]@{ Uid = 'servico:PhoneSvc'; Id = 'PhoneSvc'; Aba = 'servicos'; Tipo = 'servico'; Estilo = 'desliga'; Nome = 'Serviço telefônico'; Dica = 'Telefonia para PCs com chip.'; Aviso = ''; Fora = ''; Junto = @(); Servicos = @([pscustomobject]@{ Nome = 'PhoneSvc'; P10 = 'demand'; P11 = 'demand' }) },
    [pscustomobject]@{ Uid = 'servico:WalletService'; Id = 'WalletService'; Aba = 'servicos'; Tipo = 'servico'; Estilo = 'desliga'; Nome = 'Carteira'; Dica = 'Recurso já encerrado pela Microsoft.'; Aviso = ''; Fora = ''; Junto = @(); Servicos = @([pscustomobject]@{ Nome = 'WalletService'; P10 = 'demand'; P11 = 'demand' }) },
    [pscustomobject]@{ Uid = 'servico:SEMgrSvc'; Id = 'SEMgrSvc'; Aba = 'servicos'; Tipo = 'servico'; Estilo = 'desliga'; Nome = 'Pagamentos por aproximação (NFC)'; Dica = 'O seu notebook não tem NFC.'; Aviso = ''; Fora = ''; Junto = @(); Servicos = @([pscustomobject]@{ Nome = 'SEMgrSvc'; P10 = 'demand'; P11 = 'demand' }) },
    [pscustomobject]@{ Uid = 'servico:SCardSvr'; Id = 'SCardSvr'; Aba = 'servicos'; Tipo = 'servico'; Estilo = 'desliga'; Nome = 'Cartão inteligente'; Dica = 'Leitor de cartão, como certificado digital em cartão. Reative se usar.'; Aviso = ''; Fora = ''; Junto = @(); Servicos = @([pscustomobject]@{ Nome = 'SCardSvr'; P10 = 'demand'; P11 = 'demand' }) },
    [pscustomobject]@{ Uid = 'servico:ScDeviceEnum'; Id = 'ScDeviceEnum'; Aba = 'servicos'; Tipo = 'servico'; Estilo = 'desliga'; Nome = 'Cartão inteligente (leitores)'; Dica = 'Procura leitores de cartão ligados ao PC.'; Aviso = ''; Fora = ''; Junto = @(); Servicos = @([pscustomobject]@{ Nome = 'ScDeviceEnum'; P10 = 'demand'; P11 = 'demand' }) },
    [pscustomobject]@{ Uid = 'servico:SCPolicySvc'; Id = 'SCPolicySvc'; Aba = 'servicos'; Tipo = 'servico'; Estilo = 'desliga'; Nome = 'Cartão inteligente (retirada)'; Dica = 'Bloqueia o PC ao tirar o cartão.'; Aviso = ''; Fora = ''; Junto = @(); Servicos = @([pscustomobject]@{ Nome = 'SCPolicySvc'; P10 = 'demand'; P11 = 'demand' }) },
    [pscustomobject]@{ Uid = 'servico:icssvc'; Id = 'icssvc'; Aba = 'servicos'; Tipo = 'servico'; Estilo = 'desliga'; Nome = 'Hotspot móvel'; Dica = 'Compartilha a internet do notebook por Wi-Fi. Reative para usar.'; Aviso = ''; Fora = ''; Junto = @(); Servicos = @([pscustomobject]@{ Nome = 'icssvc'; P10 = 'demand'; P11 = 'demand' }) },
    [pscustomobject]@{ Uid = 'servico:TapiSrv'; Id = 'TapiSrv'; Aba = 'servicos'; Tipo = 'servico'; Estilo = 'desliga'; Nome = 'Telefonia antiga'; Dica = 'Usada por modems e algumas VPNs discadas.'; Aviso = ''; Fora = ''; Junto = @(); Servicos = @([pscustomobject]@{ Nome = 'TapiSrv'; P10 = 'demand'; P11 = 'demand' }) },
    [pscustomobject]@{ Uid = 'servico:Themes'; Id = 'Themes'; Aba = 'servicos'; Tipo = 'servico'; Estilo = 'desliga'; Nome = 'Temas'; Dica = 'Sem ele, não dá para trocar tema e cores do Windows.'; Aviso = ''; Fora = ''; Junto = @(); Servicos = @([pscustomobject]@{ Nome = 'Themes'; P10 = 'auto'; P11 = 'auto' }) },
    [pscustomobject]@{ Uid = 'servico:SysMain'; Id = 'SysMain'; Aba = 'servicos'; Tipo = 'servico'; Estilo = 'desliga'; Nome = 'SysMain (pré-carregamento)'; Dica = 'Adianta programas na memória. Bloqueado, a compressão de memória também fica desligada.'; Aviso = 'com ele bloqueado, a compressão de memória também fica desligada.'; Fora = ''; Junto = @(); Servicos = @([pscustomobject]@{ Nome = 'SysMain'; P10 = 'auto'; P11 = 'auto' }) },
    [pscustomobject]@{ Uid = 'servico:WindowsUpdate'; Id = 'WindowsUpdate'; Aba = 'servicos'; Tipo = 'servico'; Estilo = 'desliga'; Nome = 'Windows Update'; Dica = 'Bloqueado, a Loja, o Xbox e o Minecraft não instalam nem atualizam. Reative, atualize tudo e bloqueie de novo.'; Aviso = 'com ele bloqueado, a Loja, o Xbox e o Minecraft não instalam nem atualizam, e as definições do Defender podem atrasar.'; Fora = ''; Junto = @(); Servicos = @([pscustomobject]@{ Nome = 'wuauserv'; P10 = 'demand'; P11 = 'demand' }, [pscustomobject]@{ Nome = 'WaaSMedicSvc'; P10 = 'demand'; P11 = 'demand' }) },
    [pscustomobject]@{ Uid = 'reg:dados_opcionais'; Id = 'dados_opcionais'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Dados de diagnóstico opcionais'; Dica = 'Fica só o diagnóstico obrigatório, o mínimo que o Windows Pro permite.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Nome = 'AllowTelemetry'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:aviso_diagnostico'; Id = 'aviso_diagnostico'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Avisos de mudança no diagnóstico'; Dica = 'Some o aviso que aparece quando o nível de diagnóstico muda.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Nome = 'DisableTelemetryOptInChangeNotification'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:onesettings'; Id = 'onesettings'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Configurações remotas da Microsoft (OneSettings)'; Dica = 'O Windows deixa de baixar ajustes remotos da Microsoft. Pode atrasar correções que chegam por esse canal.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Nome = 'DisableOneSettingsDownloads'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:despejo'; Id = 'despejo'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Envio completo da memória em travamentos'; Dica = 'Os relatórios de travamento passam a levar só um resumo da memória.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Nome = 'LimitDumpCollection'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:logs_diagnostico'; Id = 'logs_diagnostico'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Coleta de logs extras de diagnóstico'; Dica = 'O Windows não junta registros a mais para enviar à Microsoft.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Nome = 'LimitDiagnosticLogCollection'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:comentarios'; Id = 'comentarios'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Pedidos de avaliação e comentários'; Dica = 'Param as perguntas do tipo "o que você acha do Windows?".'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Nome = 'DoNotShowFeedbackNotifications'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\Siuf\Rules'; Nome = 'NumberOfSIUFInPeriod'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'registro'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:ceip'; Id = 'ceip'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Programa de Aperfeiçoamento (CEIP)'; Dica = 'Coleta de uso do Windows enviada à Microsoft.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\SQMClient\Windows'; Nome = 'CEIPEnable'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:telemetria_apps'; Id = 'telemetria_apps'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Telemetria de aplicativos'; Dica = 'Rastreamento de como os programas usam o Windows.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Nome = 'AITEnable'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:inventario'; Id = 'inventario'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Inventário de programas e drivers'; Dica = 'Lista de programas, arquivos e drivers enviada para análise de compatibilidade.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Nome = 'DisableInventory'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:gravador_passos'; Id = 'gravador_passos'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Gravador de Passos'; Dica = 'Ferramenta que registra cliques e telas para relatórios. Em desuso.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Nome = 'DisableUAR'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:amostragem_api'; Id = 'amostragem_api'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Amostragem de chamadas dos programas'; Dica = 'Registro das funções do Windows que cada programa usa.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Nome = 'DisableAPISamping'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:pegada_app'; Id = 'pegada_app'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Monitoramento de arquivos usados pelos programas'; Dica = 'Registro de arquivos e chaves que cada programa acessa.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Nome = 'DisableApplicationFootprint'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:compat_backup'; Id = 'compat_backup'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Varredura de compatibilidade do backup'; Dica = 'Checagem dos programas incluídos no backup do Windows.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Nome = 'DisableWin32AppBackup'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:rastreio_instalacao'; Id = 'rastreio_instalacao'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Rastreamento de instalações'; Dica = 'Registro das instalações de programas para diagnóstico.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Nome = 'DisableInstallTracing'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:experiencias'; Id = 'experiencias'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Experiências personalizadas com seus dados'; Dica = 'Dicas e anúncios montados a partir do seu diagnóstico.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Nome = 'DisableTailoredExperiencesWithDiagnosticData'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Privacy'; Nome = 'TailoredExperiencesWithDiagnosticDataEnabled'; Tipo = 'DWord'; Valor = 0; Padrao = 1; Fonte = 'registro'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:id_anuncio'; Id = 'id_anuncio'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'ID de anúncio'; Dica = 'Identificador que os apps usam para mostrar anúncio personalizado.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo'; Nome = 'DisabledByGroupPolicy'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\AdvertisingInfo'; Nome = 'Enabled'; Tipo = 'DWord'; Valor = 0; Padrao = 1; Fonte = 'registro'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:digitacao'; Id = 'digitacao'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Envio do que você digita e escreve'; Dica = 'Amostras de digitação e escrita à mão enviadas à Microsoft.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\TextInput'; Nome = 'AllowLinguisticDataCollection'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:aprendizado'; Id = 'aprendizado'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Aprendizado com a sua digitação'; Dica = 'Coleta do que você digita e escreve para personalizar o reconhecimento.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\InputPersonalization'; Nome = 'RestrictImplicitTextCollection'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\InputPersonalization'; Nome = 'RestrictImplicitInkCollection'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\InputPersonalization'; Nome = 'RestrictImplicitTextCollection'; Tipo = 'DWord'; Valor = 1; Padrao = 0; Fonte = 'registro'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\InputPersonalization'; Nome = 'RestrictImplicitInkCollection'; Tipo = 'DWord'; Valor = 1; Padrao = 0; Fonte = 'registro'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:contatos_dicionario'; Id = 'contatos_dicionario'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Uso dos contatos no dicionário'; Dica = 'O dicionário pessoal deixa de ler os seus contatos.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\InputPersonalization\TrainedDataStore'; Nome = 'HarvestContacts'; Tipo = 'DWord'; Valor = 0; Padrao = 1; Fonte = 'registro'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:manuscrito'; Id = 'manuscrito'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Envio de dados de escrita à mão'; Dica = 'Compartilhamento e relatórios de erro da escrita com caneta.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\TabletPC'; Nome = 'PreventHandwritingDataSharing'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\HandwritingErrorReports'; Nome = 'PreventHandwritingErrorReports'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:relatorio_erros'; Id = 'relatorio_erros'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Relatório de erros do Windows'; Dica = 'Os travamentos deixam de ser enviados à Microsoft. O Monitor de Confiabilidade continua mostrando as falhas.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting'; Nome = 'Disabled'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:erros_dados_extras'; Id = 'erros_dados_extras'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Dados extras nos relatórios de erro'; Dica = 'Recusa os pedidos de mais dados depois de um relatório.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting'; Nome = 'DontSendAdditionalData'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:erros_automatico'; Id = 'erros_automatico'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Envio automático de relatórios de erro'; Dica = 'Se o relatório de erros estiver ligado, o Windows pergunta antes de enviar.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting\Consent'; Nome = 'DefaultConsent'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:erros_log'; Id = 'erros_log'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Registro dos travamentos no Visualizador de Eventos'; Dica = 'Se um jogo travar e você quiser investigar o motivo, reative esta opção.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting'; Nome = 'LoggingDisabled'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:relatorio_drivers'; Id = 'relatorio_drivers'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Relatórios sobre drivers'; Dica = 'Avisos à Microsoft quando um driver genérico é instalado.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeviceInstall\Settings'; Nome = 'DisableSendGenericDriverNotFoundToWER'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeviceInstall\Settings'; Nome = 'DisableSendRequestAdditionalSoftwareToWER'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:links_eventos'; Id = 'links_eventos'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Links de ajuda do Visualizador de Eventos'; Dica = 'O Visualizador de Eventos deixa de mandar dados ao abrir a ajuda online.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\EventViewer'; Nome = 'MicrosoftEventVwrDisableLinks'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:kms'; Id = 'kms'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Envio de dados de ativação (KMS)'; Dica = 'Só vale para ativação de empresa. A sua ativação do Windows não muda.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\CurrentVersion\Software Protection Platform'; Nome = 'NoGenTicket'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:rastreio_uso'; Id = 'rastreio_uso'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Rastreamento do uso do menu e dos programas'; Dica = 'O Windows não conta quais programas você abre mais.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Nome = 'NoInstrumentation'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:perftrack'; Id = 'perftrack'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'PerfTrack (medição de desempenho)'; Dica = 'Registro de eventos de resposta do sistema.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WDI\{9c5a40da-b965-4fc3-8781-88dd50a6299d}'; Nome = 'ScenarioExecutionEnabled'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:p_localizacao'; Id = 'p_localizacao'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Localização'; Dica = 'Vale só para apps da Loja; jogos, OBS, Brave e programas comuns não mudam.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsAccessLocation'; Tipo = 'DWord'; Valor = 2; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:p_contatos'; Id = 'p_contatos'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Contatos'; Dica = 'Vale só para apps da Loja; jogos, OBS, Brave e programas comuns não mudam.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsAccessContacts'; Tipo = 'DWord'; Valor = 2; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:p_conta'; Id = 'p_conta'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Nome e foto da conta'; Dica = 'Vale só para apps da Loja; jogos, OBS, Brave e programas comuns não mudam.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsAccessAccountInfo'; Tipo = 'DWord'; Valor = 2; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:p_calendario'; Id = 'p_calendario'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Calendário'; Dica = 'Vale só para apps da Loja; jogos, OBS, Brave e programas comuns não mudam.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsAccessCalendar'; Tipo = 'DWord'; Valor = 2; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:p_email'; Id = 'p_email'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'E-mail'; Dica = 'Vale só para apps da Loja; jogos, OBS, Brave e programas comuns não mudam.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsAccessEmail'; Tipo = 'DWord'; Valor = 2; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:p_mensagens'; Id = 'p_mensagens'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Mensagens (SMS)'; Dica = 'Vale só para apps da Loja; jogos, OBS, Brave e programas comuns não mudam.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsAccessMessaging'; Tipo = 'DWord'; Valor = 2; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:p_chamadas'; Id = 'p_chamadas'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Fazer chamadas telefônicas'; Dica = 'Vale só para apps da Loja; jogos, OBS, Brave e programas comuns não mudam.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsAccessPhone'; Tipo = 'DWord'; Valor = 2; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:p_historico_chamadas'; Id = 'p_historico_chamadas'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Histórico de chamadas'; Dica = 'Vale só para apps da Loja; jogos, OBS, Brave e programas comuns não mudam.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsAccessCallHistory'; Tipo = 'DWord'; Valor = 2; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:p_tarefas'; Id = 'p_tarefas'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Tarefas e lembretes'; Dica = 'Vale só para apps da Loja; jogos, OBS, Brave e programas comuns não mudam.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsAccessTasks'; Tipo = 'DWord'; Valor = 2; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:p_diagnostico'; Id = 'p_diagnostico'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Diagnóstico de outros apps'; Dica = 'Vale só para apps da Loja; jogos, OBS, Brave e programas comuns não mudam.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsGetDiagnosticInfo'; Tipo = 'DWord'; Valor = 2; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:p_voz'; Id = 'p_voz'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Ativação por voz'; Dica = 'Vale só para apps da Loja; jogos, OBS, Brave e programas comuns não mudam.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsActivateWithVoice'; Tipo = 'DWord'; Valor = 2; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:p_voz_bloqueado'; Id = 'p_voz_bloqueado'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Ativação por voz com o PC bloqueado'; Dica = 'Vale só para apps da Loja; jogos, OBS, Brave e programas comuns não mudam.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsActivateWithVoiceAboveLock'; Tipo = 'DWord'; Valor = 2; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:p_segundo_plano'; Id = 'p_segundo_plano'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Rodar em segundo plano'; Dica = 'Economiza memória. Apps da Loja, como WhatsApp e Xbox, só avisam ou baixam com a janela aberta.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsRunInBackground'; Tipo = 'DWord'; Valor = 2; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:p_ia'; Id = 'p_ia'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Modelos de IA do Windows'; Dica = 'Vale só para apps da Loja; jogos, OBS, Brave e programas comuns não mudam.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsAccessSystemAIModels'; Tipo = 'DWord'; Valor = 2; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:p_movimento'; Id = 'p_movimento'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Sensores de movimento'; Dica = 'Vale só para apps da Loja; jogos, OBS, Brave e programas comuns não mudam.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsAccessMotion'; Tipo = 'DWord'; Valor = 2; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:p_movimento_plano'; Id = 'p_movimento_plano'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Movimentos em segundo plano (realidade mista)'; Dica = 'Vale só para apps da Loja; jogos, OBS, Brave e programas comuns não mudam.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsAccessBackgroundSpatialPerception'; Tipo = 'DWord'; Valor = 2; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:p_presenca'; Id = 'p_presenca'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Sensor de presença'; Dica = 'Vale só para apps da Loja; jogos, OBS, Brave e programas comuns não mudam.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsAccessHumanPresence'; Tipo = 'DWord'; Valor = 2; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:p_olhos'; Id = 'p_olhos'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Rastreamento dos olhos'; Dica = 'Vale só para apps da Loja; jogos, OBS, Brave e programas comuns não mudam.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsAccessGazeInput'; Tipo = 'DWord'; Valor = 2; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:web'; Id = 'web'; Aba = 'pesquisa'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Resultados da web na pesquisa'; Dica = 'A busca do menu Iniciar mostra só o que está no PC, sem Bing.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Policies\Microsoft\Windows\Explorer'; Nome = 'DisableSearchBoxSuggestions'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Nome = 'DisableWebSearch'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Nome = 'ConnectedSearchUseWeb'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:destaques'; Id = 'destaques'; Aba = 'pesquisa'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Destaques da pesquisa'; Dica = 'Imagens e notícias do dia na tela de busca.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Nome = 'EnableDynamicContentInWSB'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:historico_pesquisa'; Id = 'historico_pesquisa'; Aba = 'pesquisa'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Histórico da pesquisa'; Dica = 'As buscas que você faz não ficam guardadas.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Policies\Microsoft\Windows\Explorer'; Nome = 'DisableSearchHistory'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:pesquisa_nuvem'; Id = 'pesquisa_nuvem'; Aba = 'pesquisa'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Pesquisa no OneDrive e no SharePoint'; Dica = 'A busca não procura nas suas contas da nuvem.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Nome = 'AllowCloudSearch'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:pesquisa_local'; Id = 'pesquisa_local'; Aba = 'pesquisa'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Localização na pesquisa'; Dica = 'A busca não usa onde você está.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Nome = 'AllowSearchToUseLocation'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:pesquisa_dados'; Id = 'pesquisa_dados'; Aba = 'pesquisa'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Compartilhamento de dados na pesquisa'; Dica = 'Envia o mínimo de dados junto com a busca.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Nome = 'ConnectedSearchPrivacy'; Tipo = 'DWord'; Valor = 3; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:cortana_politica'; Id = 'cortana_politica'; Aba = 'pesquisa'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Cortana'; Dica = 'Assistente antiga, já encerrada pela Microsoft. Impede que volte.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Nome = 'AllowCortana'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Nome = 'AllowCortanaAboveLock'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:caixa_pesquisa'; Id = 'caixa_pesquisa'; Aba = 'pesquisa'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Caixa de pesquisa na barra de tarefas'; Dica = 'Fica só o ícone. Para buscar, aperte a tecla Windows e digite.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Nome = 'SearchOnTaskbarMode'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:indice_bateria'; Id = 'indice_bateria'; Aba = 'pesquisa'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Indexação usando a bateria'; Dica = 'O indexador de arquivos só trabalha na tomada.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Nome = 'PreventIndexOnBattery'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:indice_remoto'; Id = 'indice_remoto'; Aba = 'pesquisa'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Consulta do índice por outros PCs'; Dica = 'Outros computadores da rede não consultam seus arquivos.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Nome = 'PreventRemoteQueries'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:indice_espaco'; Id = 'indice_espaco'; Aba = 'pesquisa'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Indexação com menos de 5 GB livres'; Dica = 'O indexador para quando o disco está quase cheio.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Nome = 'PreventIndexingLowDiskSpaceMB'; Tipo = 'DWord'; Valor = 5000; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:indice_idioma'; Id = 'indice_idioma'; Aba = 'pesquisa'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Detecção de idioma na indexação'; Dica = 'O indexador não tenta adivinhar o idioma dos documentos.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Nome = 'AlwaysUseAutoLangDetection'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:copilot_politica'; Id = 'copilot_politica'; Aba = 'pesquisa'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Copilot instalado pelo Windows'; Dica = 'Pede ao Windows para remover o app Copilot sozinho quando ele não é usado.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Nome = 'RemoveMicrosoftCopilotApp'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:click_to_do'; Id = 'click_to_do'; Aba = 'pesquisa'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Click to Do (IA na tela)'; Dica = 'Análise da tela por IA, em PCs Copilot+.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Nome = 'DisableClickToDo'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:ia_configuracoes'; Id = 'ia_configuracoes'; Aba = 'pesquisa'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Pesquisa por IA nas Configurações'; Dica = 'Busca em linguagem natural dentro das Configurações.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Nome = 'DisableSettingsAgent'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:paint_cocriador'; Id = 'paint_cocriador'; Aba = 'pesquisa'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Cocriador do Paint'; Dica = 'Só tira o botão de IA; o Paint continua normal.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint'; Nome = 'DisableCocreator'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:paint_imagens'; Id = 'paint_imagens'; Aba = 'pesquisa'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Criador de Imagens do Paint'; Dica = 'Só tira o botão de IA; o Paint continua normal.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint'; Nome = 'DisableImageCreator'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:paint_preenchimento'; Id = 'paint_preenchimento'; Aba = 'pesquisa'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Preenchimento generativo do Paint'; Dica = 'Só tira o botão de IA; o Paint continua normal.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint'; Nome = 'DisableGenerativeFill'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:fala_online'; Id = 'fala_online'; Aba = 'pesquisa'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Reconhecimento de fala pela internet'; Dica = 'O ditado por voz (Windows + H) para de funcionar. O microfone em jogos e no OBS não muda.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\InputPersonalization'; Nome = 'AllowInputPersonalization'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:modelos_voz'; Id = 'modelos_voz'; Aba = 'pesquisa'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Atualização dos modelos de voz'; Dica = 'O Windows não baixa novos modelos de fala em segundo plano.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Speech'; Nome = 'AllowSpeechModelUpdate'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:wu_automatico'; Id = 'wu_automatico'; Aba = 'atualizacoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Atualizações automáticas do Windows'; Dica = 'O Windows não procura nem baixa sozinho. A trava completa fica na aba Serviços, em Windows Update.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; Nome = 'NoAutoUpdate'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:wu_versao'; Id = 'wu_versao'; Aba = 'atualizacoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Troca automática de versão do Windows'; Dica = 'O Windows fica na versão atual e não pula para a próxima sozinho.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Nome = 'TargetReleaseVersion'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Nome = 'ProductVersion'; Tipo = 'String'; Valor = 'versao'; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Nome = 'TargetReleaseVersionInfo'; Tipo = 'String'; Valor = 'versao'; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:wu_drivers'; Id = 'wu_drivers'; Aba = 'atualizacoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Drivers pelo Windows Update'; Dica = 'O Windows não troca os seus drivers da NVIDIA e da Intel pelos dele.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Nome = 'ExcludeWUDriversInQualityUpdate'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:wu_drivers_novos'; Id = 'wu_drivers_novos'; Aba = 'atualizacoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Busca de driver ao conectar aparelho novo'; Dica = 'Ao ligar um aparelho novo, o Windows não procura driver na internet. Se algum aparelho não funcionar, reative.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DriverSearching'; Nome = 'SearchOrderConfig'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:metadados'; Id = 'metadados'; Aba = 'atualizacoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Apps e ícones de fabricantes'; Dica = 'Nada é baixado sozinho quando você conecta mouse, fone ou controle.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Device Metadata'; Nome = 'PreventDeviceMetadataFromNetwork'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:wu_reinicio'; Id = 'wu_reinicio'; Aba = 'atualizacoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Reinício automático com você logado'; Dica = 'O Windows nunca reinicia sozinho enquanto você usa o PC.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; Nome = 'NoAutoRebootWithLoggedOnUsers'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:wu_horario'; Id = 'wu_horario'; Aba = 'atualizacoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Reinício para atualizar entre 8h e 2h'; Dica = 'Define o horário ativo das 8h às 2h, quando o Windows não pode reiniciar.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Nome = 'SetActiveHours'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Nome = 'ActiveHoursStart'; Tipo = 'DWord'; Valor = 8; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Nome = 'ActiveHoursEnd'; Tipo = 'DWord'; Valor = 2; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Nome = 'SetActiveHoursMaxRange'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Nome = 'ActiveHoursMaxRange'; Tipo = 'DWord'; Valor = 18; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:wu_avisos'; Id = 'wu_avisos'; Aba = 'atualizacoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Notificações do Windows Update'; Dica = 'Sem avisos de atualização. Confira por conta própria de vez em quando.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Nome = 'SetUpdateNotificationLevel'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Nome = 'UpdateNotificationLevel'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:wu_acordar'; Id = 'wu_acordar'; Aba = 'atualizacoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Windows Update acordar o notebook'; Dica = 'O notebook não liga sozinho para atualizar.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Nome = 'AUPowerManagement'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:wu_p2p'; Id = 'wu_p2p'; Aba = 'atualizacoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Envio de atualizações para outros PCs'; Dica = 'Seu PC não usa a sua internet para mandar atualização aos outros.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization'; Nome = 'DODownloadMode'; Tipo = 'DWord'; Valor = 99; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:wu_banda'; Id = 'wu_banda'; Aba = 'atualizacoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Downloads do Windows usando toda a internet'; Dica = 'Limita os downloads em segundo plano a 50% da conexão.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization'; Nome = 'DOPercentageMaxBackgroundBandwidth'; Tipo = 'DWord'; Valor = 50; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:loja_automatica'; Id = 'loja_automatica'; Aba = 'atualizacoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Atualização automática dos apps da Loja'; Dica = 'Atualize Minecraft e Xbox pela Biblioteca da Loja quando quiser.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\WindowsStore'; Nome = 'AutoDownload'; Tipo = 'DWord'; Valor = 2; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:loja_distancia'; Id = 'loja_distancia'; Aba = 'atualizacoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Instalação de apps a distância'; Dica = 'Ninguém manda instalar app neste PC pelo site da Loja.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\PushToInstall'; Nome = 'DisablePushToInstall'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:arquivamento'; Id = 'arquivamento'; Aba = 'atualizacoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Arquivamento de apps pouco usados'; Dica = 'O Windows não apaga os arquivos de apps da Loja que você usa pouco.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Appx'; Nome = 'AllowAutomaticAppArchiving'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:mapas_automatico'; Id = 'mapas_automatico'; Aba = 'atualizacoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Atualização automática dos mapas offline'; Dica = 'Nada de mapas baixados em segundo plano.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Maps'; Nome = 'AutoDownloadAndUpdateMapData'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:mapas_trafego'; Id = 'mapas_trafego'; Aba = 'atualizacoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Tráfego da página de mapas offline'; Dica = 'A página de mapas das Configurações não usa a internet sozinha.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Maps'; Nome = 'AllowUntriggeredNetworkTrafficOnSettingsPage'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:toasts'; Id = 'toasts'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Notificações dos aplicativos na tela'; Dica = 'Avisos críticos da Segurança do Windows, do Firewall e de reinício continuam.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Policies\Microsoft\Windows\CurrentVersion\PushNotifications'; Nome = 'NoToastApplicationNotification'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'notificacoes'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:toasts_bloqueio'; Id = 'toasts_bloqueio'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Notificações na tela de bloqueio'; Dica = 'Nada aparece com o PC bloqueado.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Policies\Microsoft\Windows\CurrentVersion\PushNotifications'; Nome = 'NoToastApplicationNotificationOnLockScreen'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Nome = 'DisableLockScreenAppNotifications'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:espelhamento'; Id = 'espelhamento'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Espelhamento de notificações'; Dica = 'As notificações deste PC não aparecem em outros aparelhos.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Policies\Microsoft\Windows\CurrentVersion\PushNotifications'; Nome = 'DisallowNotificationMirroring'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:baloes'; Id = 'baloes'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Balões antigos perto do relógio'; Dica = 'Avisos no formato antigo do Windows.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Nome = 'TaskbarNoNotification'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'notificacoes'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:baloes_recursos'; Id = 'baloes_recursos'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Balões que anunciam recursos'; Dica = 'Propaganda de recursos do próprio Windows.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Policies\Microsoft\Windows\Explorer'; Nome = 'NoBalloonFeatureAdvertisements'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:contadores'; Id = 'contadores'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Contadores nos ícones da barra'; Dica = 'Os números de mensagens em cima dos ícones.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Nome = 'TaskbarBadges'; Tipo = 'DWord'; Valor = 0; Padrao = 1; Fonte = 'notificacoes'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:resumo_antivirus'; Id = 'resumo_antivirus'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Resumos do antivírus'; Dica = 'Some o "nenhuma ameaça encontrada". O aviso de ameaça de verdade continua.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender Security Center\Notifications'; Nome = 'DisableEnhancedNotifications'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Reporting'; Nome = 'DisableEnhancedNotifications'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'notificacoes'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:avisos_conta'; Id = 'avisos_conta'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Avisos da conta Microsoft no Iniciar'; Dica = 'Pedidos para fazer backup, assinar ou completar a conta.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Policies\Microsoft\Windows\CurrentVersion\AccountNotifications'; Nome = 'DisableAccountNotifications'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Nome = 'Start_AccountNotifications'; Tipo = 'DWord'; Valor = 0; Padrao = 1; Fonte = 'registro'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:sugeridas'; Id = 'sugeridas'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Notificações sugeridas'; Dica = 'Notificações com sugestões do próprio Windows.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Notifications\Settings\Windows.SystemToast.Suggested'; Nome = 'Enabled'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'notificacoes'; Win = 'Win11'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:sugestao_desligar'; Id = 'sugestao_desligar'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Sugestões para desligar notificações'; Dica = 'O Windows perguntando se você quer silenciar um app.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Notifications\Settings\Windows.ActionCenter.SmartOptOut'; Nome = 'Enabled'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'notificacoes'; Win = 'Win11'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:acoes_copiar'; Id = 'acoes_copiar'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Ações sugeridas ao copiar'; Dica = 'O balão que aparece ao copiar datas e telefones.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\SmartActionPlatform\SmartClipboard'; Nome = 'Disabled'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'notificacoes'; Win = 'Win11'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:dica_gamebar'; Id = 'dica_gamebar'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Dica da Game Bar ao abrir um jogo'; Dica = 'O aviso "pressione Win + G". A Game Bar continua funcionando.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\GameBar'; Nome = 'ShowStartupPanel'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'notificacoes'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:novo_app'; Id = 'novo_app'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Aviso de novo app instalado'; Dica = 'O "você tem novos apps que podem abrir este arquivo".'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer'; Nome = 'NoNewAppAlert'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:apps_sugeridos'; Id = 'apps_sugeridos'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Instalação automática de apps sugeridos'; Dica = 'Jogos e apps de propaganda que se instalam sozinhos.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Nome = 'DisableWindowsConsumerFeatures'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Nome = 'SilentInstalledAppsEnabled'; Tipo = 'DWord'; Valor = 0; Padrao = 1; Fonte = 'registro'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:sugestoes_iniciar'; Id = 'sugestoes_iniciar'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Sugestões no menu Iniciar'; Dica = 'Apps e dicas recomendados no Iniciar.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Nome = 'SystemPaneSuggestionsEnabled'; Tipo = 'DWord'; Valor = 0; Padrao = 1; Fonte = 'registro'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Nome = 'Start_IrisRecommendations'; Tipo = 'DWord'; Valor = 0; Padrao = 1; Fonte = 'registro'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:dicas'; Id = 'dicas'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Dicas e truques do Windows'; Dica = 'Balões de "você sabia?".'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Nome = 'DisableSoftLanding'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Nome = 'SoftLandingEnabled'; Tipo = 'DWord'; Valor = 0; Padrao = 1; Fonte = 'registro'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Nome = 'SubscribedContent-338389Enabled'; Tipo = 'DWord'; Valor = 0; Padrao = 1; Fonte = 'registro'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:sugestoes_config'; Id = 'sugestoes_config'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Conteúdo sugerido nas Configurações'; Dica = 'Propaganda dentro do app Configurações.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Nome = 'SubscribedContent-338393Enabled'; Tipo = 'DWord'; Valor = 0; Padrao = 1; Fonte = 'registro'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Nome = 'SubscribedContent-353694Enabled'; Tipo = 'DWord'; Valor = 0; Padrao = 1; Fonte = 'registro'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Nome = 'SubscribedContent-353696Enabled'; Tipo = 'DWord'; Valor = 0; Padrao = 1; Fonte = 'registro'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:boas_vindas'; Id = 'boas_vindas'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Tela de boas-vindas após atualizações'; Dica = 'A tela que mostra as novidades depois de atualizar.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Nome = 'SubscribedContent-310093Enabled'; Tipo = 'DWord'; Valor = 0; Padrao = 1; Fonte = 'registro'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:concluir_config'; Id = 'concluir_config'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Tela de concluir a configuração do PC'; Dica = 'O "vamos terminar de configurar o seu PC".'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\UserProfileEngagement'; Nome = 'ScoobeSystemSettingEnabled'; Tipo = 'DWord'; Valor = 0; Padrao = 1; Fonte = 'registro'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:conteudo_nuvem'; Id = 'conteudo_nuvem'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Conteúdo da nuvem no Iniciar e na barra'; Dica = 'Ícones e layout baixados da Microsoft.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Nome = 'DisableCloudOptimizedContent'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:conteudo_conta'; Id = 'conteudo_conta'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Conteúdo sobre a sua conta Microsoft'; Dica = 'Avisos montados a partir da sua conta.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Nome = 'DisableConsumerAccountStateContent'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:terceiros'; Id = 'terceiros'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Sugestões de terceiros no Destaque do Windows'; Dica = 'Propaganda de outras empresas na tela de bloqueio.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Nome = 'DisableThirdPartySuggestions'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:sugestoes_ink'; Id = 'sugestoes_ink'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Sugestões de apps no Windows Ink'; Dica = 'Propaganda de apps para caneta.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\WindowsInkWorkspace'; Nome = 'AllowSuggestedAppsInWindowsInkWorkspace'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:widgets'; Id = 'widgets'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Widgets e notícias na barra'; Dica = 'O painel de clima e notícias, que roda em segundo plano.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh'; Nome = 'AllowNewsAndInterests'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Win11'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Feeds'; Nome = 'EnableFeeds'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Win10'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:extensoes'; Id = 'extensoes'; Aba = 'explorador'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Esconder a extensão dos arquivos'; Dica = 'Desativado, você vê .exe, .bat e .jpg no nome. Ajuda a perceber vírus disfarçado.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Nome = 'HideFileExt'; Tipo = 'DWord'; Valor = 0; Padrao = 1; Fonte = 'registro'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:abrir_inicio'; Id = 'abrir_inicio'; Aba = 'explorador'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Explorador abrir na página Início'; Dica = 'Desativado, ele abre direto em Este Computador.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Nome = 'LaunchTo'; Tipo = 'DWord'; Valor = 1; Padrao = 2; Fonte = 'registro'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:recomendados'; Id = 'recomendados'; Aba = 'explorador'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Arquivos da nuvem na página Início'; Dica = 'O Explorador não busca arquivos recomendados na sua conta.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer'; Nome = 'DisableGraphRecentItems'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:propaganda_sync'; Id = 'propaganda_sync'; Aba = 'explorador'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Propaganda do OneDrive no Explorador'; Dica = 'Anúncios de armazenamento em nuvem dentro das pastas.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Nome = 'ShowSyncProviderNotifications'; Tipo = 'DWord'; Valor = 0; Padrao = 1; Fonte = 'registro'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:recentes'; Id = 'recentes'; Aba = 'explorador'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Histórico de arquivos recentes'; Dica = 'Some a lista de recentes no Iniciar, no Explorador e nos ícones da barra.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Nome = 'NoRecentDocsHistory'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Nome = 'ClearRecentDocsOnExit'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:mais_usados'; Id = 'mais_usados'; Aba = 'explorador'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Lista de mais usados no Iniciar'; Dica = 'Some a lista dos programas que você mais abre.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer'; Nome = 'ShowOrHideMostUsedApps'; Tipo = 'DWord'; Valor = 2; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:adicionados'; Id = 'adicionados'; Aba = 'explorador'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Lista de adicionados recentemente no Iniciar'; Dica = 'Some a lista dos programas recém-instalados.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer'; Nome = 'HideRecentlyAddedApps'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:visao_tarefas'; Id = 'visao_tarefas'; Aba = 'explorador'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Botão Visão de Tarefas'; Dica = 'Some o botão. O atalho Windows + Tab continua.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer'; Nome = 'HideTaskViewButton'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:animacoes'; Id = 'animacoes'; Aba = 'explorador'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Animações de janelas e controles'; Dica = 'Menus e janelas abrem sem efeito, mais direto.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Nome = 'TurnOffSPIAnimations'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:animacoes_barra'; Id = 'animacoes_barra'; Aba = 'explorador'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Animações da barra de tarefas'; Dica = 'Os ícones da barra param de se mexer.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Nome = 'TaskbarAnimations'; Tipo = 'DWord'; Valor = 0; Padrao = 1; Fonte = 'registro'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:loja_abrir'; Id = 'loja_abrir'; Aba = 'explorador'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Sugestão de procurar app na Loja'; Dica = 'Some ao abrir um arquivo desconhecido. A Loja continua funcionando.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer'; Nome = 'NoUseStoreOpenWith'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:windows_ink'; Id = 'windows_ink'; Aba = 'explorador'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Espaço de Trabalho do Windows Ink'; Dica = 'Área para caneta. O seu notebook não tem caneta.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\WindowsInkWorkspace'; Nome = 'AllowWindowsInkWorkspace'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:animacao_login'; Id = 'animacao_login'; Aba = 'explorador'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Animação do primeiro login'; Dica = 'O "Olá, estamos preparando tudo" de usuário novo.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Nome = 'EnableFirstLogonAnimation'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:desfoque_login'; Id = 'desfoque_login'; Aba = 'explorador'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Desfoque na tela de entrada'; Dica = 'O fundo da tela de login fica nítido.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Nome = 'DisableAcrylicBackgroundOnLogon'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:sincronizacao'; Id = 'sincronizacao'; Aba = 'conta'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Sincronização das configurações'; Dica = 'Temas, senhas e preferências não vão para a conta Microsoft.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\SettingSync'; Nome = 'DisableSettingSync'; Tipo = 'DWord'; Valor = 2; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\SettingSync'; Nome = 'DisableSettingSyncUserOverride'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:localizacao'; Id = 'localizacao'; Aba = 'conta'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Localização do Windows'; Dica = 'Sem ela, fuso horário automático, clima local e Localizar Meu Dispositivo não funcionam.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors'; Nome = 'DisableLocation'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors'; Nome = 'DisableLocationScripting'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors'; Nome = 'DisableWindowsLocationProvider'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:achar_dispositivo'; Id = 'achar_dispositivo'; Aba = 'conta'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Localizar Meu Dispositivo'; Dica = 'Serve para achar o notebook se for roubado. Reative se quiser essa segurança (precisa também da Localização).'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\FindMyDevice'; Nome = 'AllowFindMyDevice'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:onedrive_politica'; Id = 'onedrive_politica'; Aba = 'conta'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'OneDrive (sincronização)'; Dica = 'Desativado, o OneDrive não abre nem sincroniza. Os arquivos na nuvem ficam em onedrive.com.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\OneDrive'; Nome = 'DisableFileSyncNGSC'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:onedrive_trafego'; Id = 'onedrive_trafego'; Aba = 'conta'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Tráfego do OneDrive antes do login'; Dica = 'O OneDrive não usa a internet até você entrar nele.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Microsoft\OneDrive'; Nome = 'PreventNetworkTrafficPreUserSignIn'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:continuar'; Id = 'continuar'; Aba = 'conta'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Continuar em outro aparelho'; Dica = 'Também desliga o Compartilhar por Proximidade.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Nome = 'EnableCdp'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:celular'; Id = 'celular'; Aba = 'conta'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Ligação do PC com o celular'; Dica = 'O Vincular ao Celular para de funcionar.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Nome = 'EnableMmx'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:atividades'; Id = 'atividades'; Aba = 'conta'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Histórico de atividades'; Dica = 'O Windows não guarda nem envia o que você abre e faz.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Nome = 'EnableActivityFeed'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Nome = 'PublishUserActivities'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Nome = 'UploadUserActivities'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:area_transferencia'; Id = 'area_transferencia'; Aba = 'conta'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Área de transferência entre aparelhos'; Dica = 'O que você copia fica só neste PC. O Windows + V continua.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Nome = 'AllowCrossDeviceClipboard'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:sms_nuvem'; Id = 'sms_nuvem'; Aba = 'conta'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Backup de SMS na nuvem'; Dica = 'Para PCs com chip de celular.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Messaging'; Nome = 'AllowMessageSync'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:email_login'; Id = 'email_login'; Aba = 'conta'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'E-mail na tela de entrada'; Dica = 'A tela de login não mostra o seu e-mail.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Nome = 'BlockUserFromShowingAccountDetailsOnSignin'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:dados_conta_apps'; Id = 'dados_conta_apps'; Aba = 'conta'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Apps lerem seu nome e foto'; Dica = 'Apps da Loja não acessam os dados da sua conta.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Nome = 'AllowUserInfoAccess'; Tipo = 'DWord'; Valor = 2; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:entrada_automatica'; Id = 'entrada_automatica'; Aba = 'conta'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Entrada automática depois de reiniciar'; Dica = 'O Windows não entra sozinho na conta após uma atualização.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Nome = 'DisableAutomaticRestartSignOn'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'sistema:hibernacao'; Id = 'hibernacao'; Aba = 'sistema'; Tipo = 'hiber'; Estilo = 'desliga'; Nome = 'Hibernação'; Dica = 'Libera do SSD um arquivo quase do tamanho da memória. Suspender continua funcionando.'; Aviso = ''; Fora = ''; Junto = @() },
    [pscustomobject]@{ Uid = 'reg:ntfs'; Id = 'ntfs'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Registro do último acesso aos arquivos'; Dica = 'O Windows não grava a data toda vez que um arquivo é lido. Menos escrita no SSD.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem'; Nome = 'NtfsDisableLastAccessUpdate'; Tipo = 'DWord'; Valor = 1; Padrao = -2147483646; Fonte = 'disco'; Win = 'Ambos'; Chave = 'ntfs' }) },
    [pscustomobject]@{ Uid = 'reg:login'; Id = 'login'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Atraso dos programas ao entrar no Windows'; Dica = 'Os programas de inicialização abrem sem a espera artificial.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize'; Nome = 'StartupDelayInMSec'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'disco'; Win = 'Ambos'; Chave = 'login' }) },
    [pscustomobject]@{ Uid = 'reg:criptografia'; Id = 'criptografia'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Criptografia automática do dispositivo'; Dica = 'O Windows não liga a criptografia do disco sozinho.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SYSTEM\CurrentControlSet\Control\BitLocker'; Nome = 'PreventDeviceEncryption'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'criptografia'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:assistencia_politica'; Id = 'assistencia_politica'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Convites de Assistência Remota'; Dica = 'Ninguém controla o seu PC por convite. Golpistas usam esse acesso.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services'; Nome = 'fAllowToGetHelp'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services'; Nome = 'fAllowUnsolicited'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:desligamento_remoto'; Id = 'desligamento_remoto'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Desligamento remoto pela rede'; Dica = 'Interface antiga para desligar PCs a distância.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Nome = 'DisableShutdownNamedPipe'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:autorun'; Id = 'autorun'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Abertura automática de pendrives e discos'; Dica = 'Nada abre sozinho ao conectar um pendrive. Protege contra vírus.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Nome = 'NoAutorun'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Nome = 'NoDriveTypeAutoRun'; Tipo = 'DWord'; Valor = 255; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:autorun_celular'; Id = 'autorun_celular'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Abertura automática de celulares e câmeras'; Dica = 'Nada abre sozinho ao conectar o celular.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer'; Nome = 'NoAutoplayfornonVolume'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:pua'; Id = 'pua'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Entrada de adware sem bloqueio'; Dica = 'Desativado, o Defender bloqueia adware e programas indesejados. É proteção: deixe desativado.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender'; Nome = 'PUAProtection'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:manutencao_acordar'; Id = 'manutencao_acordar'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Manutenção acordar o notebook'; Dica = 'A manutenção continua com o PC ligado; só não tira o notebook da suspensão.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Task Scheduler\Maintenance'; Nome = 'WakeUp'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:assistente_compat'; Id = 'assistente_compat'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Assistente de Compatibilidade (avisos)'; Dica = 'O "este programa pode não ter sido instalado corretamente".'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Nome = 'DisablePCA'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:motor_compat'; Id = 'motor_compat'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Correções para programas antigos'; Dica = 'Se algum jogo ou programa antigo não abrir, reative esta opção.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Nome = 'DisableEngine'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:switchback'; Id = 'switchback'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'SwitchBack (modo antigo para programas velhos)'; Dica = 'Se algum jogo ou programa antigo não abrir, reative esta opção.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Nome = 'SbEnable'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:impressao_web'; Id = 'impressao_web'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Impressão e drivers de impressora pela internet'; Dica = 'Só importa se você imprime pela web.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Printers'; Nome = 'DisableHTTPPrinting'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Printers'; Nome = 'DisableWebPnPDownload'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:assistentes_web'; Id = 'assistentes_web'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Assistentes antigos de publicar e pedir fotos'; Dica = 'Assistentes antigos do Explorador, sem uso hoje.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Nome = 'NoPublishingWizard'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Nome = 'NoOnlinePrintsWizard'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Nome = 'NoWebServices'; Tipo = 'DWord'; Valor = 1; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:solucionador_online'; Id = 'solucionador_online'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Solucionadores de problemas online'; Dica = 'Os solucionadores do Windows não buscam conteúdo na internet.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\ScriptedDiagnosticsProvider\Policy'; Nome = 'EnableQueryRemoteServer'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:msdt'; Id = 'msdt'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Ferramenta de diagnóstico de suporte (MSDT)'; Dica = 'Ferramenta encerrada pela Microsoft e já usada em ataques.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\ScriptedDiagnosticsProvider\Policy'; Nome = 'DisableQueryRemoteServer'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WDI\{C295FBBA-FD47-46ac-8BEE-B1715EC634E5}'; Nome = 'ScenarioExecutionEnabled'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:solucao_automatica'; Id = 'solucao_automatica'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Solução automática de problemas'; Dica = 'O Windows não aplica correções sem perguntar.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Troubleshooting\AllowRecommendations'; Nome = 'TroubleshootingAllowRecommendations'; Tipo = 'DWord'; Valor = 5; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:diag_manutencao'; Id = 'diag_manutencao'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Diagnósticos agendados na manutenção'; Dica = 'Testes automáticos que rodam em segundo plano.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\ScheduledDiagnostics'; Nome = 'EnabledExecution'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:diag_inicializacao'; Id = 'diag_inicializacao'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Diagnóstico de lentidão ao ligar'; Dica = 'Só registra eventos; não corrige nada.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WDI\{67144949-5132-4859-8036-a737b43825d8}'; Nome = 'ScenarioExecutionEnabled'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WDI\{86432a0b-3c7d-4ddf-a89c-172faa90485d}'; Nome = 'ScenarioExecutionEnabled'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:diag_desligar'; Id = 'diag_desligar'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Diagnóstico de lentidão ao desligar'; Dica = 'Só registra eventos; não corrige nada.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WDI\{2698178D-FDAD-40AE-9D3C-1371703ADC5B}'; Nome = 'ScenarioExecutionEnabled'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:diag_suspender'; Id = 'diag_suspender'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Diagnóstico de lentidão ao suspender'; Dica = 'Só registra eventos; não corrige nada.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WDI\{ffc42108-4920-4acf-a4fc-8abdcc68ada4}'; Nome = 'ScenarioExecutionEnabled'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:diag_resposta'; Id = 'diag_resposta'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Diagnóstico de travadas da interface'; Dica = 'Só registra eventos; não corrige nada.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WDI\{a7a5847a-7511-4e4e-90b1-45ad2a002f51}'; Nome = 'ScenarioExecutionEnabled'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WDI\{186f47ef-626c-4670-800a-4a30756babad}'; Nome = 'ScenarioExecutionEnabled'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WDI\{ecfb03d1-58ee-4cc7-a1b5-9bc6febcb915}'; Nome = 'ScenarioExecutionEnabled'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'jogo:remoto'; Id = 'remoto'; Aba = 'sistema'; Tipo = 'jogo'; Estilo = 'desliga'; Nome = 'Área de Trabalho Remota e Assistência Remota'; Dica = 'Ninguém entra no seu PC a distância. É proteção: deixe desativado.'; Aviso = ''; Fora = ''; Junto = @('reg:assistencia_politica') },
    [pscustomobject]@{ Uid = 'tarefa:microsoft_compatibility_appraiser'; Id = 'microsoft_compatibility_appraiser'; Aba = 'tarefas'; Tipo = 'tarefa'; Estilo = 'desliga'; Nome = 'Avaliador de compatibilidade'; Dica = 'Vasculha programas e hardware para enviar à Microsoft. Costuma prender CPU e disco por minutos.'; Aviso = ''; Fora = ''; Junto = @(); Pasta = '\Microsoft\Windows\Application Experience\'; Tarefa = 'Microsoft Compatibility Appraiser' },
    [pscustomobject]@{ Uid = 'tarefa:microsoft_compatibility_appraiser_exp'; Id = 'microsoft_compatibility_appraiser_exp'; Aba = 'tarefas'; Tipo = 'tarefa'; Estilo = 'desliga'; Nome = 'Avaliador de compatibilidade (versão nova)'; Dica = 'O mesmo coletor, nas versões recentes do Windows 11.'; Aviso = ''; Fora = ''; Junto = @(); Pasta = '\Microsoft\Windows\Application Experience\'; Tarefa = 'Microsoft Compatibility Appraiser Exp' },
    [pscustomobject]@{ Uid = 'tarefa:marebackup'; Id = 'marebackup'; Aba = 'tarefas'; Tipo = 'tarefa'; Estilo = 'desliga'; Nome = 'Coleta de dados de programas'; Dica = 'Junta dados dos programas instalados.'; Aviso = ''; Fora = ''; Junto = @(); Pasta = '\Microsoft\Windows\Application Experience\'; Tarefa = 'MareBackup' },
    [pscustomobject]@{ Uid = 'tarefa:proxy'; Id = 'proxy'; Aba = 'tarefas'; Tipo = 'tarefa'; Estilo = 'desliga'; Nome = 'Dados do verificador de disco'; Dica = 'Envia dados de qualidade do verificador de disco.'; Aviso = ''; Fora = ''; Junto = @(); Pasta = '\Microsoft\Windows\Autochk\'; Tarefa = 'Proxy' },
    [pscustomobject]@{ Uid = 'tarefa:consolidator'; Id = 'consolidator'; Aba = 'tarefas'; Tipo = 'tarefa'; Estilo = 'desliga'; Nome = 'Envio do CEIP'; Dica = 'Junta e envia os dados do Programa de Aperfeiçoamento.'; Aviso = ''; Fora = ''; Junto = @(); Pasta = '\Microsoft\Windows\Customer Experience Improvement Program\'; Tarefa = 'Consolidator' },
    [pscustomobject]@{ Uid = 'tarefa:usbceip'; Id = 'usbceip'; Aba = 'tarefas'; Tipo = 'tarefa'; Estilo = 'desliga'; Nome = 'Dados de uso de USB'; Dica = 'Parte do Programa de Aperfeiçoamento.'; Aviso = ''; Fora = ''; Junto = @(); Pasta = '\Microsoft\Windows\Customer Experience Improvement Program\'; Tarefa = 'UsbCeip' },
    [pscustomobject]@{ Uid = 'tarefa:device'; Id = 'device'; Aba = 'tarefas'; Tipo = 'tarefa'; Estilo = 'desliga'; Nome = 'Coleta de dados do dispositivo'; Dica = 'Envia um retrato do hardware.'; Aviso = ''; Fora = ''; Junto = @(); Pasta = '\Microsoft\Windows\Device Information\'; Tarefa = 'Device' },
    [pscustomobject]@{ Uid = 'tarefa:device_user'; Id = 'device_user'; Aba = 'tarefas'; Tipo = 'tarefa'; Estilo = 'desliga'; Nome = 'Coleta de dados do dispositivo (usuário)'; Dica = 'O mesmo, por usuário.'; Aviso = ''; Fora = ''; Junto = @(); Pasta = '\Microsoft\Windows\Device Information\'; Tarefa = 'Device User' },
    [pscustomobject]@{ Uid = 'tarefa:microsoft_windows_diskdiagnosticdatacollector'; Id = 'microsoft_windows_diskdiagnosticdatacollector'; Aba = 'tarefas'; Tipo = 'tarefa'; Estilo = 'desliga'; Nome = 'Envio de dados do disco'; Dica = 'O aviso de falha do SSD é outra tarefa e continua.'; Aviso = ''; Fora = ''; Junto = @(); Pasta = '\Microsoft\Windows\DiskDiagnostic\'; Tarefa = 'Microsoft-Windows-DiskDiagnosticDataCollector' },
    [pscustomobject]@{ Uid = 'tarefa:dmclient'; Id = 'dmclient'; Aba = 'tarefas'; Tipo = 'tarefa'; Estilo = 'desliga'; Nome = 'Pesquisas de opinião'; Dica = 'Perguntas do Hub de Comentários.'; Aviso = ''; Fora = ''; Junto = @(); Pasta = '\Microsoft\Windows\Feedback\Siuf\'; Tarefa = 'DmClient' },
    [pscustomobject]@{ Uid = 'tarefa:dmclientonscenariodownload'; Id = 'dmclientonscenariodownload'; Aba = 'tarefas'; Tipo = 'tarefa'; Estilo = 'desliga'; Nome = 'Pesquisas de opinião (download)'; Dica = 'Baixa as perguntas do Hub de Comentários.'; Aviso = ''; Fora = ''; Junto = @(); Pasta = '\Microsoft\Windows\Feedback\Siuf\'; Tarefa = 'DmClientOnScenarioDownload' },
    [pscustomobject]@{ Uid = 'tarefa:mapstoasttask'; Id = 'mapstoasttask'; Aba = 'tarefas'; Tipo = 'tarefa'; Estilo = 'desliga'; Nome = 'Avisos do app Mapas'; Dica = 'Notificações do Mapas.'; Aviso = ''; Fora = ''; Junto = @(); Pasta = '\Microsoft\Windows\Maps\'; Tarefa = 'MapsToastTask' },
    [pscustomobject]@{ Uid = 'tarefa:mapsupdatetask'; Id = 'mapsupdatetask'; Aba = 'tarefas'; Tipo = 'tarefa'; Estilo = 'desliga'; Nome = 'Atualização de mapas offline'; Dica = 'Baixa mapas em segundo plano.'; Aviso = ''; Fora = ''; Junto = @(); Pasta = '\Microsoft\Windows\Maps\'; Tarefa = 'MapsUpdateTask' },
    [pscustomobject]@{ Uid = 'tarefa:cleanupofflinecontent'; Id = 'cleanupofflinecontent'; Aba = 'tarefas'; Tipo = 'tarefa'; Estilo = 'desliga'; Nome = 'Conteúdo do modo vitrine'; Dica = 'Demonstração para lojas.'; Aviso = ''; Fora = ''; Junto = @(); Pasta = '\Microsoft\Windows\RetailDemo\'; Tarefa = 'CleanupOfflineContent' },
    [pscustomobject]@{ Uid = 'tarefa:familysafetymonitor'; Id = 'familysafetymonitor'; Aba = 'tarefas'; Tipo = 'tarefa'; Estilo = 'desliga'; Nome = 'Controle dos pais (monitor)'; Dica = 'Regras de família da Microsoft.'; Aviso = ''; Fora = ''; Junto = @(); Pasta = '\Microsoft\Windows\Shell\'; Tarefa = 'FamilySafetyMonitor' },
    [pscustomobject]@{ Uid = 'tarefa:familysafetyrefreshtask'; Id = 'familysafetyrefreshtask'; Aba = 'tarefas'; Tipo = 'tarefa'; Estilo = 'desliga'; Nome = 'Controle dos pais (atualização)'; Dica = 'Regras de família da Microsoft.'; Aviso = ''; Fora = ''; Junto = @(); Pasta = '\Microsoft\Windows\Shell\'; Tarefa = 'FamilySafetyRefreshTask' },
    [pscustomobject]@{ Uid = 'tarefa:work_folders_logon_synchronization'; Id = 'work_folders_logon_synchronization'; Aba = 'tarefas'; Tipo = 'tarefa'; Estilo = 'desliga'; Nome = 'Pastas de Trabalho (ao entrar)'; Dica = 'Recurso de empresas.'; Aviso = ''; Fora = ''; Junto = @(); Pasta = '\Microsoft\Windows\Work Folders\'; Tarefa = 'Work Folders Logon Synchronization' },
    [pscustomobject]@{ Uid = 'tarefa:work_folders_maintenance_work'; Id = 'work_folders_maintenance_work'; Aba = 'tarefas'; Tipo = 'tarefa'; Estilo = 'desliga'; Nome = 'Pastas de Trabalho (manutenção)'; Dica = 'Recurso de empresas.'; Aviso = ''; Fora = ''; Junto = @(); Pasta = '\Microsoft\Windows\Work Folders\'; Tarefa = 'Work Folders Maintenance Work' },
    [pscustomobject]@{ Uid = 'tarefa:eduprintprov'; Id = 'eduprintprov'; Aba = 'tarefas'; Tipo = 'tarefa'; Estilo = 'desliga'; Nome = 'Impressoras de escola'; Dica = 'Recurso de escolas.'; Aviso = ''; Fora = ''; Junto = @(); Pasta = '\Microsoft\Windows\Printing\'; Tarefa = 'EduPrintProv' },
    [pscustomobject]@{ Uid = 'tarefa:mno_metadata_parser'; Id = 'mno_metadata_parser'; Aba = 'tarefas'; Tipo = 'tarefa'; Estilo = 'desliga'; Nome = 'Dados de operadora de celular'; Dica = 'Para PCs com chip.'; Aviso = ''; Fora = ''; Junto = @(); Pasta = '\Microsoft\Windows\Mobile Broadband Accounts\'; Tarefa = 'MNO Metadata Parser' },
    [pscustomobject]@{ Uid = 'tarefa:analyzesystem'; Id = 'analyzesystem'; Aba = 'tarefas'; Tipo = 'tarefa'; Estilo = 'desliga'; Nome = 'Análise de consumo de energia'; Dica = 'Gera um relatório de energia que ninguém lê.'; Aviso = ''; Fora = ''; Junto = @(); Pasta = '\Microsoft\Windows\Power Efficiency Diagnostics\'; Tarefa = 'AnalyzeSystem' },
    [pscustomobject]@{ Uid = 'tarefa:winsat'; Id = 'winsat'; Aba = 'tarefas'; Tipo = 'tarefa'; Estilo = 'desliga'; Nome = 'Avaliação de desempenho (WinSAT)'; Dica = 'Teste antigo de desempenho do Windows.'; Aviso = ''; Fora = ''; Junto = @(); Pasta = '\Microsoft\Windows\Maintenance\'; Tarefa = 'WinSAT' },
    [pscustomobject]@{ Uid = 'tarefa:nvtmrep'; Id = 'nvtmrep'; Aba = 'tarefas'; Tipo = 'tarefa'; Estilo = 'desliga'; Nome = 'Telemetria da NVIDIA'; Dica = 'Relatório de uso da NVIDIA. O driver e o app continuam normais.'; Aviso = ''; Fora = ''; Junto = @(); Pasta = '\'; Tarefa = 'NvTmRep_{B2FE1952-0186-46C3-BAEC-A80AA35AC5B8}' },
    [pscustomobject]@{ Uid = 'tarefa:nvtmreponlogon'; Id = 'nvtmreponlogon'; Aba = 'tarefas'; Tipo = 'tarefa'; Estilo = 'desliga'; Nome = 'Telemetria da NVIDIA (ao entrar)'; Dica = 'Relatório de uso da NVIDIA. O driver e o app continuam normais.'; Aviso = ''; Fora = ''; Junto = @(); Pasta = '\'; Tarefa = 'NvTmRepOnLogon_{B2FE1952-0186-46C3-BAEC-A80AA35AC5B8}' },
    [pscustomobject]@{ Uid = 'tarefa:nvtmmon'; Id = 'nvtmmon'; Aba = 'tarefas'; Tipo = 'tarefa'; Estilo = 'desliga'; Nome = 'Monitor de telemetria da NVIDIA'; Dica = 'Relatório de uso da NVIDIA. O driver e o app continuam normais.'; Aviso = ''; Fora = ''; Junto = @(); Pasta = '\'; Tarefa = 'NvTmMon_{B2FE1952-0186-46C3-BAEC-A80AA35AC5B8}' },
    [pscustomobject]@{ Uid = 'jogo:memoria'; Id = 'memoria'; Aba = 'jogos'; Tipo = 'jogo'; Estilo = 'ajuste'; Nome = 'Memória virtual fixa (16 a 32 GB)'; Dica = 'Evita engasgos com 8 GB de RAM. Usa até 32 GB do SSD. Vale depois de reiniciar.'; Aviso = ''; Fora = ''; Junto = @() },
    [pscustomobject]@{ Uid = 'jogo:trim'; Id = 'trim'; Aba = 'jogos'; Tipo = 'jogo'; Estilo = 'ajuste'; Nome = 'Otimização semanal do SSD (TRIM)'; Dica = 'Mantém o SSD rápido. O padrão do Windows já é ligado.'; Aviso = ''; Fora = ''; Junto = @() },
    [pscustomobject]@{ Uid = 'jogo:prioridade'; Id = 'prioridade'; Aba = 'jogos'; Tipo = 'jogo'; Estilo = 'ajuste'; Nome = 'Processador focado no programa aberto'; Dica = 'O padrão do Windows já é este; só corrige se estiver em "Serviços".'; Aviso = ''; Fora = ''; Junto = @() },
    [pscustomobject]@{ Uid = 'jogo:visual'; Id = 'visual'; Aba = 'jogos'; Tipo = 'jogo'; Estilo = 'ajuste'; Nome = 'Efeitos visuais leves'; Dica = 'Tira a espiada da área de trabalho e a seleção translúcida. O resto do visual não muda.'; Aviso = ''; Fora = ''; Junto = @() },
    [pscustomobject]@{ Uid = 'jogo:modojogo'; Id = 'modojogo'; Aba = 'jogos'; Tipo = 'jogo'; Estilo = 'ajuste'; Nome = 'Modo de Jogo ligado'; Dica = 'O Windows dá preferência ao jogo aberto.'; Aviso = ''; Fora = ''; Junto = @() },
    [pscustomobject]@{ Uid = 'jogo:hags'; Id = 'hags'; Aba = 'jogos'; Tipo = 'jogo'; Estilo = 'ajuste'; Nome = 'Agendamento de GPU por hardware (HAGS)'; Dica = 'A placa de vídeo cuida da própria fila. Vale depois de reiniciar.'; Aviso = ''; Fora = ''; Junto = @() },
    [pscustomobject]@{ Uid = 'jogo:gravacao'; Id = 'gravacao'; Aba = 'jogos'; Tipo = 'jogo'; Estilo = 'ajuste'; Nome = 'Gravação em segundo plano desligada'; Dica = 'A Game Bar não grava os últimos minutos sozinha.'; Aviso = ''; Fora = ''; Junto = @() },
    [pscustomobject]@{ Uid = 'jogo:plano'; Id = 'plano'; Aba = 'jogos'; Tipo = 'jogo'; Estilo = 'ajuste'; Nome = 'Plano de energia Desempenho máximo'; Dica = 'Fora da tomada, gasta mais bateria.'; Aviso = ''; Fora = ''; Junto = @() },
    [pscustomobject]@{ Uid = 'jogo:janela'; Id = 'janela'; Aba = 'jogos'; Tipo = 'jogo'; Estilo = 'ajuste'; Nome = 'Otimizações para jogos em janela'; Dica = 'Menos atraso em jogos que não rodam em tela cheia. Só no Windows 11.'; Aviso = ''; Fora = ''; Junto = @() },
    [pscustomobject]@{ Uid = 'jogo:mouse'; Id = 'mouse'; Aba = 'jogos'; Tipo = 'jogo'; Estilo = 'ajuste'; Nome = 'Mouse sem aceleração'; Dica = 'A mira anda sempre igual à sua mão.'; Aviso = ''; Fora = ''; Junto = @() },
    [pscustomobject]@{ Uid = 'reg:game_dvr'; Id = 'game_dvr'; Aba = 'jogos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Gravação de jogos da Game Bar'; Dica = 'Você grava com o OBS. O painel da Game Bar e o contador de FPS continuam.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR'; Nome = 'AllowGameDVR'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'app:xbox'; Id = 'xbox'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Xbox e Game Bar'; Dica = 'Sem ele, amigos e convites do Minecraft param. O arquivo 1 não mexe nele.'; Aviso = 'sem ele, a lista de amigos e os convites do Minecraft e dos jogos da Loja param de funcionar.'; Fora = 'você pediu para manter; dá para remover pelo painel'; Junto = @(); Pacotes = @('Microsoft.GamingApp', 'Microsoft.XboxApp', 'Microsoft.XboxGamingOverlay', 'Microsoft.Xbox.TCUI', 'Microsoft.XboxSpeechToTextOverlay'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.GamingApp'; Codigos = @('9MV0B5HZVK9Z'); Opcional = $false }, [pscustomobject]@{ Pacote = 'Microsoft.XboxGamingOverlay'; Codigos = @('9NZKPSTSNW4P'); Opcional = $false }, [pscustomobject]@{ Pacote = 'Microsoft.Xbox.TCUI'; Codigos = @('9NKNC0LD5NN6'); Opcional = $true }); SemVolta = '' },
    [pscustomobject]@{ Uid = 'app:copilot'; Id = 'copilot'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Copilot'; Dica = 'Assistente de IA da Microsoft.'; Aviso = ''; Fora = ''; Junto = @('reg:copilot_politica'); Pacotes = @('Microsoft.Copilot', 'Microsoft.MicrosoftCopilot', 'Microsoft.Windows.Ai.Copilot.Provider', 'Microsoft.Windows.Copilot'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.Copilot'; Codigos = @('XP9CXNGPPJ97XX', '9NHT9RB2F4HD'); Opcional = $false }); SemVolta = '' },
    [pscustomobject]@{ Uid = 'app:cortana'; Id = 'cortana'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Cortana'; Dica = 'Assistente antiga, já encerrada.'; Aviso = ''; Fora = ''; Junto = @(); Pacotes = @('Microsoft.549981C3F5F10'); Loja = @(); SemVolta = 'a Microsoft encerrou este app, então não há de onde reinstalar' },
    [pscustomobject]@{ Uid = 'app:bingnews'; Id = 'bingnews'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Notícias'; Dica = 'App de notícias da Microsoft.'; Aviso = ''; Fora = ''; Junto = @(); Pacotes = @('Microsoft.BingNews'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.BingNews'; Codigos = @('9WZDNCRFHVFW'); Opcional = $false }); SemVolta = '' },
    [pscustomobject]@{ Uid = 'app:bingweather'; Id = 'bingweather'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Clima'; Dica = 'App de previsão do tempo.'; Aviso = ''; Fora = ''; Junto = @(); Pacotes = @('Microsoft.BingWeather'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.BingWeather'; Codigos = @('9WZDNCRFJ3Q2'); Opcional = $false }); SemVolta = '' },
    [pscustomobject]@{ Uid = 'app:maps'; Id = 'maps'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Mapas'; Dica = 'App de mapas, retirado da Loja em 2025.'; Aviso = ''; Fora = ''; Junto = @(); Pacotes = @('Microsoft.WindowsMaps'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.WindowsMaps'; Codigos = @('9WZDNCRDTBVB'); Opcional = $false }); SemVolta = 'a Microsoft tirou este app da Loja em 2025' },
    [pscustomobject]@{ Uid = 'app:phonelink'; Id = 'phonelink'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Vincular ao Celular'; Dica = 'Mensagens e notificações do celular no PC.'; Aviso = ''; Fora = ''; Junto = @('reg:celular', 'reg:continuar'); Pacotes = @('Microsoft.YourPhone'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.YourPhone'; Codigos = @('9NMPJ99VJBWV'); Opcional = $false }); SemVolta = '' },
    [pscustomobject]@{ Uid = 'app:clipchamp'; Id = 'clipchamp'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Clipchamp'; Dica = 'Editor de vídeo da Microsoft.'; Aviso = ''; Fora = ''; Junto = @(); Pacotes = @('Clipchamp.Clipchamp'); Loja = @([pscustomobject]@{ Pacote = 'Clipchamp.Clipchamp'; Codigos = @('9P1J8S7CCWWT'); Opcional = $false }); SemVolta = '' },
    [pscustomobject]@{ Uid = 'app:solitaire'; Id = 'solitaire'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Solitaire Collection'; Dica = 'Jogos de paciência, com anúncios.'; Aviso = ''; Fora = ''; Junto = @(); Pacotes = @('Microsoft.MicrosoftSolitaireCollection'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.MicrosoftSolitaireCollection'; Codigos = @('9WZDNCRFHWD2'); Opcional = $false }); SemVolta = '' },
    [pscustomobject]@{ Uid = 'app:officehub'; Id = 'officehub'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Microsoft 365 (anúncio)'; Dica = 'Atalho que oferece a assinatura do Office. O Word e o Excel instalados não mudam.'; Aviso = ''; Fora = ''; Junto = @(); Pacotes = @('Microsoft.MicrosoftOfficeHub'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.MicrosoftOfficeHub'; Codigos = @('9WZDNCRD29V9'); Opcional = $false }); SemVolta = '' },
    [pscustomobject]@{ Uid = 'app:gethelp'; Id = 'gethelp'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Obter Ajuda'; Dica = 'Ajuda da Microsoft.'; Aviso = ''; Fora = ''; Junto = @(); Pacotes = @('Microsoft.GetHelp'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.GetHelp'; Codigos = @('9PKDZBMV1H3T'); Opcional = $false }); SemVolta = '' },
    [pscustomobject]@{ Uid = 'app:getstarted'; Id = 'getstarted'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Dicas'; Dica = 'Tutorial do Windows.'; Aviso = ''; Fora = ''; Junto = @(); Pacotes = @('Microsoft.Getstarted'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.Getstarted'; Codigos = @('9WZDNCRDTBJJ'); Opcional = $false }); SemVolta = 'a Microsoft encerrou este app, então não há de onde reinstalar' },
    [pscustomobject]@{ Uid = 'app:feedback'; Id = 'feedback'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Hub de Comentários'; Dica = 'Envio de opiniões à Microsoft.'; Aviso = ''; Fora = ''; Junto = @(); Pacotes = @('Microsoft.WindowsFeedbackHub'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.WindowsFeedbackHub'; Codigos = @('9NBLGGH4R32N'); Opcional = $false }); SemVolta = '' },
    [pscustomobject]@{ Uid = 'app:people'; Id = 'people'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Pessoas'; Dica = 'Agenda de contatos antiga.'; Aviso = ''; Fora = ''; Junto = @(); Pacotes = @('Microsoft.People'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.People'; Codigos = @('9NBLGGH10PG8'); Opcional = $false }); SemVolta = 'a Microsoft encerrou este app, então não há de onde reinstalar' },
    [pscustomobject]@{ Uid = 'app:mixedreality'; Id = 'mixedreality'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Portal de Realidade Misturada'; Dica = 'Para óculos de realidade virtual antigos.'; Aviso = ''; Fora = ''; Junto = @(); Pacotes = @('Microsoft.MixedReality.Portal'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.MixedReality.Portal'; Codigos = @('9NG1H8B3ZC7M'); Opcional = $false }); SemVolta = 'a Microsoft encerrou este app, então não há de onde reinstalar' },
    [pscustomobject]@{ Uid = 'app:wallet'; Id = 'wallet'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Carteira'; Dica = 'Pagamentos, já encerrada.'; Aviso = ''; Fora = ''; Junto = @(); Pacotes = @('Microsoft.Wallet'); Loja = @(); SemVolta = 'a Microsoft encerrou este app, então não há de onde reinstalar' },
    [pscustomobject]@{ Uid = 'app:todos'; Id = 'todos'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Microsoft To Do'; Dica = 'Lista de tarefas.'; Aviso = ''; Fora = ''; Junto = @(); Pacotes = @('Microsoft.Todos'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.Todos'; Codigos = @('9NBLGGH5R558'); Opcional = $false }); SemVolta = '' },
    [pscustomobject]@{ Uid = 'app:powerautomate'; Id = 'powerautomate'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Power Automate'; Dica = 'Automação de tarefas.'; Aviso = ''; Fora = ''; Junto = @(); Pacotes = @('Microsoft.PowerAutomateDesktop'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.PowerAutomateDesktop'; Codigos = @('9NFTCH6J7FHV'); Opcional = $false }); SemVolta = '' },
    [pscustomobject]@{ Uid = 'app:quickassist'; Id = 'quickassist'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Assistência Rápida'; Dica = 'Outra pessoa controla o seu PC. Muito usada por golpistas.'; Aviso = ''; Fora = ''; Junto = @(); Pacotes = @('MicrosoftCorporationII.QuickAssist'); Loja = @([pscustomobject]@{ Pacote = 'MicrosoftCorporationII.QuickAssist'; Codigos = @('9P7BP5VNWKX5'); Opcional = $false }); SemVolta = '' },
    [pscustomobject]@{ Uid = 'app:devhome'; Id = 'devhome'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Dev Home'; Dica = 'Painel para programadores.'; Aviso = ''; Fora = ''; Junto = @(); Pacotes = @('Microsoft.Windows.DevHome'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.Windows.DevHome'; Codigos = @('9N8MHTPHNGVV'); Opcional = $false }); SemVolta = '' },
    [pscustomobject]@{ Uid = 'app:teams'; Id = 'teams'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Teams antigo (Chat)'; Dica = 'O Chat que vinha na barra do Windows 11. O Teams atual não é tocado.'; Aviso = ''; Fora = ''; Junto = @(); Pacotes = @('MicrosoftTeams'); Loja = @(); SemVolta = 'foi trocado pelo Teams atual; instale o novo pela Loja se precisar' },
    [pscustomobject]@{ Uid = 'app:builder3d'; Id = 'builder3d'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = '3D Builder'; Dica = 'Modelos 3D.'; Aviso = ''; Fora = ''; Junto = @(); Pacotes = @('Microsoft.3DBuilder'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.3DBuilder'; Codigos = @('9WZDNCRFJ3T6'); Opcional = $false }); SemVolta = 'a Microsoft encerrou este app, então não há de onde reinstalar' },
    [pscustomobject]@{ Uid = 'app:viewer3d'; Id = 'viewer3d'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Visualizador 3D'; Dica = 'Abre arquivos 3D.'; Aviso = ''; Fora = ''; Junto = @(); Pacotes = @('Microsoft.Microsoft3DViewer'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.Microsoft3DViewer'; Codigos = @('9NBLGGH42THS'); Opcional = $false }); SemVolta = '' },
    [pscustomobject]@{ Uid = 'app:print3d'; Id = 'print3d'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Print 3D'; Dica = 'Impressão 3D.'; Aviso = ''; Fora = ''; Junto = @(); Pacotes = @('Microsoft.Print3D'); Loja = @(); SemVolta = 'a Microsoft encerrou este app, então não há de onde reinstalar' },
    [pscustomobject]@{ Uid = 'app:skype'; Id = 'skype'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Skype'; Dica = 'Encerrado em 2025.'; Aviso = ''; Fora = ''; Junto = @(); Pacotes = @('Microsoft.SkypeApp'); Loja = @(); SemVolta = 'a Microsoft encerrou este app, então não há de onde reinstalar' },
    [pscustomobject]@{ Uid = 'app:soundrec'; Id = 'soundrec'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Gravador de Som'; Dica = 'Grava o microfone. O OBS não depende dele.'; Aviso = ''; Fora = ''; Junto = @(); Pacotes = @('Microsoft.WindowsSoundRecorder'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.WindowsSoundRecorder'; Codigos = @('9WZDNCRFHWKN'); Opcional = $false }); SemVolta = '' },
    [pscustomobject]@{ Uid = 'app:onenote'; Id = 'onenote'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'OneNote antigo (da Loja)'; Dica = 'Versão antiga do OneNote. O atual, do Microsoft 365, não é tocado.'; Aviso = ''; Fora = ''; Junto = @(); Pacotes = @('Microsoft.Office.OneNote'); Loja = @(); SemVolta = 'foi trocado pelo OneNote do Microsoft 365' },
    [pscustomobject]@{ Uid = 'app:mail'; Id = 'mail'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Email e Calendário'; Dica = 'App antigo, trocado pelo novo Outlook.'; Aviso = ''; Fora = ''; Junto = @(); Pacotes = @('microsoft.windowscommunicationsapps'); Loja = @([pscustomobject]@{ Pacote = 'microsoft.windowscommunicationsapps'; Codigos = @('9WZDNCRFHVQM'); Opcional = $false }); SemVolta = 'foi trocado pelo novo Outlook' },
    [pscustomobject]@{ Uid = 'app:media'; Id = 'media'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Media Player e Filmes'; Dica = 'Tocador de música e vídeo do Windows.'; Aviso = ''; Fora = ''; Junto = @(); Pacotes = @('Microsoft.ZuneMusic', 'Microsoft.ZuneVideo'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.ZuneMusic'; Codigos = @('9WZDNCRFJ3PT'); Opcional = $false }, [pscustomobject]@{ Pacote = 'Microsoft.ZuneVideo'; Codigos = @('9WZDNCRFJ3P2'); Opcional = $true }); SemVolta = '' },
    [pscustomobject]@{ Uid = 'app:onedrive'; Id = 'onedrive'; Aba = 'apps'; Tipo = 'onedrive'; Estilo = 'app'; Nome = 'OneDrive'; Dica = 'Programa de sincronização. Seus arquivos continuam na pasta e em onedrive.com.'; Aviso = ''; Fora = ''; Junto = @('reg:onedrive_politica'); Pacotes = @() },
    [pscustomobject]@{ Uid = 'edge:atalhos'; Id = 'atalhos'; Aba = 'edge'; Tipo = 'edge-atalhos'; Estilo = 'desliga'; Nome = 'Atalhos do Edge'; Dica = 'Tira o Edge da área de trabalho e do menu Iniciar. Os atalhos ficam guardados.'; Aviso = ''; Fora = ''; Junto = @() },
    [pscustomobject]@{ Uid = 'edge:inicio'; Id = 'inicio'; Aba = 'edge'; Tipo = 'edge-inicio'; Estilo = 'desliga'; Nome = 'Edge abrindo junto com o Windows'; Dica = 'O Edge não inicia sozinho quando você liga o PC.'; Aviso = ''; Fora = ''; Junto = @() },
    [pscustomobject]@{ Uid = 'reg:edge_boost'; Id = 'edge_boost'; Aba = 'edge'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Aumento de inicialização do Edge'; Dica = 'O Edge não fica carregado na memória ao ligar o PC.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Nome = 'StartupBoostEnabled'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:edge_segundo_plano'; Id = 'edge_segundo_plano'; Aba = 'edge'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Edge rodando em segundo plano'; Dica = 'O Edge fecha de verdade quando você fecha a janela.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Nome = 'BackgroundModeEnabled'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:edge_atualizacao'; Id = 'edge_atualizacao'; Aba = 'edge'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Atualização automática do Edge'; Dica = 'O Edge só atualiza quando você manda. Se voltar a usar o Edge, reative.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\EdgeUpdate'; Nome = 'Update{56EB18F8-B008-4CBD-B6D2-8C97FE7E9062}'; Tipo = 'DWord'; Valor = 2; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) },
    [pscustomobject]@{ Uid = 'reg:edge_antigo'; Id = 'edge_antigo'; Aba = 'edge'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Pré-carregamento do Edge antigo'; Dica = 'Versão antiga do Edge, que só existe no Windows 10 desatualizado.'; Aviso = ''; Fora = ''; Junto = @(); Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\MicrosoftEdge\TabPreloader'; Nome = 'AllowTabPreloading'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\MicrosoftEdge\Main'; Nome = 'AllowPrelaunch'; Tipo = 'DWord'; Valor = 0; Padrao = $null; Fonte = 'politicas'; Win = 'Ambos'; Chave = '' }) }
)
$abas = @(
    [pscustomobject]@{ Id = 'servicos'; Nome = 'Serviços'; Passo = 'Serviços'; Descricao = 'Programas que o Windows deixa rodando escondidos. Desativado aqui fica travado: nem o Windows liga de volta. Clique numa linha para ver o que ela faz.'; BotaoDesligar = 'Desativar marcados'; BotaoReligar = 'Reativar marcados'; VerboDesligar = 'Desativar'; VerboReligar = 'Reativar'; Desligados = 'desativadas'; Ligados = 'ativas' },
    [pscustomobject]@{ Id = 'telemetria'; Nome = 'Telemetria'; Passo = 'Telemetria'; Descricao = 'Coleta de dados e relatórios que o Windows manda para a Microsoft. Clique numa linha para ver o que ela faz.'; BotaoDesligar = 'Desativar marcados'; BotaoReligar = 'Reativar marcados'; VerboDesligar = 'Desativar'; VerboReligar = 'Reativar'; Desligados = 'desativadas'; Ligados = 'ativas' },
    [pscustomobject]@{ Id = 'permissoes'; Nome = 'Permissões'; Passo = 'Permissões dos apps da Loja'; Descricao = 'O que os apps da Loja podem acessar. Jogos, OBS, Brave e programas comuns não mudam.'; BotaoDesligar = 'Desativar marcados'; BotaoReligar = 'Reativar marcados'; VerboDesligar = 'Desativar'; VerboReligar = 'Reativar'; Desligados = 'desativadas'; Ligados = 'ativas' },
    [pscustomobject]@{ Id = 'pesquisa'; Nome = 'Pesquisa e IA'; Passo = 'Pesquisa e IA'; Descricao = 'Busca do menu Iniciar, Cortana, Copilot e recursos de IA. Clique numa linha para ver o que ela faz.'; BotaoDesligar = 'Desativar marcados'; BotaoReligar = 'Reativar marcados'; VerboDesligar = 'Desativar'; VerboReligar = 'Reativar'; Desligados = 'desativadas'; Ligados = 'ativas' },
    [pscustomobject]@{ Id = 'atualizacoes'; Nome = 'Atualizações'; Passo = 'Atualizações'; Descricao = 'Atualizações do Windows, de drivers e da Loja. A trava completa do Windows Update fica na aba Serviços.'; BotaoDesligar = 'Desativar marcados'; BotaoReligar = 'Reativar marcados'; VerboDesligar = 'Desativar'; VerboReligar = 'Reativar'; Desligados = 'desativadas'; Ligados = 'ativas' },
    [pscustomobject]@{ Id = 'avisos'; Nome = 'Avisos'; Passo = 'Avisos e sugestões'; Descricao = 'Notificações, dicas e propaganda do Windows. Os avisos de segurança continuam aparecendo.'; BotaoDesligar = 'Desativar marcados'; BotaoReligar = 'Reativar marcados'; VerboDesligar = 'Desativar'; VerboReligar = 'Reativar'; Desligados = 'desativadas'; Ligados = 'ativas' },
    [pscustomobject]@{ Id = 'explorador'; Nome = 'Explorador'; Passo = 'Explorador e menu Iniciar'; Descricao = 'Aparência e histórico do Explorador, do menu Iniciar e da barra de tarefas.'; BotaoDesligar = 'Desativar marcados'; BotaoReligar = 'Reativar marcados'; VerboDesligar = 'Desativar'; VerboReligar = 'Reativar'; Desligados = 'desativadas'; Ligados = 'ativas' },
    [pscustomobject]@{ Id = 'conta'; Nome = 'Conta e nuvem'; Passo = 'Conta e nuvem'; Descricao = 'Ligação com a conta Microsoft, OneDrive, celular e localização.'; BotaoDesligar = 'Desativar marcados'; BotaoReligar = 'Reativar marcados'; VerboDesligar = 'Desativar'; VerboReligar = 'Reativar'; Desligados = 'desativadas'; Ligados = 'ativas' },
    [pscustomobject]@{ Id = 'sistema'; Nome = 'Sistema'; Passo = 'Sistema'; Descricao = 'Hibernação, disco, acesso remoto, pendrives e ferramentas antigas.'; BotaoDesligar = 'Desativar marcados'; BotaoReligar = 'Reativar marcados'; VerboDesligar = 'Desativar'; VerboReligar = 'Reativar'; Desligados = 'desativadas'; Ligados = 'ativas' },
    [pscustomobject]@{ Id = 'tarefas'; Nome = 'Tarefas'; Passo = 'Tarefas agendadas'; Descricao = 'Trabalhos que o Windows executa sozinho de tempos em tempos.'; BotaoDesligar = 'Desativar marcados'; BotaoReligar = 'Reativar marcados'; VerboDesligar = 'Desativar'; VerboReligar = 'Reativar'; Desligados = 'desativadas'; Ligados = 'ativas' },
    [pscustomobject]@{ Id = 'jogos'; Nome = 'Jogos e energia'; Passo = 'Jogos e energia'; Descricao = 'Ajustes de desempenho. OTIMIZADO é o ajuste para jogos; PADRÃO é como o Windows vem.'; BotaoDesligar = 'Otimizar marcados'; BotaoReligar = 'Voltar ao padrão'; VerboDesligar = 'Otimizar'; VerboReligar = 'Voltar ao padrão'; Desligados = 'otimizadas'; Ligados = 'no padrão' },
    [pscustomobject]@{ Id = 'apps'; Nome = 'Aplicativos'; Passo = 'Aplicativos'; Descricao = 'Aplicativos que vêm com o Windows. Reinstalar baixa da Microsoft Store.'; BotaoDesligar = 'Remover marcados'; BotaoReligar = 'Reinstalar marcados'; VerboDesligar = 'Remover'; VerboReligar = 'Reinstalar'; Desligados = 'removidas'; Ligados = 'instaladas' },
    [pscustomobject]@{ Id = 'edge'; Nome = 'Edge'; Passo = 'Microsoft Edge'; Descricao = 'Deixa o Edge fora do caminho. Ele continua instalado, porque o Windows não deixa tirar no Brasil.'; BotaoDesligar = 'Desativar marcados'; BotaoReligar = 'Reativar marcados'; VerboDesligar = 'Desativar'; VerboReligar = 'Reativar'; Desligados = 'desativadas'; Ligados = 'ativas' }
)
foreach ($itemVersao in $itens) {
    if ($itemVersao.Uid -ne 'reg:wu_versao') { continue }
    foreach ($valorVersao in $itemVersao.Valores) {
        if (-not $versaoConhecida) { $valorVersao.Valor = '' }
        elseif ($valorVersao.Nome -eq 'ProductVersion') { $valorVersao.Valor = $nomeWindows }
        elseif ($valorVersao.Nome -eq 'TargetReleaseVersionInfo') { $valorVersao.Valor = $versaoWindows }
    }
}
$porUid = @{}
foreach ($itemIndice in $itens) { $porUid[$itemIndice.Uid] = $itemIndice }
$servicos = @($itens | Where-Object { $_.Tipo -eq 'servico' })
$nomesServicos = @($servicos | ForEach-Object { $_.Servicos } | ForEach-Object { [string]$_.Nome })
$essenciais = @(
    [pscustomobject]@{ Nome = 'CryptSvc'; Descricao = 'Serviços de criptografia'; Modo = 'auto' }
)
$arquivosFonte = @{
    'politicas' = (Join-Path $pasta 'politicas-estado-original.xml')
    'registro' = (Join-Path $pasta 'registro-estado-original.xml')
    'notificacoes' = (Join-Path $pasta 'notificacoes-estado-original.xml')
    'criptografia' = (Join-Path $pasta 'criptografia-estado-original.xml')
    'disco' = (Join-Path $pastaDisco 'desempenho-estado.xml')
}
$arquivoTarefas = Join-Path $pasta 'tarefas-estado-original.xml'
$arquivoServicos = Join-Path $pasta 'servicos-estado-original.xml'
$arquivoLiberados = Join-Path $pasta 'servicos-liberados.xml'
$arquivoEscolhas = Join-Path $pasta 'itens-reativados.xml'
$arquivoApps = Join-Path $pastaApps 'debloat-apps-estado.xml'
$arquivoEdge = Join-Path $pastaEdge 'neutralizar-estado.xml'
$pastaAtalhos = Join-Path $pastaEdge 'atalhos'
$chaveRun = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$chaveEnergia = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power'
$sddlTrava = 'D:P(A;CI;KR;;;SY)(A;CI;0x60019;;;BA)(A;CI;KR;;;BU)(A;CI;KR;;;AC)(A;CI;KR;;;OW)'
$sddlTemporario = 'D:P(A;CI;KA;;;BA)(A;CI;KA;;;SY)(A;CI;KR;;;BU)(A;CI;KR;;;AC)'
$sddlHerdar = 'D:AI'
$privilegios = @{ Tentado = $false; Ok = $false; Detalhe = '' }
$ordemServicosReverter = @('WaaSMedicSvc', 'wuauserv', 'SysMain', 'Themes', 'TapiSrv', 'icssvc', 'SCPolicySvc', 'ScDeviceEnum', 'SCardSvr', 'SEMgrSvc', 'WalletService', 'PhoneSvc', 'WpcMonSvc', 'wisvc', 'RetailDemo', 'TrkWks', 'Spooler', 'Fax', 'PrintNotify', 'MapsBroker', 'PcaSvc', 'WSearch', 'DiagTrack')
$protegidos = @('bthserv', 'BthAvctpSvc', 'BTAGService', 'BthHFSrv', 'BluetoothUserService*', 'DeviceAssociationService', 'DeviceAssociationBrokerSvc*', 'DevicePickerUserSvc*', 'DevicesFlowUserSvc*', 'RmSvc', 'Audiosrv', 'AudioEndpointBuilder', 'XblAuthManager', 'XblGameSave', 'XboxNetApiSvc', 'XboxGipSvc', 'GamingServices', 'GamingServicesNet', 'InstallService', 'ClipSVC', 'AppXSvc', 'LicenseManager', 'wlidsvc', 'TokenBroker', 'iphlpsvc', 'Dhcp', 'Dnscache', 'NlaSvc', 'netprofm', 'nsi', 'WlanSvc', 'Wcmsvc', 'CaptureService*', 'mpssvc', 'BFE', 'WinDefend', 'SecurityHealthService', 'wscsvc', 'wuauserv', 'BITS', 'UsoSvc', 'DoSvc', 'W32Time', 'tzautoupdate', 'lfsvc', 'SysMain', 'Schedule', 'EventLog', 'Winmgmt', 'CryptSvc', 'StateRepository', 'RpcSs')
$appsProtegidos = @('Microsoft.WindowsStore*', 'Microsoft.StorePurchaseApp*', 'Microsoft.DesktopAppInstaller*', 'Microsoft.SecHealthUI*', 'Microsoft.Windows.SecHealthUI*', 'Microsoft.UI.Xaml*', 'Microsoft.VCLibs*', 'Microsoft.NET.Native*', 'Microsoft.Services.Store*', 'Microsoft.WindowsAppRuntime*', 'Microsoft.WinAppRuntime*', 'MicrosoftWindows.Client.*', 'Microsoft.Windows.ShellExperienceHost*', 'Microsoft.Windows.StartMenuExperienceHost*', 'Microsoft.Windows.Search*', 'Microsoft.AAD.BrokerPlugin*', 'Microsoft.AccountsControl*', 'Microsoft.Windows.CloudExperienceHost*', 'Microsoft.LockApp*', 'Microsoft.XboxIdentityProvider*', 'Microsoft.XboxGameCallableUI*', 'Microsoft.GamingServices*', 'Microsoft.Windows.Photos*', 'Microsoft.Windows.Peop*', 'Microsoft.HEIFImageExtension*', 'Microsoft.HEVCVideoExtension*', 'Microsoft.VP9VideoExtensions*', 'Microsoft.WebpImageExtension*', 'Microsoft.RawImageExtension*', 'Microsoft.AV1VideoExtension*', 'Microsoft.MPEG2VideoExtension*', 'Microsoft.WebMediaExtensions*', 'Microsoft.AVCEncoderVideoExtension*', 'Microsoft.WindowsNotepad*', 'Microsoft.Paint*', 'Microsoft.MSPaint*', 'Microsoft.ScreenSketch*', 'Microsoft.WindowsCalculator*', 'Microsoft.WindowsCamera*', 'Microsoft.WindowsTerminal*', 'Microsoft.MicrosoftEdge*', 'Microsoft.MicrosoftEdgeDevToolsClient*', 'Microsoft.StickyNotes*', 'Microsoft.MicrosoftStickyNotes*', 'Microsoft.AsyncTextService*', 'Microsoft.BioEnrollment*', 'Microsoft.CredDialogHost*', 'Microsoft.ECApp*', 'Microsoft.Win32WebViewHost*', 'Microsoft.Windows.NarratorQuickStart*', 'Microsoft.Windows.ParentalControls*', 'Microsoft.Windows.PeopleExperienceHost*', 'Microsoft.Windows.PinningConfirmationDialog*', 'Microsoft.Windows.XGpuEjectDialog*', 'Microsoft.XboxGameOverlay*', 'NcsiUwpApp*', 'Microsoft.Windows.AppResolverUX*', 'Microsoft.Windows.CapturePicker*', 'Microsoft.Windows.ContentDeliveryManager*', 'windows.immersivecontrolpanel*', 'c5e2524a-ea46-4f67-841f-6a9465d9d515*', 'E2A4F912-2574-4A75-9BB0-0D023378592B*', 'F46D4000-FD22-4DB4-AC8E-4E1DDDE828FE*')
$sobreposicao = @('hklm:\software\policies\microsoft\dsh|allownewsandinterests', 'hklm:\software\policies\microsoft\windows\windows feeds|enablefeeds', 'hklm:\software\policies\microsoft\edge|startupboostenabled', 'hklm:\software\policies\microsoft\edge|backgroundmodeenabled')
$chavesCopia = @('HKLM\SOFTWARE\Policies', 'HKCU\SOFTWARE\Policies', 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies', 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies', 'HKLM\SOFTWARE\Microsoft\OneDrive', 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager', 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced', 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\UserProfileEngagement', 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\AdvertisingInfo', 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Privacy', 'HKCU\SOFTWARE\Microsoft\InputPersonalization', 'HKCU\SOFTWARE\Microsoft\Siuf', 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Notifications\Settings', 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\SmartActionPlatform', 'HKCU\SOFTWARE\Microsoft\GameBar', 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects', 'HKCU\SOFTWARE\Microsoft\Windows\DWM', 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\GameDVR', 'HKCU\SOFTWARE\Microsoft\DirectX\UserGpuPreferences', 'HKCU\Control Panel\Mouse', 'HKLM\SYSTEM\CurrentControlSet\Control\PriorityControl', 'HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers', 'HKLM\SYSTEM\CurrentControlSet\Control\Terminal Server', 'HKLM\SYSTEM\CurrentControlSet\Control\Remote Assistance', 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management', 'HKLM\SYSTEM\CurrentControlSet\Control\BitLocker', 'HKLM\SYSTEM\CurrentControlSet\Control\FileSystem', 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Serialize', 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', 'HKLM\SYSTEM\CurrentControlSet\Control\Power')
$arquivoGpo = Join-Path $pasta 'grupolocal-estado-original.xml'
$gpoCse = '{35378EAC-683F-11D2-A89A-00C04FBBCFA2}'
$gpoFerramenta = @{ 'Machine' = '{D02B1F72-3407-48AE-BA88-E8213C6761F1}'; 'User' = '{D02B1F73-3407-48AE-BA88-E8213C6761F1}' }
$pastaJogos = Join-Path $env:ProgramData 'OtimizacaoGonello'
$arquivoJogos = Join-Path $pastaJogos 'backup.json'
$chaveOverlay = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes'
$planoDesempenhoMaximo = 'e7a6a6b2-ed43-414d-a35c-deb32e138253'
$modeloDesempenhoMaximo = 'e9a42b02-d5df-448d-aa00-03f14749eb61'
$planoAltoDesempenho = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'
$planoEquilibrado = '381b4222-f694-41f0-9685-ff5bb260df2e'
$overlayMelhorDesempenho = 'ded574b5-45a0-4f42-8737-46345c09c238'
$jogos = @{ Backup = $null }
$rotulosJogos = @{
    'Win32PrioritySeparation' = 'Agendamento do processador'
    'VisualFXSetting' = 'Efeitos visuais (modo)'
    'EnableAeroPeek' = 'Efeitos visuais (Peek)'
    'ListviewAlphaSelect' = 'Efeitos visuais (seleção translúcida)'
    'AutoGameModeEnabled' = 'Modo de Jogo'
    'AllowAutoGameMode' = 'Modo de Jogo (permissão)'
    'HwSchMode' = 'Agendamento de GPU por hardware (HAGS)'
    'HistoricalCaptureEnabled' = 'Gravação em segundo plano do Game Bar'
    'fDenyTSConnections' = 'Área de Trabalho Remota'
    'fAllowToGetHelp' = 'Assistência Remota'
    'MouseSpeed' = 'Aceleração do mouse'
    'MouseThreshold1' = 'Aceleração do mouse (limite 1)'
    'MouseThreshold2' = 'Aceleração do mouse (limite 2)'
}
$politicas = @($itens | Where-Object { $_.Tipo -eq 'reg' } | ForEach-Object { $_.Valores } | Where-Object { $_.Fonte -eq 'politicas' })
function PontoRecente {
    try {
        $p = Get-ComputerRestorePoint -ErrorAction Stop | Sort-Object SequenceNumber | Select-Object -Last 1
        if ($null -ne $p) {
            $d = [System.Management.ManagementDateTimeConverter]::ToDateTime($p.CreationTime)
            if ($d -gt (Get-Date).AddHours(-24)) { return $d }
        }
    } catch { }
    return $null
}
function CriarPontoRestauracao([string]$descricao) {
    Aviso 'Criando, pode levar até 1 minuto...' 'Gray'
    try { Enable-ComputerRestore -Drive 'C:\' -ErrorAction Stop } catch { }
    $erroPonto = ''
    try { Checkpoint-Computer -Description $descricao -RestorePointType MODIFY_SETTINGS -ErrorAction Stop -WarningAction SilentlyContinue } catch { $erroPonto = $_.Exception.Message }
    $dataPonto = PontoRecente
    if ($null -eq $dataPonto) {
        Linha 'DE NOVO' 'O jeito normal não criou o ponto; tentando pelo segundo caminho'
        try {
            $argumentosPonto = @{ Description = $descricao; RestorePointType = [uint32]12; EventType = [uint32]100 }
            [void](Invoke-CimMethod -Namespace 'root/default' -ClassName 'SystemRestore' -MethodName 'CreateRestorePoint' -Arguments $argumentosPonto -ErrorAction Stop)
        } catch { if (-not $erroPonto) { $erroPonto = $_.Exception.Message } }
        $dataPonto = PontoRecente
    }
    if ($null -ne $dataPonto) {
        $nota = ''
        if ($dataPonto -lt (Get-Date).AddMinutes(-10)) { $nota = ' - o Windows só cria um ponto a cada 24 horas, então vale o mais recente' }
        Linha 'OK' ('Ponto de restauração disponível (criado em ' + $dataPonto.ToString('dd/MM/yyyy HH:mm') + ')' + $nota)
        return $true
    }
    $detalhe = ''
    if ($erroPonto) { $detalhe = ' (' + $erroPonto + ')' }
    Linha 'FALHOU' ('Nenhum ponto de restauração recente' + $detalhe)
    Aviso 'Vou seguir: cada mudança tem a sua própria cópia, e o painel desfaz tudo.' 'Yellow'
    [void]$problemas.Add('Ponto de restauração: não criado' + $detalhe)
    return $false
}
function ExportarChaves([string[]]$chaves, [string]$destino) {
    $copiadas = 0
    foreach ($chave in $chaves) {
        $arquivo = Join-Path $destino (($chave -replace '[\\ :]', '_') + '.reg')
        $codigo = -1
        try { & reg.exe export $chave $arquivo /y 2>&1 | Out-Null; $codigo = $LASTEXITCODE } catch { }
        if ($codigo -eq 0) { $copiadas++; Gravar ('  Copiado: ' + $chave) } else { Gravar ('  Chave ainda não existe (normal): ' + $chave) }
    }
    return $copiadas
}
function LerValorReg([string]$caminho, [string]$nome) {
    $r = [pscustomobject]@{ Existia = $false; Valor = $null; Tipo = $null }
    if (Test-Path -LiteralPath $caminho) {
        try {
            $k = Get-Item -LiteralPath $caminho -ErrorAction Stop
            if ($k.GetValueNames() -contains $nome) {
                $r.Existia = $true
                $r.Valor = $k.GetValue($nome, $null, 'DoNotExpandEnvironmentNames')
                $r.Tipo = $k.GetValueKind($nome).ToString()
            }
        } catch { }
    }
    return $r
}
function EhCaminhoPolitica([string]$caminho) {
    return ($caminho -match '^HK(LM|CU):\\SOFTWARE\\(Policies|Microsoft\\Windows\\CurrentVersion\\Policies)\\')
}
function SecaoGpo([string]$caminho) {
    if ($caminho -like 'HKCU:*') { return 'User' }
    return 'Machine'
}
function IdGpo([string]$caminho, [string]$nome) {
    $chave = $caminho -replace '^HK(LM|CU):\\', ''
    return ((SecaoGpo $caminho) + '|' + $chave + '|' + $nome).ToLowerInvariant()
}
function CarregarEstado([string]$arquivo) {
    if (-not (Test-Path -LiteralPath $arquivo)) { return @{} }
    try {
        $e = Import-Clixml -LiteralPath $arquivo -ErrorAction Stop
        if ($e -is [hashtable]) { return $e }
        throw 'formato inesperado'
    } catch {
        $copia = [System.IO.Path]::GetFileNameWithoutExtension($arquivo) + '-ilegivel-' + $carimbo + '.xml'
        try { Rename-Item -LiteralPath $arquivo -NewName $copia -ErrorAction Stop } catch { }
        Linha 'ERRO' ('Arquivo de estado ilegível, guardado como ' + $copia + '. Um novo será criado.')
        [void]$problemas.Add('Arquivo de estado ilegível: ' + $arquivo)
        return @{}
    }
}
function SalvarEstado($estado, [string]$arquivo, [string]$secao) {
    $provisorio = $arquivo + '.novo'
    try {
        $estado | Export-Clixml -LiteralPath $provisorio -Depth 6 -ErrorAction Stop
        $conferido = Import-Clixml -LiteralPath $provisorio -ErrorAction Stop
        if ($conferido -isnot [hashtable] -or $conferido.Count -ne $estado.Count) { throw 'a cópia gravada não confere' }
        Move-Item -LiteralPath $provisorio -Destination $arquivo -Force -ErrorAction Stop
        return $true
    } catch {
        Linha 'ERRO' ('Não consegui guardar o estado original em ' + $arquivo + ': ' + $_.Exception.Message)
        [void]$problemas.Add($secao + ': estado original não salvo')
        return $false
    }
}
function MarcarUsado([string]$arquivo) {
    if (-not (Test-Path -LiteralPath $arquivo)) { return }
    try { Rename-Item -LiteralPath $arquivo -NewName ([System.IO.Path]::GetFileNameWithoutExtension($arquivo) + '-usado-' + $carimbo + '.xml') -ErrorAction Stop } catch { }
}
function IdsGerenciadosGpo {
    $ids = New-Object System.Collections.ArrayList
    if (-not (Test-Path -LiteralPath $arquivoGpo)) { return ,$ids }
    try {
        $e = Import-Clixml -LiteralPath $arquivoGpo -ErrorAction Stop
        if ($e -is [hashtable]) { foreach ($k in $e.Keys) { [void]$ids.Add(([string]$k).ToLowerInvariant()) } }
    } catch { }
    return ,$ids
}
function DesfazerValores([string]$secao, [string]$arquivoEstado, $gerenciadosGpo) {
    NovaSecao $secao
    if (-not (Test-Path -LiteralPath $arquivoEstado)) { Linha 'NÃO EXISTE' ($secao + ': nada guardado para desfazer'); return }
    $estado = $null
    try {
        $estado = Import-Clixml -LiteralPath $arquivoEstado -ErrorAction Stop
        if ($estado -isnot [hashtable]) { throw 'formato inesperado' }
    } catch {
        Contar $secao 'falha' 'arquivo de estado ilegível'
        Linha 'ERRO' ('Arquivo de estado ilegível: ' + $_.Exception.Message)
        return
    }
    $falhasAntes = $placar[$secao].falha
    foreach ($id in @($estado.Keys)) {
        $e = $estado[$id]
        if ($gerenciadosGpo -contains (IdGpo $e.Caminho $e.Nome)) { Linha 'AGUARDA' ($id + ' (volta pela Política de Grupo local no fim)'); continue }
        $erro = ''
        if ($e.Existia) { $erro = GravarRegistro ([string]$e.Caminho) ([string]$e.Nome) ([string]$e.Tipo) $e.Valor }
        else { $erro = RemoverRegistro ([string]$e.Caminho) ([string]$e.Nome) }
        if ($erro) {
            Contar $secao 'falha' ($id + ': ' + $erro)
            Linha 'ERRO' ($id + ': ' + $erro)
        } elseif ($e.Existia) {
            Contar $secao 'ok' $id
            Linha 'RESTAURADO' $id
        } else {
            Contar $secao 'ok' $id
            Linha 'REMOVIDO' $id
        }
    }
    if ($placar[$secao].falha -eq $falhasAntes) { MarcarUsado $arquivoEstado }
}
function PastaGrupoLocal {
    $sistema = Join-Path $env:SystemRoot 'System32'
    if ([Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess) { $sistema = Join-Path $env:SystemRoot 'Sysnative' }
    return (Join-Path $sistema 'GroupPolicy')
}
function PolSimbolo([byte[]]$b, [int]$i, [int]$codigo) {
    if ($i + 2 -gt $b.Length -or [BitConverter]::ToUInt16($b, $i) -ne $codigo) { throw ('Registry.pol fora do formato esperado (posição ' + $i + ')') }
}
function PolTexto([byte[]]$b, [int]$i) {
    $fim = $i
    while ($fim + 2 -le $b.Length -and [BitConverter]::ToUInt16($b, $fim) -ne 0) { $fim += 2 }
    if ($fim + 2 -gt $b.Length) { throw 'Registry.pol cortado' }
    return [pscustomobject]@{ Texto = [System.Text.Encoding]::Unicode.GetString($b, $i, $fim - $i); Proximo = $fim + 2 }
}
function PolLer([string]$arquivo) {
    $lista = New-Object System.Collections.ArrayList
    if (-not (Test-Path -LiteralPath $arquivo)) { return ,$lista }
    $b = [System.IO.File]::ReadAllBytes($arquivo)
    if ($b.Length -eq 0) { return ,$lista }
    if ($b.Length -lt 8 -or $b[0] -ne 0x50 -or $b[1] -ne 0x52 -or $b[2] -ne 0x65 -or $b[3] -ne 0x67) { throw 'cabeçalho do Registry.pol inválido' }
    if ([BitConverter]::ToUInt32($b, 4) -ne 1) { throw 'versão do Registry.pol desconhecida' }
    $i = 8
    while ($i -lt $b.Length) {
        PolSimbolo $b $i 0x5B
        $i += 2
        $t = PolTexto $b $i
        $chave = $t.Texto
        $i = $t.Proximo
        PolSimbolo $b $i 0x3B
        $i += 2
        $t = PolTexto $b $i
        $nome = $t.Texto
        $i = $t.Proximo
        PolSimbolo $b $i 0x3B
        $i += 2
        if ($i + 4 -gt $b.Length) { throw 'Registry.pol cortado' }
        $tipo = [BitConverter]::ToUInt32($b, $i)
        $i += 4
        PolSimbolo $b $i 0x3B
        $i += 2
        if ($i + 4 -gt $b.Length) { throw 'Registry.pol cortado' }
        $tam = [int][BitConverter]::ToUInt32($b, $i)
        $i += 4
        PolSimbolo $b $i 0x3B
        $i += 2
        if ($i + $tam -gt $b.Length) { throw 'Registry.pol cortado' }
        $dados = New-Object byte[] $tam
        if ($tam -gt 0) { [Array]::Copy($b, $i, $dados, 0, $tam) }
        $i += $tam
        PolSimbolo $b $i 0x5D
        $i += 2
        [void]$lista.Add([pscustomobject]@{ Chave = $chave; Nome = $nome; Tipo = [uint32]$tipo; Dados = $dados })
    }
    return ,$lista
}
function PolGravar([string]$arquivo, $lista) {
    $u = [System.Text.Encoding]::Unicode
    $ms = New-Object System.IO.MemoryStream
    $w = New-Object System.IO.BinaryWriter($ms)
    $w.Write([byte[]](0x50, 0x52, 0x65, 0x67))
    $w.Write([uint32]1)
    foreach ($e in $lista) {
        $dados = New-Object byte[] 0
        if ($null -ne $e.Dados) { $dados = [byte[]]$e.Dados }
        $w.Write($u.GetBytes('['))
        $w.Write($u.GetBytes([string]$e.Chave + [char]0))
        $w.Write($u.GetBytes(';'))
        $w.Write($u.GetBytes([string]$e.Nome + [char]0))
        $w.Write($u.GetBytes(';'))
        $w.Write([uint32]$e.Tipo)
        $w.Write($u.GetBytes(';'))
        $w.Write([uint32]$dados.Length)
        $w.Write($u.GetBytes(';'))
        if ($dados.Length -gt 0) { $w.Write($dados) }
        $w.Write($u.GetBytes(']'))
    }
    $w.Flush()
    $conteudo = $ms.ToArray()
    $w.Close()
    $pastaArquivo = Split-Path -Parent $arquivo
    if (-not (Test-Path -LiteralPath $pastaArquivo)) { New-Item -ItemType Directory -Force -Path $pastaArquivo -ErrorAction Stop | Out-Null }
    [System.IO.File]::WriteAllBytes($arquivo, $conteudo)
}
function TipoPol([string]$tipo) {
    if ($tipo -eq 'DWord') { return 4 }
    if ($tipo -eq 'String') { return 1 }
    throw ('tipo não suportado na Política de Grupo local: ' + $tipo)
}
function DadosPol([string]$tipo, $valor) {
    if ($tipo -eq 'DWord') { return ,([BitConverter]::GetBytes([uint32]$valor)) }
    if ($tipo -eq 'String') { return ,([System.Text.Encoding]::Unicode.GetBytes([string]$valor + [char]0)) }
    throw ('tipo não suportado na Política de Grupo local: ' + $tipo)
}
function EntradaDoValor($e, [string]$chave, [string]$nome) {
    if (-not ([string]$e.Chave).Equals($chave, [System.StringComparison]::OrdinalIgnoreCase)) { return $false }
    $n = [string]$e.Nome
    if ($n.Equals($nome, [System.StringComparison]::OrdinalIgnoreCase)) { return $true }
    return $n.Equals('**del.' + $nome, [System.StringComparison]::OrdinalIgnoreCase)
}
function GptAtualizar([string[]]$secoes) {
    $raiz = PastaGrupoLocal
    $arquivo = Join-Path $raiz 'gpt.ini'
    $linhas = New-Object System.Collections.Generic.List[string]
    if (Test-Path -LiteralPath $arquivo) { foreach ($l in [System.IO.File]::ReadAllLines($arquivo)) { $linhas.Add($l) } }
    $posGeneral = -1
    for ($k = 0; $k -lt $linhas.Count; $k++) { if ($linhas[$k] -match '^\s*\[General\]\s*$') { $posGeneral = $k; break } }
    if ($posGeneral -lt 0) { $linhas.Insert(0, '[General]'); $posGeneral = 0 }
    $temFuncao = $false
    foreach ($l in $linhas) { if ($l -match '^\s*gPCFunctionalityVersion\s*=') { $temFuncao = $true } }
    if (-not $temFuncao) { $linhas.Insert($posGeneral + 1, 'gPCFunctionalityVersion=2') }
    foreach ($s in $secoes) {
        $nomeLinha = 'gPCMachineExtensionNames'
        if ($s -eq 'User') { $nomeLinha = 'gPCUserExtensionNames' }
        $par = '[' + $gpoCse + $gpoFerramenta[$s] + ']'
        $posLinha = -1
        for ($k = 0; $k -lt $linhas.Count; $k++) { if ($linhas[$k] -match ('^\s*' + $nomeLinha + '\s*=')) { $posLinha = $k } }
        if ($posLinha -lt 0) {
            $linhas.Insert($posGeneral + 1, $nomeLinha + '=' + $par)
            continue
        }
        $valor = ($linhas[$posLinha] -replace ('^\s*' + $nomeLinha + '\s*='), '').Trim()
        if ($valor.ToUpperInvariant().Contains($gpoCse)) { continue }
        $pares = @([regex]::Matches($valor, '\[[^\]]*\]') | ForEach-Object { $_.Value })
        $pares += $par
        $pares = @($pares | Sort-Object -Unique)
        $linhas[$posLinha] = $nomeLinha + '=' + ($pares -join '')
    }
    $versao = [long]0
    $posVersao = -1
    for ($k = 0; $k -lt $linhas.Count; $k++) { if ($linhas[$k] -match '^\s*Version\s*=\s*(\d+)\s*$') { $versao = [long]$matches[1]; $posVersao = $k } }
    $maquina = [long]($versao % 65536)
    $usuario = [long][math]::Floor($versao / 65536) % 65536
    if ($secoes -contains 'Machine') { $maquina = $maquina + 1; if ($maquina -gt 65535) { $maquina = 1 } }
    if ($secoes -contains 'User') { $usuario = $usuario + 1; if ($usuario -gt 65535) { $usuario = 1 } }
    $novaVersao = ($usuario * 65536) + $maquina
    if ($posVersao -ge 0) { $linhas[$posVersao] = 'Version=' + $novaVersao } else { $linhas.Add('Version=' + $novaVersao) }
    if (-not (Test-Path -LiteralPath $raiz)) { New-Item -ItemType Directory -Force -Path $raiz -ErrorAction Stop | Out-Null }
    [System.IO.File]::WriteAllLines($arquivo, $linhas.ToArray(), [System.Text.Encoding]::ASCII)
}
function CopiarArquivosGpo([string]$destino) {
    $copiados = 0
    if (-not $destino) { return $copiados }
    $raiz = PastaGrupoLocal
    foreach ($par in @(@('gpt.ini', 'gpt.ini'), @('Machine\Registry.pol', 'Machine-Registry.pol'), @('User\Registry.pol', 'User-Registry.pol'))) {
        $origem = Join-Path $raiz $par[0]
        if (Test-Path -LiteralPath $origem) {
            try { Copy-Item -LiteralPath $origem -Destination (Join-Path $destino $par[1]) -Force -ErrorAction Stop; $copiados++ } catch { }
        }
    }
    return $copiados
}
function GravarNoGrupoLocal($fila, $estadoGpo) {
    $raiz = PastaGrupoLocal
    $resultado = @{}
    $mudadas = New-Object System.Collections.ArrayList
    foreach ($secao in @('Machine', 'User')) {
        $itensSecao = @($fila | Where-Object { (SecaoGpo $_.Item.Caminho) -eq $secao })
        if ($itensSecao.Count -eq 0) { continue }
        $arquivo = Join-Path $raiz ($secao + '\Registry.pol')
        $entradas = $null
        try { $entradas = PolLer $arquivo } catch {
            $msg = 'não consegui ler a Política de Grupo local: ' + $_.Exception.Message
            foreach ($f in $itensSecao) { $resultado[$f.Id] = $msg }
            continue
        }
        foreach ($f in $itensSecao) {
            $chave = $f.Item.Caminho -replace '^HK(LM|CU):\\', ''
            $nome = [string]$f.Item.Nome
            try {
                $tipoNovo = [uint32](TipoPol $f.Item.Tipo)
                $dadosNovos = DadosPol $f.Item.Tipo $f.Item.Valor
            } catch { $resultado[$f.Id] = $_.Exception.Message; continue }
            $originais = @($entradas | Where-Object { EntradaDoValor $_ $chave $nome })
            if (-not $estadoGpo.ContainsKey($f.Id)) {
                $copias = @($originais | ForEach-Object { [pscustomobject]@{ Chave = [string]$_.Chave; Nome = [string]$_.Nome; Tipo = [int]$_.Tipo; Dados = [Convert]::ToBase64String([byte[]]$_.Dados) } })
                $regExistia = $false
                $regValor = $null
                $regTipo = $null
                if ($null -ne $f.Original) { $regExistia = [bool]$f.Original.Existia; $regValor = $f.Original.Valor; $regTipo = $f.Original.Tipo }
                $estadoGpo[$f.Id] = [pscustomobject]@{ Secao = $secao; Chave = $chave; Nome = $nome; Originais = $copias; RegExistia = $regExistia; RegValor = $regValor; RegTipo = $regTipo }
            }
            foreach ($o in $originais) { $entradas.Remove($o) }
            [void]$entradas.Add([pscustomobject]@{ Chave = $chave; Nome = $nome; Tipo = $tipoNovo; Dados = $dadosNovos })
        }
        try { PolGravar $arquivo $entradas; [void]$mudadas.Add($secao) } catch {
            $msg = 'não consegui gravar a Política de Grupo local: ' + $_.Exception.Message
            foreach ($f in $itensSecao) { if (-not $resultado.ContainsKey($f.Id)) { $resultado[$f.Id] = $msg } }
        }
    }
    if ($mudadas.Count -gt 0) {
        try { GptAtualizar @($mudadas) } catch {
            Linha 'ERRO' ('gpt.ini da Política de Grupo local não atualizado: ' + $_.Exception.Message)
            [void]$problemas.Add('Política de Grupo local: gpt.ini não atualizado')
        }
    }
    return $resultado
}
function RodarGpupdate {
    Aviso 'Atualizando as políticas do Windows (gpupdate), pode levar 1 minuto...' 'Gray'
    $codigo = -1
    foreach ($tentativa in @(1, 2)) {
        try { @('N', 'N') | & gpupdate.exe /force 2>&1 | Out-Null; $codigo = $LASTEXITCODE } catch { }
        if ($codigo -eq 0) { Linha 'OK' 'Políticas atualizadas'; return $true }
        if ($tentativa -eq 1) { Linha 'DE NOVO' ('O gpupdate respondeu com o código ' + $codigo + '; tentando mais uma vez'); Start-Sleep -Seconds 3 }
    }
    Linha 'FALHOU' ('O gpupdate não terminou bem (código ' + $codigo + '); reiniciar resolve')
    [void]$problemas.Add('gpupdate não terminou bem (código ' + $codigo + '); reiniciar resolve')
    return $false
}
function MapaGrupoLocal {
    $mapa = @{}
    $raiz = PastaGrupoLocal
    foreach ($secao in @('Machine', 'User')) {
        $lista = New-Object System.Collections.ArrayList
        try { $lista = PolLer (Join-Path $raiz ($secao + '\Registry.pol')) } catch { }
        foreach ($e in $lista) {
            $nome = [string]$e.Nome
            if ($nome.StartsWith('**del.', [System.StringComparison]::OrdinalIgnoreCase)) { $nome = $nome.Substring(6) }
            $mapa[($secao + '|' + [string]$e.Chave + '|' + $nome).ToLowerInvariant()] = $e
        }
    }
    return $mapa
}
function MesmosDados($entrada, $v) {
    if (([string]$entrada.Nome).StartsWith('**del.', [System.StringComparison]::OrdinalIgnoreCase)) { return $false }
    try {
        if ([int]$entrada.Tipo -ne (TipoPol $v.Tipo)) { return $false }
        $esperado = DadosPol $v.Tipo $v.Valor
        return ([Convert]::ToBase64String([byte[]]$entrada.Dados) -eq [Convert]::ToBase64String([byte[]]$esperado))
    } catch { return $false }
}
function ConferirDiretos {
    $conflitos = New-Object System.Collections.ArrayList
    foreach ($a in @($aplicadosDireto)) {
        if (-not (EhCaminhoPolitica $a.Item.Caminho)) { continue }
        if (ValorAplicado $a.Item) { continue }
        [void]$conflitos.Add($a)
    }
    return ,$conflitos
}
function FilaEmConflito {
    $mapa = MapaGrupoLocal
    $fila = New-Object System.Collections.ArrayList
    foreach ($a in @($aplicadosDireto)) {
        if (-not (EhCaminhoPolitica $a.Item.Caminho)) { continue }
        $id = IdGpo $a.Item.Caminho $a.Item.Nome
        if (-not $mapa.ContainsKey($id)) { continue }
        if (MesmosDados $mapa[$id] $a.Item) { continue }
        [void]$fila.Add([pscustomobject]@{ Secao = $a.Secao; Rotulo = $a.Rotulo; Item = $a.Item; Original = $a.Original; Id = $id; Uid = $a.Uid })
    }
    return ,$fila
}
function FinalizarPoliticas([bool]$sempre) {
    NovaSecao 'Grupo local'
    foreach ($c in (FilaEmConflito)) {
        Linha 'AGUARDA' ($c.Rotulo + ' (a Política de Grupo local tinha outro valor; ajustando por lá)')
        [void]$filaGpo.Add($c)
    }
    if ($filaGpo.Count -eq 0 -and -not $sempre) { $aplicadosDireto.Clear(); return }
    $estadoGpo = CarregarEstado $arquivoGpo
    $resultado = @{}
    $todos = New-Object System.Collections.ArrayList
    if ($filaGpo.Count -gt 0) {
        Aviso ('Gravando na Política de Grupo local o que o Windows bloqueou (' + $filaGpo.Count + ')...') 'Gray'
        $r = GravarNoGrupoLocal @($filaGpo) $estadoGpo
        foreach ($k in @($r.Keys)) { $resultado[$k] = $r[$k] }
        foreach ($f in $filaGpo) { [void]$todos.Add($f) }
        [void](SalvarEstado $estadoGpo $arquivoGpo 'Grupo local')
    }
    [void](RodarGpupdate)
    $conflitos = ConferirDiretos
    if ($conflitos.Count -gt 0) {
        $fila2 = New-Object System.Collections.ArrayList
        foreach ($c in $conflitos) {
            Linha 'AGUARDA' ($c.Rotulo + ' (voltou depois do gpupdate; gravando na Política de Grupo local)')
            [void]$fila2.Add([pscustomobject]@{ Secao = $c.Secao; Rotulo = $c.Rotulo; Item = $c.Item; Original = $c.Original; Id = (IdGpo $c.Item.Caminho $c.Item.Nome); Uid = $c.Uid })
        }
        $r = GravarNoGrupoLocal @($fila2) $estadoGpo
        foreach ($k in @($r.Keys)) { $resultado[$k] = $r[$k] }
        foreach ($f in $fila2) { [void]$todos.Add($f) }
        [void](SalvarEstado $estadoGpo $arquivoGpo 'Grupo local')
        [void](RodarGpupdate)
    }
    foreach ($f in @($todos)) {
        if ($resultado.ContainsKey($f.Id)) {
            $motivos[$f.Uid] = [string]$resultado[$f.Id]
            Linha 'ERRO' ($f.Rotulo + ': ' + $resultado[$f.Id])
            continue
        }
        if (ValorAplicado $f.Item) { Linha 'OK' ($f.Rotulo + ' (aplicado pela Política de Grupo local)'); continue }
        $motivos[$f.Uid] = 'gravado na Política de Grupo local, mas o Windows só aplica depois de reiniciar'
        $estadoRun.Reiniciar = $true
        Linha 'AGUARDA' ($f.Rotulo + ' (gravado na Política de Grupo local; o Windows aplica ao reiniciar)')
    }
    if ($todos.Count -eq 0) { Linha 'OK' 'Nenhum item precisou da Política de Grupo local' }
    $filaGpo.Clear()
    $aplicadosDireto.Clear()
}
function SoltarPoliticas {
    if ($filaSoltar.Count -eq 0) { return }
    $mapa = MapaGrupoLocal
    $presos = @($filaSoltar | Where-Object { $mapa.ContainsKey((IdGpo $_.Valor.Caminho $_.Valor.Nome)) -and (MesmosDados $mapa[(IdGpo $_.Valor.Caminho $_.Valor.Nome)] $_.Valor) })
    if ($presos.Count -gt 0) {
        Aviso ('Tirando da Política de Grupo local (' + $presos.Count + ')...') 'Gray'
        $estadoGpo = CarregarEstado $arquivoGpo
        $raiz = PastaGrupoLocal
        $mudadas = New-Object System.Collections.ArrayList
        foreach ($secao in @('Machine', 'User')) {
            $daSecao = @($presos | Where-Object { (SecaoGpo $_.Valor.Caminho) -eq $secao })
            if ($daSecao.Count -eq 0) { continue }
            $arquivo = Join-Path $raiz ($secao + '\Registry.pol')
            try {
                $entradas = PolLer $arquivo
                foreach ($p in $daSecao) {
                    $v = $p.Valor
                    $chave = $v.Caminho -replace '^HK(LM|CU):\\', ''
                    foreach ($x in @($entradas | Where-Object { EntradaDoValor $_ $chave ([string]$v.Nome) })) { $entradas.Remove($x) }
                    $id = IdGpo $v.Caminho $v.Nome
                    if (-not $estadoGpo.ContainsKey($id)) { continue }
                    foreach ($o in @($estadoGpo[$id].Originais | Where-Object { $null -ne $_ })) {
                        $antiga = [pscustomobject]@{ Chave = [string]$o.Chave; Nome = [string]$o.Nome; Tipo = [uint32]$o.Tipo; Dados = [Convert]::FromBase64String([string]$o.Dados) }
                        if (-not (MesmosDados $antiga $v)) { [void]$entradas.Add($antiga) }
                    }
                }
                PolGravar $arquivo $entradas
                [void]$mudadas.Add($secao)
            } catch {
                Linha 'ERRO' ('Política de Grupo local não alterada: ' + $_.Exception.Message)
                foreach ($p in $daSecao) { $motivos[$p.Uid] = 'Política de Grupo local não alterada: ' + $_.Exception.Message }
            }
        }
        if ($mudadas.Count -gt 0) {
            try { GptAtualizar @($mudadas) } catch { Linha 'ERRO' ('gpt.ini da Política de Grupo local não atualizado: ' + $_.Exception.Message) }
            [void](RodarGpupdate)
        }
    }
    foreach ($p in @($filaSoltar)) {
        if (-not (ValorAplicado $p.Valor)) { continue }
        $erro = VoltarValor $p.Valor
        if ($erro) {
            $motivos[$p.Uid] = 'o Windows só solta depois de reiniciar'
            $estadoRun.Reiniciar = $true
            Linha 'AGUARDA' ($p.Nome + ' (o Windows só solta depois de reiniciar)')
        } else { Linha 'REATIVADO' $p.Nome }
    }
    $filaSoltar.Clear()
}
function DesfazerGrupoLocal {
    NovaSecao 'Grupo local'
    if (-not (Test-Path -LiteralPath $arquivoGpo)) {
        Linha 'NÃO EXISTE' 'Nada foi gravado na Política de Grupo local por este script'
        [void](RodarGpupdate)
        return
    }
    $estadoGpo = $null
    try {
        $estadoGpo = Import-Clixml -LiteralPath $arquivoGpo -ErrorAction Stop
        if ($estadoGpo -isnot [hashtable]) { throw 'formato inesperado' }
    } catch {
        Contar 'Grupo local' 'falha' 'arquivo de estado ilegível'
        Linha 'ERRO' ('Arquivo de estado da Política de Grupo local ilegível: ' + $_.Exception.Message)
        [void](RodarGpupdate)
        return
    }
    $pastaCopia = Join-Path $pasta ('copias-' + $carimbo + '\grupolocal')
    try { New-Item -ItemType Directory -Force -Path $pastaCopia -ErrorAction Stop | Out-Null; [void](CopiarArquivosGpo $pastaCopia) } catch { }
    $raiz = PastaGrupoLocal
    $falhaArquivo = @{}
    $mudadas = New-Object System.Collections.ArrayList
    foreach ($secao in @('Machine', 'User')) {
        $ids = @($estadoGpo.Keys | Where-Object { [string]$estadoGpo[$_].Secao -eq $secao })
        if ($ids.Count -eq 0) { continue }
        $arquivo = Join-Path $raiz ($secao + '\Registry.pol')
        $entradas = $null
        try { $entradas = PolLer $arquivo } catch {
            $msg = 'não consegui ler a Política de Grupo local: ' + $_.Exception.Message
            foreach ($id in $ids) { $falhaArquivo[$id] = $msg }
            continue
        }
        foreach ($id in $ids) {
            $e = $estadoGpo[$id]
            $remover = @($entradas | Where-Object { EntradaDoValor $_ ([string]$e.Chave) ([string]$e.Nome) })
            foreach ($x in $remover) { $entradas.Remove($x) }
            foreach ($o in @($e.Originais | Where-Object { $null -ne $_ })) {
                [void]$entradas.Add([pscustomobject]@{ Chave = [string]$o.Chave; Nome = [string]$o.Nome; Tipo = [uint32]$o.Tipo; Dados = [Convert]::FromBase64String([string]$o.Dados) })
            }
        }
        try { PolGravar $arquivo $entradas; [void]$mudadas.Add($secao) } catch {
            $msg = 'não consegui gravar a Política de Grupo local: ' + $_.Exception.Message
            foreach ($id in $ids) { $falhaArquivo[$id] = $msg }
        }
    }
    if ($mudadas.Count -gt 0) {
        try { GptAtualizar @($mudadas) } catch { Linha 'ERRO' ('gpt.ini da Política de Grupo local não atualizado: ' + $_.Exception.Message) }
    }
    [void](RodarGpupdate)
    $falhas = 0
    foreach ($id in @($estadoGpo.Keys)) {
        $e = $estadoGpo[$id]
        $rotulo = [string]$e.Chave + '|' + [string]$e.Nome
        if ($falhaArquivo.ContainsKey($id)) {
            Contar 'Grupo local' 'falha' ($rotulo + ': ' + $falhaArquivo[$id])
            Linha 'ERRO' ($rotulo + ': ' + $falhaArquivo[$id])
            $falhas++
            continue
        }
        if (@($e.Originais | Where-Object { $null -ne $_ }).Count -gt 0) {
            Contar 'Grupo local' 'ok' $rotulo
            Linha 'RESTAURADO' ($rotulo + ' (configuração anterior da Política de Grupo local)')
            continue
        }
        $raizReg = 'HKLM:\'
        if ([string]$e.Secao -eq 'User') { $raizReg = 'HKCU:\' }
        $caminho = $raizReg + [string]$e.Chave
        $agora = LerValorReg $caminho ([string]$e.Nome)
        if ($e.RegExistia) {
            if ($agora.Existia -and ([string]$agora.Valor -eq [string]$e.RegValor)) {
                Contar 'Grupo local' 'ok' $rotulo
                Linha 'RESTAURADO' $rotulo
                continue
            }
            try {
                if (-not (Test-Path -LiteralPath $caminho)) { New-Item -Path $caminho -Force -ErrorAction Stop | Out-Null }
                New-ItemProperty -LiteralPath $caminho -Name ([string]$e.Nome) -PropertyType ([string]$e.RegTipo) -Value $e.RegValor -Force -ErrorAction Stop | Out-Null
                Contar 'Grupo local' 'ok' $rotulo
                Linha 'RESTAURADO' $rotulo
            } catch {
                Contar 'Grupo local' 'falha' ($rotulo + ': ' + $_.Exception.Message)
                Linha 'ERRO' ($rotulo + ': ' + $_.Exception.Message)
                $falhas++
            }
            continue
        }
        if (-not $agora.Existia) {
            Contar 'Grupo local' 'ok' $rotulo
            Linha 'REMOVIDO' $rotulo
        } else {
            Contar 'Grupo local' 'falha' ($rotulo + ' (o Windows ainda não removeu; reinicie e confira)')
            Linha 'FALHOU' ($rotulo + ' (o Windows ainda não removeu; reinicie e confira)')
            $falhas++
        }
    }
    if ($falhas -eq 0) { MarcarUsado $arquivoGpo }
}
$estadosReg = @{}
$fontesMudadas = @{}
function NumeroDword($valor) {
    $n = [long]$valor
    if ($n -gt 2147483647) { $n = $n - 4294967296 }
    return [int]$n
}
function MesmoValor($lido, $valor) {
    if (-not $lido.Existia) { return $false }
    if ([string]$lido.Tipo -eq 'DWord' -and [string]$valor -match '^-?\d+$') { return ((NumeroDword $lido.Valor) -eq (NumeroDword $valor)) }
    return ([string]$lido.Valor -eq [string]$valor)
}
function GravarRegistro([string]$caminho, [string]$nome, [string]$tipo, $valor) {
    $erros = New-Object System.Collections.ArrayList
    if ($tipo -eq 'DWord') { $valor = NumeroDword $valor }
    try {
        if (-not (Test-Path -LiteralPath $caminho)) { New-Item -Path $caminho -Force -ErrorAction Stop | Out-Null }
        New-ItemProperty -LiteralPath $caminho -Name $nome -PropertyType $tipo -Value $valor -Force -ErrorAction Stop | Out-Null
    } catch { [void]$erros.Add($_.Exception.Message) }
    if (MesmoValor (LerValorReg $caminho $nome) $valor) { return '' }
    $tiposReg = @{ 'DWord' = 'REG_DWORD'; 'QWord' = 'REG_QWORD'; 'String' = 'REG_SZ'; 'ExpandString' = 'REG_EXPAND_SZ' }
    if ($tiposReg.ContainsKey($tipo)) {
        $dadosReg = [string]$valor
        if ($tipo -eq 'DWord' -and $valor -lt 0) { $dadosReg = [string]([long]$valor + 4294967296) }
        $codigo = -1
        try { & reg.exe add ($caminho -replace ':', '') /v $nome /t $tiposReg[$tipo] /d $dadosReg /f 2>&1 | Out-Null; $codigo = $LASTEXITCODE } catch { }
        if (MesmoValor (LerValorReg $caminho $nome) $valor) { return '' }
        if ($codigo -ne 0) { [void]$erros.Add('reg.exe código ' + $codigo) }
    }
    if ($erros.Count -eq 0) { [void]$erros.Add('o Windows não guardou o valor') }
    return (@($erros) -join ' | ')
}
function RemoverRegistro([string]$caminho, [string]$nome) {
    if (-not (LerValorReg $caminho $nome).Existia) { return '' }
    $erros = New-Object System.Collections.ArrayList
    try { Remove-ItemProperty -LiteralPath $caminho -Name $nome -Force -ErrorAction Stop } catch { [void]$erros.Add($_.Exception.Message) }
    if (-not (LerValorReg $caminho $nome).Existia) { return '' }
    $codigo = -1
    try { & reg.exe delete ($caminho -replace ':', '') /v $nome /f 2>&1 | Out-Null; $codigo = $LASTEXITCODE } catch { }
    if (-not (LerValorReg $caminho $nome).Existia) { return '' }
    [void]$erros.Add('reg.exe código ' + $codigo)
    return (@($erros) -join ' | ')
}
function EstadoDaFonte([string]$fonte) {
    if (-not $estadosReg.ContainsKey($fonte)) { $estadosReg[$fonte] = CarregarEstado $arquivosFonte[$fonte] }
    return $estadosReg[$fonte]
}
function SalvarFontes {
    foreach ($fonte in @($fontesMudadas.Keys)) {
        if (SalvarEstado $estadosReg[$fonte] $arquivosFonte[$fonte] 'Registro') { [void]$fontesMudadas.Remove($fonte) }
    }
}
function ChaveOriginal($v) {
    if ($v.Fonte -eq 'disco') { return [string]$v.Chave }
    return ([string]$v.Caminho + '|' + [string]$v.Nome)
}
function OriginalDe($v) {
    $estado = EstadoDaFonte $v.Fonte
    $id = ChaveOriginal $v
    if (-not $estado.ContainsKey($id)) { return $null }
    $e = $estado[$id]
    if ($v.Fonte -eq 'disco') { return [pscustomobject]@{ Existia = [bool]$e.ExistiaValor; Valor = $e.Valor; Tipo = $e.TipoVal } }
    return [pscustomobject]@{ Existia = [bool]$e.Existia; Valor = $e.Valor; Tipo = $e.Tipo }
}
function GuardarOriginal($v) {
    $estado = EstadoDaFonte $v.Fonte
    $id = ChaveOriginal $v
    if ($estado.ContainsKey($id)) { return }
    $atual = LerValorReg $v.Caminho $v.Nome
    if ($v.Fonte -eq 'disco') {
        $estado[$id] = @{ Tipo = 'reg'; ExistiaChave = (Test-Path -LiteralPath $v.Caminho); ExistiaValor = $atual.Existia; Valor = $atual.Valor; TipoVal = $atual.Tipo }
    } else {
        $estado[$id] = [pscustomobject]@{ Caminho = $v.Caminho; Nome = $v.Nome; Existia = $atual.Existia; Valor = $atual.Valor; Tipo = $atual.Tipo }
    }
    $fontesMudadas[$v.Fonte] = $true
}
function ValoresDoItem($item) {
    $lista = New-Object System.Collections.ArrayList
    foreach ($v in $item.Valores) {
        if ($v.Win -eq 'Win11' -and -not $ehWin11) { continue }
        if ($v.Win -eq 'Win10' -and $ehWin11) { continue }
        if ($null -eq $v.Valor -or [string]$v.Valor -eq '') { continue }
        [void]$lista.Add($v)
    }
    return ,$lista
}
function ValorAplicado($v) {
    return (MesmoValor (LerValorReg $v.Caminho $v.Nome) $v.Valor)
}
function EstadoReg($item) {
    $valores = ValoresDoItem $item
    if ($valores.Count -eq 0) { return 'naoexiste' }
    $aplicados = 0
    foreach ($v in $valores) { if (ValorAplicado $v) { $aplicados++ } }
    if ($aplicados -eq $valores.Count) { return 'desligado' }
    if ($aplicados -eq 0) { return 'ligado' }
    return 'parcial'
}
function DesligarReg($item) {
    $valores = ValoresDoItem $item
    if ($valores.Count -eq 0) { Linha 'NÃO EXISTE' ($item.Nome + ' (não se aplica a este Windows)'); return 'naoexiste' }
    $mudou = $false
    $aguarda = $false
    $falhas = New-Object System.Collections.ArrayList
    foreach ($v in $valores) {
        GuardarOriginal $v
        if (ValorAplicado $v) {
            [void]$aplicadosDireto.Add([pscustomobject]@{ Secao = 'Registro'; Tipo = 'ja'; Item = $v; Rotulo = $item.Nome; Original = (OriginalDe $v); Uid = $item.Uid })
            continue
        }
        $erro = GravarRegistro $v.Caminho $v.Nome $v.Tipo $v.Valor
        if (-not $erro) {
            $mudou = $true
            [void]$aplicadosDireto.Add([pscustomobject]@{ Secao = 'Registro'; Tipo = 'ok'; Item = $v; Rotulo = $item.Nome; Original = (OriginalDe $v); Uid = $item.Uid })
            continue
        }
        if (EhCaminhoPolitica $v.Caminho) {
            [void]$filaGpo.Add([pscustomobject]@{ Secao = 'Registro'; Rotulo = $item.Nome; Item = $v; Original = (OriginalDe $v); Id = (IdGpo $v.Caminho $v.Nome); Uid = $item.Uid })
            $aguarda = $true
            continue
        }
        [void]$falhas.Add($v.Nome + ': ' + $erro)
    }
    if ($falhas.Count -gt 0) {
        $motivos[$item.Uid] = (@($falhas) -join ' | ')
        Linha 'FALHOU' ($item.Nome + ' - ' + $motivos[$item.Uid])
        return 'falha'
    }
    if ($aguarda) { Linha 'AGUARDA' ($item.Nome + ' (o Windows bloqueou a gravação direta; vai pela Política de Grupo local)'); return 'aguarda' }
    if ($mudou) { Linha 'OK' $item.Nome; return 'ok' }
    Linha 'JÁ ESTAVA' $item.Nome
    return 'ja'
}
function ValorDeVolta($v) {
    $original = OriginalDe $v
    if ($null -ne $original) {
        if (-not $original.Existia) { return [pscustomobject]@{ Existia = $false; Valor = $null; Tipo = $null } }
        if ([string]$original.Valor -ne [string]$v.Valor) { return $original }
    }
    if ($null -eq $v.Padrao) { return [pscustomobject]@{ Existia = $false; Valor = $null; Tipo = $null } }
    return [pscustomobject]@{ Existia = $true; Valor = $v.Padrao; Tipo = $v.Tipo }
}
function VoltarValor($v) {
    $alvo = ValorDeVolta $v
    if ($alvo.Existia) { return (GravarRegistro $v.Caminho $v.Nome ([string]$alvo.Tipo) $alvo.Valor) }
    return (RemoverRegistro $v.Caminho $v.Nome)
}
function ReligarReg($item) {
    $valores = ValoresDoItem $item
    if ($valores.Count -eq 0) { Linha 'NÃO EXISTE' ($item.Nome + ' (não se aplica a este Windows)'); return 'naoexiste' }
    $mudou = $false
    $aguarda = $false
    $falhas = New-Object System.Collections.ArrayList
    foreach ($v in $valores) {
        GuardarOriginal $v
        $politica = EhCaminhoPolitica $v.Caminho
        if ($politica) { [void]$filaSoltar.Add([pscustomobject]@{ Valor = $v; Nome = $item.Nome; Uid = $item.Uid }) }
        if (-not (ValorAplicado $v)) { continue }
        $erro = VoltarValor $v
        if (-not $erro) { $mudou = $true; continue }
        if ($politica) { $aguarda = $true; continue }
        [void]$falhas.Add($v.Nome + ': ' + $erro)
    }
    if ($falhas.Count -gt 0) {
        $motivos[$item.Uid] = (@($falhas) -join ' | ')
        Linha 'FALHOU' ($item.Nome + ' - ' + $motivos[$item.Uid])
        return 'falha'
    }
    if ($aguarda) { Linha 'AGUARDA' ($item.Nome + ' (volta pela Política de Grupo local)'); return 'aguarda' }
    if ($mudou) { Linha 'REATIVADO' $item.Nome; return 'ok' }
    Linha 'JÁ ESTAVA' ($item.Nome + ' (já estava ativo)')
    return 'ja'
}
$cacheTarefas = @{ Mapa = $null }
$estadoTarefas = @{ Dados = $null; Mudou = $false }
function MapaTarefas {
    $mapa = @{}
    try {
        foreach ($t in @(Get-ScheduledTask -ErrorAction Stop)) {
            if ($null -eq $t) { continue }
            $mapa[([string]$t.TaskPath + [string]$t.TaskName).ToLowerInvariant()] = [string]$t.State
        }
    } catch { return $null }
    return $mapa
}
function TarefaCom([string]$pastaTarefa, [string]$nome) {
    try {
        $agendador = New-Object -ComObject 'Schedule.Service' -ErrorAction Stop
        $agendador.Connect()
        $caminho = $pastaTarefa.TrimEnd('\')
        if ($caminho -eq '') { $caminho = '\' }
        return $agendador.GetFolder($caminho).GetTask($nome)
    } catch { return $null }
}
function SituacaoTarefa([string]$pastaTarefa, [string]$nome) {
    $t = $null
    try { $t = Get-ScheduledTask -TaskPath $pastaTarefa -TaskName $nome -ErrorAction Stop } catch { $t = $null }
    if ($null -ne $t) { return [string]$t.State }
    $com = TarefaCom $pastaTarefa $nome
    if ($null -eq $com) { return '' }
    if ($com.Enabled) { return 'Ready' }
    return 'Disabled'
}
function EstadoTarefa($item) {
    $situacao = ''
    if ($null -ne $cacheTarefas.Mapa) {
        $id = ([string]$item.Pasta + [string]$item.Tarefa).ToLowerInvariant()
        if ($cacheTarefas.Mapa.ContainsKey($id)) { $situacao = [string]$cacheTarefas.Mapa[$id] }
    } else { $situacao = SituacaoTarefa $item.Pasta $item.Tarefa }
    if ($situacao -eq '') { return 'naoexiste' }
    if ($situacao -eq 'Disabled') { return 'desligado' }
    return 'ligado'
}
function CarregarTarefas {
    if ($null -eq $estadoTarefas.Dados) { $estadoTarefas.Dados = CarregarEstado $arquivoTarefas }
}
function GuardarTarefa($item, [string]$situacao) {
    CarregarTarefas
    $id = [string]$item.Pasta + [string]$item.Tarefa
    if ($estadoTarefas.Dados.ContainsKey($id)) { return }
    $estadoTarefas.Dados[$id] = [pscustomobject]@{ Pasta = [string]$item.Pasta; Nome = [string]$item.Tarefa; Estado = $situacao }
    $estadoTarefas.Mudou = $true
}
function SalvarTarefas {
    if (-not $estadoTarefas.Mudou) { return }
    if (SalvarEstado $estadoTarefas.Dados $arquivoTarefas 'Tarefas') { $estadoTarefas.Mudou = $false }
}
function MudarTarefa($item, [bool]$ligar) {
    $caminho = [string]$item.Pasta + [string]$item.Tarefa
    $erros = New-Object System.Collections.ArrayList
    try {
        if ($ligar) { Enable-ScheduledTask -TaskPath $item.Pasta -TaskName $item.Tarefa -ErrorAction Stop | Out-Null }
        else {
            try { Stop-ScheduledTask -TaskPath $item.Pasta -TaskName $item.Tarefa -ErrorAction Stop | Out-Null } catch { }
            Disable-ScheduledTask -TaskPath $item.Pasta -TaskName $item.Tarefa -ErrorAction Stop | Out-Null
        }
    } catch { [void]$erros.Add($_.Exception.Message) }
    if ((((SituacaoTarefa $item.Pasta $item.Tarefa) -ne 'Disabled')) -eq $ligar) { return '' }
    $chaveMudar = '/DISABLE'
    if ($ligar) { $chaveMudar = '/ENABLE' }
    $codigo = -1
    try { & schtasks.exe /Change /TN $caminho $chaveMudar 2>&1 | Out-Null; $codigo = $LASTEXITCODE } catch { }
    if ((((SituacaoTarefa $item.Pasta $item.Tarefa) -ne 'Disabled')) -eq $ligar) { return '' }
    [void]$erros.Add('schtasks código ' + $codigo)
    try {
        $com = TarefaCom $item.Pasta $item.Tarefa
        if ($null -ne $com) { $com.Enabled = $ligar }
    } catch { [void]$erros.Add($_.Exception.Message) }
    if ((((SituacaoTarefa $item.Pasta $item.Tarefa) -ne 'Disabled')) -eq $ligar) { return '' }
    return (@($erros) -join ' | ')
}
function DesligarTarefa($item) {
    $situacao = SituacaoTarefa $item.Pasta $item.Tarefa
    if ($situacao -eq '') { Linha 'NÃO EXISTE' ($item.Nome + ' (não existe neste Windows)'); return 'naoexiste' }
    GuardarTarefa $item $situacao
    if ($situacao -eq 'Disabled') { Linha 'JÁ ESTAVA' $item.Nome; return 'ja' }
    $erro = MudarTarefa $item $false
    if ($erro) { $motivos[$item.Uid] = $erro; Linha 'FALHOU' ($item.Nome + ' - ' + $erro); return 'falha' }
    Linha 'OK' $item.Nome
    return 'ok'
}
function ReligarTarefa($item) {
    $situacao = SituacaoTarefa $item.Pasta $item.Tarefa
    if ($situacao -eq '') { Linha 'NÃO EXISTE' ($item.Nome + ' (não existe neste Windows)'); return 'naoexiste' }
    GuardarTarefa $item $situacao
    if ($situacao -ne 'Disabled') { Linha 'JÁ ESTAVA' ($item.Nome + ' (já estava ativa)'); return 'ja' }
    $erro = MudarTarefa $item $true
    if ($erro) { $motivos[$item.Uid] = $erro; Linha 'FALHOU' ($item.Nome + ' - ' + $erro); return 'falha' }
    Linha 'REATIVADO' $item.Nome
    return 'ok'
}
function DesfazerTarefas([string]$secao) {
    NovaSecao $secao
    if (-not (Test-Path -LiteralPath $arquivoTarefas)) { Linha 'NÃO EXISTE' ($secao + ': nada guardado para desfazer'); return }
    $estado = $null
    try {
        $estado = Import-Clixml -LiteralPath $arquivoTarefas -ErrorAction Stop
        if ($estado -isnot [hashtable]) { throw 'formato inesperado' }
    } catch {
        Contar $secao 'falha' 'arquivo de estado ilegível'
        Linha 'ERRO' ('Arquivo de estado ilegível: ' + $_.Exception.Message)
        return
    }
    $falhasAntes = $placar[$secao].falha
    foreach ($id in @($estado.Keys)) {
        $e = $estado[$id]
        $provisorio = [pscustomobject]@{ Pasta = [string]$e.Pasta; Tarefa = [string]$e.Nome }
        $situacao = SituacaoTarefa $provisorio.Pasta $provisorio.Tarefa
        if ($situacao -eq '') { Contar $secao 'naoexiste' $id; Linha 'NÃO EXISTE' $id; continue }
        $queroLigada = ([string]$e.Estado -ne 'Disabled')
        if (($situacao -ne 'Disabled') -eq $queroLigada) { Contar $secao 'ja' $id; Linha 'MANTIDA' ($id + ' (já está como era antes)'); continue }
        $erro = MudarTarefa $provisorio $queroLigada
        if ($erro) {
            Contar $secao 'falha' ($id + ': ' + $erro)
            Linha 'ERRO' ($id + ': ' + $erro)
        } else {
            Contar $secao 'ok' $id
            Linha 'RESTAURADO' $id
        }
    }
    if ($placar[$secao].falha -eq $falhasAntes) { MarcarUsado $arquivoTarefas }
}
function ServicoExiste([string]$nome) {
    return (Test-Path -LiteralPath ('HKLM:\SYSTEM\CurrentControlSet\Services\' + $nome))
}
function ModoAtual([string]$nome) {
    $p = Get-ItemProperty -LiteralPath ('HKLM:\SYSTEM\CurrentControlSet\Services\' + $nome) -ErrorAction Stop
    $inicio = [int]$p.Start
    $atraso = 0
    if ($null -ne $p.PSObject.Properties['DelayedAutostart']) { $atraso = [int]$p.DelayedAutostart }
    if ($inicio -eq 4) { return 'disabled' }
    if ($inicio -eq 3) { return 'demand' }
    if ($inicio -eq 2 -and $atraso -eq 1) { return 'delayed-auto' }
    if ($inicio -eq 2) { return 'auto' }
    return ('outro-' + $inicio)
}
function NomeModo([string]$modo) {
    $nomes = @{ 'disabled' = 'Desativado'; 'demand' = 'Manual'; 'auto' = 'Automático'; 'delayed-auto' = 'Automático (atraso)' }
    if ($nomes.ContainsKey($modo)) { return $nomes[$modo] }
    return $modo
}
function TextoSaida($saida) {
    $t = (@($saida) | ForEach-Object { [string]$_ }) -join ' '
    return (($t -replace '\s+', ' ').Trim())
}
function DefinirModo([string]$nome, [string]$modo) {
    $detalhes = New-Object System.Collections.ArrayList
    $saida = $null
    $codigo = -1
    try { $saida = & sc.exe config $nome start= $modo 2>&1; $codigo = $LASTEXITCODE } catch { $saida = $_.Exception.Message }
    if ((ModoAtual $nome) -eq $modo) { return [pscustomobject]@{ Ok = $true; Metodo = 'sc'; Detalhe = '' } }
    [void]$detalhes.Add('sc.exe código ' + $codigo + ': ' + (TextoSaida $saida))
    $tiposServico = @{ 'disabled' = 'Disabled'; 'demand' = 'Manual'; 'auto' = 'Automatic' }
    if ($tiposServico.ContainsKey($modo)) {
        try { Set-Service -Name $nome -StartupType $tiposServico[$modo] -ErrorAction Stop } catch { [void]$detalhes.Add('Set-Service: ' + $_.Exception.Message) }
        if ((ModoAtual $nome) -eq $modo) { return [pscustomobject]@{ Ok = $true; Metodo = 'servico'; Detalhe = '' } }
    }
    $valores = @{ 'disabled' = 4; 'demand' = 3; 'auto' = 2; 'delayed-auto' = 2 }
    $chave = 'HKLM:\SYSTEM\CurrentControlSet\Services\' + $nome
    try {
        New-ItemProperty -LiteralPath $chave -Name 'Start' -PropertyType DWord -Value $valores[$modo] -Force -ErrorAction Stop | Out-Null
        if ($modo -eq 'delayed-auto') { New-ItemProperty -LiteralPath $chave -Name 'DelayedAutostart' -PropertyType DWord -Value 1 -Force -ErrorAction Stop | Out-Null }
        elseif ($modo -eq 'auto' -and (LerValorReg $chave 'DelayedAutostart').Existia) { New-ItemProperty -LiteralPath $chave -Name 'DelayedAutostart' -PropertyType DWord -Value 0 -Force -ErrorAction Stop | Out-Null }
    } catch { [void]$detalhes.Add('registro: ' + $_.Exception.Message) }
    if ((ModoAtual $nome) -eq $modo) { return [pscustomobject]@{ Ok = $true; Metodo = 'registro'; Detalhe = '' } }
    return [pscustomobject]@{ Ok = $false; Metodo = ''; Detalhe = (@($detalhes) -join ' | ') }
}
function ObterServico([string]$nome) {
    $svc = $null
    try { $svc = Get-Service -Name $nome -ErrorAction Stop } catch { $svc = $null }
    if ($null -ne $svc) { return $svc }
    try {
        $svc = New-Object System.ServiceProcess.ServiceController($nome)
        [void][string]$svc.Status
        return $svc
    } catch { return $null }
}
function EncerrarProcessoDoServico([string]$nome) {
    try {
        $info = Get-CimInstance -ClassName Win32_Service -Filter ("Name='" + $nome + "'") -ErrorAction Stop | Select-Object -First 1
        if ($null -eq $info) { return $false }
        $processo = [int]$info.ProcessId
        if ($processo -le 4) { return $false }
        $juntos = @(Get-CimInstance -ClassName Win32_Service -Filter ('ProcessId=' + $processo) -ErrorAction Stop)
        if ($juntos.Count -ne 1) { return $false }
        Stop-Process -Id $processo -Force -ErrorAction Stop
        Start-Sleep -Milliseconds 700
        $svc = ObterServico $nome
        return ($null -eq $svc -or [string]$svc.Status -eq 'Stopped')
    } catch { return $false }
}
function PararServico([string]$nome) {
    $atual = ObterServico $nome
    if ($null -eq $atual -or [string]$atual.Status -eq 'Stopped') { return '' }
    try {
        if ([string]$atual.Status -ne 'StopPending') { $atual.Stop() }
        $atual.WaitForStatus([System.ServiceProcess.ServiceControllerStatus]::Stopped, [TimeSpan]::FromSeconds(20))
        return ' - parado agora'
    } catch { }
    if (EncerrarProcessoDoServico $nome) { return ' - parado agora (o processo foi encerrado)' }
    $estadoRun.Reiniciar = $true
    return ' - para de vez ao reiniciar'
}
function IniciarServico([string]$nome) {
    $atual = ObterServico $nome
    if ($null -eq $atual) { return ' - inicia ao reiniciar' }
    try {
        if ([string]$atual.Status -eq 'Running') { return '' }
        if ([string]$atual.Status -ne 'StartPending') { $atual.Start() }
        $atual.WaitForStatus([System.ServiceProcess.ServiceControllerStatus]::Running, [TimeSpan]::FromSeconds(20))
        return ' - iniciado agora'
    } catch {
        $estadoRun.Reiniciar = $true
        return ' - inicia ao reiniciar'
    }
}
function AnalisarDependentes([string]$nome, [string[]]$lista) {
    $bloqueio = New-Object System.Collections.ArrayList
    $outros = New-Object System.Collections.ArrayList
    $dependentes = @()
    try {
        $svc = ObterServico $nome
        if ($null -ne $svc) { $dependentes = @($svc.DependentServices) }
    } catch { $dependentes = @() }
    foreach ($d in $dependentes) {
        if ($null -eq $d) { continue }
        $nomeDep = [string]$d.ServiceName
        if ($lista -contains $nomeDep) { continue }
        $protegido = $false
        foreach ($padrao in $protegidos) { if ($nomeDep -like $padrao) { $protegido = $true } }
        if ($protegido) { [void]$bloqueio.Add($nomeDep) } else { [void]$outros.Add($nomeDep) }
    }
    return [pscustomobject]@{ Bloqueio = (@($bloqueio) -join ', '); Outros = (@($outros) -join ', ') }
}
function ServicoResisteAoInicio([string]$nome) {
    $svc = ObterServico $nome
    if ($null -eq $svc) { return '' }
    if ([string]$svc.Status -ne 'Stopped') { return '' }
    try { & sc.exe start $nome 2>&1 | Out-Null } catch { }
    Start-Sleep -Milliseconds 150
    $svc = ObterServico $nome
    if ($null -eq $svc -or [string]$svc.Status -eq 'Stopped') { return ' - testado: não liga' }
    [void](PararServico $nome)
    $estadoRun.Reiniciar = $true
    return ' - o Windows só respeita depois de reiniciar'
}
function ReligarEssenciais {
    foreach ($s in $essenciais) {
        $rotulo = $s.Descricao + ' [' + $s.Nome + '] - essencial, fica ligado'
        try {
            if (-not (ServicoExiste $s.Nome)) { Contar 'Serviços' 'naoexiste' $rotulo; Linha 'NÃO EXISTE' $rotulo; continue }
            $modo = ModoAtual $s.Nome
            if ($modo -eq $s.Modo -or ($s.Modo -eq 'auto' -and $modo -eq 'delayed-auto')) {
                $nota = IniciarServico $s.Nome
                Contar 'Serviços' 'ja' $rotulo
                Linha 'JÁ ESTAVA' ($rotulo + ' (' + (NomeModo $modo) + ')' + $nota)
                continue
            }
            $r = DefinirModo $s.Nome $s.Modo
            if (-not $r.Ok) {
                Contar 'Serviços' 'falha' ($rotulo + ': ' + $r.Detalhe)
                Linha 'FALHOU' ($rotulo + ' - ' + $r.Detalhe)
                continue
            }
            $nota = ''
            if ($r.Metodo -eq 'registro') { $nota = ' - pelo registro, vale depois de reiniciar' } else { $nota = IniciarServico $s.Nome }
            Contar 'Serviços' 'ok' $rotulo
            Linha 'OK' ($rotulo + ' (era ' + (NomeModo $modo) + ', agora ' + (NomeModo $s.Modo) + ')' + $nota)
        } catch {
            Contar 'Serviços' 'falha' ($rotulo + ': ' + $_.Exception.Message)
            Linha 'ERRO' ($rotulo + ': ' + $_.Exception.Message)
        }
    }
}
function AtivarPrivilegios {
    if ($privilegios.Tentado) { return [bool]$privilegios.Ok }
    $privilegios.Tentado = $true
    $codigo = @'
using System;
using System.Runtime.InteropServices;
public static class OtimizacaoPrivilegio
{
    [StructLayout(LayoutKind.Sequential, Pack = 1)]
    private struct TokPriv1Luid
    {
        public int Count;
        public long Luid;
        public int Attr;
    }
    [DllImport("advapi32.dll", SetLastError = true)]
    private static extern bool OpenProcessToken(IntPtr processo, int acesso, ref IntPtr token);
    [DllImport("advapi32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    private static extern bool LookupPrivilegeValue(string sistema, string nome, ref long luid);
    [DllImport("advapi32.dll", SetLastError = true)]
    private static extern bool AdjustTokenPrivileges(IntPtr token, bool desativarTodos, ref TokPriv1Luid novo, int tamanho, IntPtr anterior, IntPtr tamanhoAnterior);
    [DllImport("kernel32.dll")]
    private static extern IntPtr GetCurrentProcess();
    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool CloseHandle(IntPtr alca);
    public static int Ativar(string nome)
    {
        IntPtr token = IntPtr.Zero;
        if (!OpenProcessToken(GetCurrentProcess(), 0x28, ref token)) { return Marshal.GetLastWin32Error(); }
        try
        {
            TokPriv1Luid tp;
            tp.Count = 1;
            tp.Luid = 0;
            tp.Attr = 2;
            if (!LookupPrivilegeValue(null, nome, ref tp.Luid)) { return Marshal.GetLastWin32Error(); }
            if (!AdjustTokenPrivileges(token, false, ref tp, 0, IntPtr.Zero, IntPtr.Zero)) { return Marshal.GetLastWin32Error(); }
            return Marshal.GetLastWin32Error();
        }
        finally
        {
            CloseHandle(token);
        }
    }
}
'@
    try {
        if ($null -eq ('OtimizacaoPrivilegio' -as [type])) { Add-Type -TypeDefinition $codigo -Language CSharp -ErrorAction Stop }
    } catch {
        $privilegios.Detalhe = 'não consegui preparar os privilégios de administrador (' + $_.Exception.Message + ')'
        return $false
    }
    $falhas = New-Object System.Collections.ArrayList
    foreach ($nomePriv in @('SeTakeOwnershipPrivilege', 'SeRestorePrivilege', 'SeBackupPrivilege')) {
        $codigoPriv = -1
        try { $codigoPriv = [int]([OtimizacaoPrivilegio]::Ativar($nomePriv)) } catch { }
        if ($codigoPriv -ne 0) { [void]$falhas.Add($nomePriv + ' (código ' + $codigoPriv + ')') }
    }
    if ($falhas.Count -gt 0) {
        $privilegios.Detalhe = 'privilégios não ativados: ' + (@($falhas) -join ', ')
        return $false
    }
    $privilegios.Ok = $true
    return $true
}
function ChaveServico([string]$nome) {
    return ('SYSTEM\CurrentControlSet\Services\' + $nome)
}
function AbrirChaveServico([string]$nome, [System.Security.AccessControl.RegistryRights]$direitos) {
    return [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey((ChaveServico $nome), [Microsoft.Win32.RegistryKeyPermissionCheck]::ReadWriteSubTree, $direitos)
}
function LerSeguranca([string]$nome) {
    $k = $null
    try {
        $k = AbrirChaveServico $nome ([System.Security.AccessControl.RegistryRights]::ReadPermissions)
        if ($null -eq $k) { return $null }
        $secoes = [System.Security.AccessControl.AccessControlSections]'Owner, Access'
        $seg = $k.GetAccessControl($secoes)
        return [pscustomobject]@{ Sddl = $seg.GetSecurityDescriptorSddlForm($secoes); Seguranca = $seg }
    } catch {
        return $null
    } finally {
        if ($null -ne $k) { $k.Close() }
    }
}
function EstaTravada($seguranca) {
    if ($null -eq $seguranca) { return $false }
    if (-not $seguranca.AreAccessRulesProtected) { return $false }
    $temRegra = $false
    foreach ($r in $seguranca.GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier])) {
        if ([string]$r.AccessControlType -ne 'Allow') { continue }
        $temRegra = $true
        $mascara = [long]$r.RegistryRights
        if (($mascara -band 0x50090026) -ne 0) { return $false }
        if ((($mascara -band 0x40000) -ne 0) -and [string]$r.IdentityReference.Value -ne 'S-1-5-32-544') { return $false }
    }
    return $temRegra
}
function GravarDacl([string]$nome, [string]$sddl) {
    $k = $null
    try {
        $k = AbrirChaveServico $nome ([System.Security.AccessControl.RegistryRights]'ChangePermissions, ReadPermissions')
        if ($null -eq $k) { throw 'chave do serviço não encontrada' }
        $seg = New-Object System.Security.AccessControl.RegistrySecurity
        $seg.SetSecurityDescriptorSddlForm($sddl, [System.Security.AccessControl.AccessControlSections]::Access)
        $k.SetAccessControl($seg)
    } finally {
        if ($null -ne $k) { $k.Close() }
    }
}
function GravarDono([string]$nome, [string]$sid) {
    $k = $null
    try {
        $k = AbrirChaveServico $nome ([System.Security.AccessControl.RegistryRights]::TakeOwnership)
        if ($null -eq $k) { throw 'chave do serviço não encontrada' }
        $seg = New-Object System.Security.AccessControl.RegistrySecurity
        $seg.SetOwner((New-Object System.Security.Principal.SecurityIdentifier -ArgumentList $sid))
        $k.SetAccessControl($seg)
    } finally {
        if ($null -ne $k) { $k.Close() }
    }
}
function DonoAtual($info) {
    try {
        $d = $info.Seguranca.GetOwner([System.Security.Principal.SecurityIdentifier])
        if ($null -ne $d) { return [string]$d.Value }
    } catch { }
    return ''
}
function AbrirEscrita([string]$nome, $info) {
    $r = [pscustomobject]@{ Ok = $false; DonoTrocado = $false; Dono = (DonoAtual $info); Detalhe = '' }
    $erroDireto = ''
    try {
        GravarDacl $nome $sddlTemporario
        $r.Ok = $true
        return $r
    } catch {
        $erroDireto = $_.Exception.Message
    }
    if (-not (AtivarPrivilegios)) {
        $r.Detalhe = 'o Windows negou acesso à chave (' + $erroDireto + ') e ' + $privilegios.Detalhe
        return $r
    }
    try {
        GravarDono $nome 'S-1-5-32-544'
        $r.DonoTrocado = $true
        GravarDacl $nome $sddlTemporario
        $r.Ok = $true
    } catch {
        $r.Detalhe = 'não consegui abrir a chave para mudança: ' + $_.Exception.Message
    }
    return $r
}
function DevolverDono([string]$nome, $abertura) {
    if (-not $abertura.DonoTrocado) { return '' }
    if (-not $abertura.Dono -or $abertura.Dono -eq 'S-1-5-32-544') { return '' }
    try {
        GravarDono $nome $abertura.Dono
        return ''
    } catch {
        return ('o dono original da chave não voltou: ' + $_.Exception.Message)
    }
}
function FecharEscrita([string]$nome, [string]$sddlFinal, $abertura) {
    $erros = New-Object System.Collections.ArrayList
    try { GravarDacl $nome $sddlFinal } catch { [void]$erros.Add('permissões: ' + $_.Exception.Message) }
    $erroDono = DevolverDono $nome $abertura
    if ($erroDono) { [void]$erros.Add($erroDono) }
    return (@($erros) -join ' | ')
}
function RegistrarOriginal($estado, [string]$nome, $info) {
    $modo = ModoAtual $nome
    $sddl = ''
    if ($null -ne $info -and -not (EstaTravada $info.Seguranca)) { $sddl = [string]$info.Sddl }
    if (-not $estado.ContainsKey($nome)) {
        $estado[$nome] = [pscustomobject]@{ Nome = $nome; Modo = $modo; Sddl = $sddl }
        return
    }
    $e = $estado[$nome]
    if ($null -eq $e.PSObject.Properties['Sddl']) {
        $estado[$nome] = [pscustomobject]@{ Nome = [string]$e.Nome; Modo = [string]$e.Modo; Sddl = $sddl }
    }
}
function SddlParaVoltar($estado, [string]$nome) {
    if ($estado.ContainsKey($nome)) {
        $e = $estado[$nome]
        if ($null -ne $e.PSObject.Properties['Sddl'] -and [string]$e.Sddl) { return [string]$e.Sddl }
    }
    return $sddlHerdar
}
function PadraoDoServico([string]$nome) {
    foreach ($item in $servicos) {
        foreach ($s in $item.Servicos) {
            if ([string]$s.Nome -eq $nome) {
                if ($ehWin11) { return [string]$s.P11 }
                return [string]$s.P10
            }
        }
    }
    return 'demand'
}
function NovoResultadoModo {
    return [pscustomobject]@{ Ok = $true; Metodo = ''; Detalhe = '' }
}
function BloquearServico([string]$secao, $estado, [string]$nome, [string]$rotulo) {
    if (-not (ServicoExiste $nome)) { Contar $secao 'naoexiste' $rotulo; Linha 'NÃO EXISTE' $rotulo; return 'naoexiste' }
    $info = LerSeguranca $nome
    if ($null -eq $info) {
        Contar $secao 'falha' ($rotulo + ': não consegui ler as permissões da chave')
        Linha 'ERRO' ($rotulo + ': não consegui ler as permissões da chave')
        return 'falha'
    }
    RegistrarOriginal $estado $nome $info
    $modo = ModoAtual $nome
    if ($modo -eq 'disabled' -and (EstaTravada $info.Seguranca)) {
        $nota = (PararServico $nome) + (ServicoResisteAoInicio $nome)
        Contar $secao 'ja' $rotulo
        Linha 'JÁ ESTAVA' ($rotulo + ' (desativado e travado)' + $nota)
        return 'ja'
    }
    $dep = AnalisarDependentes $nome $nomesServicos
    if ($dep.Bloqueio) {
        Contar $secao 'pulou' $rotulo
        Linha 'PULOU' ($rotulo + ' (um serviço importante depende dele: ' + $dep.Bloqueio + ')')
        return 'pulou'
    }
    $abertura = AbrirEscrita $nome $info
    if (-not $abertura.Ok) {
        $texto = $rotulo + ': ' + $abertura.Detalhe
        $erroDono = DevolverDono $nome $abertura
        if ($erroDono) { $texto = $texto + ' | ' + $erroDono }
        Contar $secao 'falha' $texto
        Linha 'FALHOU' $texto
        return 'falha'
    }
    $r = NovoResultadoModo
    if ($modo -ne 'disabled') { $r = DefinirModo $nome 'disabled' }
    $notaParar = ''
    if ($r.Ok) { $notaParar = PararServico $nome }
    $desativado = $false
    try { $desativado = ((ModoAtual $nome) -eq 'disabled') } catch { }
    $sddlFinal = $sddlTrava
    if (-not $desativado) { $sddlFinal = SddlParaVoltar $estado $nome }
    $erroFinal = FecharEscrita $nome $sddlFinal $abertura
    if (-not $r.Ok -or -not $desativado) {
        $motivo = $r.Detalhe
        if (-not $motivo) { $motivo = 'não ficou desativado' }
        $texto = $rotulo + ' - ' + $motivo
        if ($erroFinal) { $texto = $texto + ' | ' + $erroFinal }
        Contar $secao 'falha' $texto
        Linha 'FALHOU' $texto
        return 'falha'
    }
    $depois = LerSeguranca $nome
    if ($erroFinal -or $null -eq $depois -or -not (EstaTravada $depois.Seguranca)) {
        $texto = $rotulo + ': ficou desativado, mas a trava não foi confirmada'
        if ($erroFinal) { $texto = $texto + ' (' + $erroFinal + ')' }
        Contar $secao 'falha' $texto
        Linha 'FALHOU' $texto
        return 'falha'
    }
    $nota = ''
    if ($r.Metodo -eq 'registro') {
        $nota = ' - pelo registro, vale depois de reiniciar'
        $estadoRun.Reiniciar = $true
    }
    $nota = $nota + $notaParar + (ServicoResisteAoInicio $nome)
    if ($dep.Outros) { $nota = $nota + ' - também deixa sem iniciar: ' + $dep.Outros }
    Contar $secao 'ok' $rotulo
    Linha 'OK' ($rotulo + ' (era ' + (NomeModo $modo) + ', agora desativado e travado)' + $nota)
    return 'ok'
}
function LiberarServico([string]$secao, $estado, [string]$nome, [string]$alvo, [string]$rotulo) {
    if (-not (ServicoExiste $nome)) { Contar $secao 'naoexiste' $rotulo; Linha 'NÃO EXISTE' $rotulo; return 'naoexiste' }
    $info = LerSeguranca $nome
    if ($null -eq $info) {
        Contar $secao 'falha' ($rotulo + ': não consegui ler as permissões da chave')
        Linha 'ERRO' ($rotulo + ': não consegui ler as permissões da chave')
        return 'falha'
    }
    RegistrarOriginal $estado $nome $info
    $modo = ModoAtual $nome
    $sddlVolta = SddlParaVoltar $estado $nome
    $permissaoOk = (-not (EstaTravada $info.Seguranca)) -and ($sddlVolta -eq $sddlHerdar -or [string]$info.Sddl -eq $sddlVolta)
    if ($permissaoOk -and $modo -eq $alvo) {
        $nota = ''
        if ($alvo -ne 'demand') { $nota = IniciarServico $nome }
        Contar $secao 'ja' $rotulo
        Linha 'JÁ ESTAVA' ($rotulo + ' (liberado, ' + (NomeModo $alvo) + ')' + $nota)
        return 'ja'
    }
    $abertura = AbrirEscrita $nome $info
    if (-not $abertura.Ok) {
        $texto = $rotulo + ': ' + $abertura.Detalhe
        $erroDono = DevolverDono $nome $abertura
        if ($erroDono) { $texto = $texto + ' | ' + $erroDono }
        Contar $secao 'falha' $texto
        Linha 'FALHOU' $texto
        return 'falha'
    }
    $r = NovoResultadoModo
    if ($modo -ne $alvo) { $r = DefinirModo $nome $alvo }
    $erroFinal = FecharEscrita $nome $sddlVolta $abertura
    if (-not $r.Ok) {
        $texto = $rotulo + ' - ' + $r.Detalhe
        if ($erroFinal) { $texto = $texto + ' | ' + $erroFinal }
        Contar $secao 'falha' $texto
        Linha 'FALHOU' $texto
        return 'falha'
    }
    if ($erroFinal) {
        $texto = $rotulo + ': ficou ' + (NomeModo $alvo) + ', mas as permissões originais não voltaram (' + $erroFinal + ')'
        Contar $secao 'falha' $texto
        Linha 'FALHOU' $texto
        return 'falha'
    }
    $nota = ''
    if ($r.Metodo -eq 'registro') {
        $nota = ' - pelo registro, vale depois de reiniciar'
        $estadoRun.Reiniciar = $true
    } elseif ($alvo -ne 'demand') {
        $nota = IniciarServico $nome
    }
    Contar $secao 'ok' $rotulo
    Linha 'OK' ($rotulo + ' (era ' + (NomeModo $modo) + ', agora ' + (NomeModo $alvo) + ', sem trava)' + $nota)
    return 'ok'
}
function RestaurarServico([string]$secao, $estado, [string]$nome) {
    $e = $estado[$nome]
    $alvo = [string]$e.Modo
    if ($alvo -notin @('disabled', 'demand', 'auto', 'delayed-auto')) {
        Contar $secao 'falha' ($nome + ': modo original desconhecido ' + $alvo)
        Linha 'ERRO' ($nome + ': modo original desconhecido ' + $alvo)
        return
    }
    if (-not (ServicoExiste $nome)) { Contar $secao 'naoexiste' $nome; Linha 'NÃO EXISTE' $nome; return }
    $info = LerSeguranca $nome
    if ($null -eq $info) {
        Contar $secao 'falha' ($nome + ': não consegui ler as permissões da chave')
        Linha 'ERRO' ($nome + ': não consegui ler as permissões da chave')
        return
    }
    $modo = ModoAtual $nome
    $sddlVolta = SddlParaVoltar $estado $nome
    $permissaoOk = (-not (EstaTravada $info.Seguranca)) -and ($sddlVolta -eq $sddlHerdar -or [string]$info.Sddl -eq $sddlVolta)
    if ($permissaoOk -and $modo -eq $alvo) {
        $nota = ''
        if ($alvo -eq 'auto' -or $alvo -eq 'delayed-auto') { $nota = IniciarServico $nome }
        Contar $secao 'ja' $nome
        Linha 'MANTIDA' ($nome + ' (já estava ' + (NomeModo $alvo) + ', sem trava)' + $nota)
        return
    }
    $abertura = AbrirEscrita $nome $info
    if (-not $abertura.Ok) {
        $texto = $nome + ': ' + $abertura.Detalhe
        $erroDono = DevolverDono $nome $abertura
        if ($erroDono) { $texto = $texto + ' | ' + $erroDono }
        Contar $secao 'falha' $texto
        Linha 'FALHOU' $texto
        return
    }
    $r = NovoResultadoModo
    if ($modo -ne $alvo) { $r = DefinirModo $nome $alvo }
    $erroFinal = FecharEscrita $nome $sddlVolta $abertura
    if (-not $r.Ok) {
        $texto = $nome + ' - ' + $r.Detalhe
        if ($erroFinal) { $texto = $texto + ' | ' + $erroFinal }
        Contar $secao 'falha' $texto
        Linha 'FALHOU' $texto
        return
    }
    if ($erroFinal) {
        $texto = $nome + ': voltou para ' + (NomeModo $alvo) + ', mas as permissões originais não voltaram (' + $erroFinal + ')'
        Contar $secao 'falha' $texto
        Linha 'FALHOU' $texto
        return
    }
    $nota = ''
    if ($r.Metodo -eq 'registro') { $nota = ' - pelo registro, vale depois de reiniciar' }
    elseif ($alvo -eq 'auto' -or $alvo -eq 'delayed-auto') { $nota = IniciarServico $nome }
    $origem = ''
    if ($sddlVolta -eq $sddlHerdar) { $origem = ' (permissões padrão, não havia cópia das originais)' }
    Contar $secao 'ok' $nome
    Linha 'RESTAURADO' ($nome + ' (' + (NomeModo $alvo) + ', sem trava)' + $origem + $nota)
}
function RestaurarSemEstado([string]$secao, [string]$nome) {
    $provisorio = @{}
    $provisorio[$nome] = [pscustomobject]@{ Nome = $nome; Modo = (PadraoDoServico $nome); Sddl = '' }
    RestaurarServico $secao $provisorio $nome
}
function DesfazerServicos {
    NovaSecao 'Serviços'
    $falhasAntes = $placar['Serviços'].falha
    $estado = @{}
    $temArquivo = Test-Path -LiteralPath $arquivoServicos
    $legivel = $true
    if ($temArquivo) {
        try {
            $lido = Import-Clixml -LiteralPath $arquivoServicos -ErrorAction Stop
            if ($lido -isnot [hashtable]) { throw 'formato inesperado' }
            $estado = $lido
        } catch {
            $legivel = $false
            Contar 'Serviços' 'falha' 'arquivo de estado ilegível'
            Linha 'ERRO' ('Arquivo de estado ilegível: ' + $_.Exception.Message + ' - vou só destravar o que estiver travado')
        }
    } else {
        Linha 'INFO' ('Sem arquivo de estado (' + $arquivoServicos + '); vou só destravar o que estiver travado')
    }
    $chaves = @($estado.Keys | ForEach-Object { [string]$_ })
    $sequencia = @($ordemServicosReverter | Where-Object { $chaves -contains $_ }) + @($chaves | Where-Object { $ordemServicosReverter -notcontains $_ })
    foreach ($nome in $sequencia) {
        try {
            RestaurarServico 'Serviços' $estado ([string]$nome)
        } catch {
            Contar 'Serviços' 'falha' ($nome + ': ' + $_.Exception.Message)
            Linha 'ERRO' ($nome + ': ' + $_.Exception.Message)
        }
    }
    foreach ($nome in $nomesServicos) {
        if ($chaves -contains $nome) { continue }
        if (-not (ServicoExiste $nome)) { continue }
        $info = LerSeguranca $nome
        if ($null -eq $info -or -not (EstaTravada $info.Seguranca)) { continue }
        try {
            RestaurarSemEstado 'Serviços' $nome
        } catch {
            Contar 'Serviços' 'falha' ($nome + ': ' + $_.Exception.Message)
            Linha 'ERRO' ($nome + ': ' + $_.Exception.Message)
        }
    }
    if ($placar['Serviços'].falha -eq $falhasAntes) {
        if ($temArquivo -and $legivel) { MarcarUsado $arquivoServicos }
        if (Test-Path -LiteralPath $arquivoLiberados) { MarcarUsado $arquivoLiberados }
    }
}
function EstadoServico([string]$nome) {
    if (-not (ServicoExiste $nome)) { return 'naoexiste' }
    $modo = 'outro'
    try { $modo = ModoAtual $nome } catch { }
    $info = LerSeguranca $nome
    $travada = $false
    if ($null -ne $info) { $travada = EstaTravada $info.Seguranca }
    if ($travada -and $modo -eq 'disabled') { return 'bloqueado' }
    if ($travada) { return 'parcial' }
    if ($modo -eq 'disabled') { return 'desativado' }
    return 'ativo'
}
$estadoServicos = @{ Dados = $null }
function CarregarServicos {
    if ($null -eq $estadoServicos.Dados) { $estadoServicos.Dados = CarregarEstado $arquivoServicos }
}
function ResumirCodigos($codigos) {
    if ($codigos -contains 'falha') { return 'falha' }
    if ($codigos -contains 'pulou') { return 'pulou' }
    if ($codigos -contains 'ok') { return 'ok' }
    if ($codigos -contains 'ja') { return 'ja' }
    return 'naoexiste'
}
function EstadoItemServico($item) {
    $lista = New-Object System.Collections.ArrayList
    foreach ($s in $item.Servicos) {
        $e = EstadoServico ([string]$s.Nome)
        if ($e -ne 'naoexiste') { [void]$lista.Add($e) }
    }
    if ($lista.Count -eq 0) { return 'naoexiste' }
    $unicos = @($lista | Select-Object -Unique)
    if ($unicos.Count -gt 1) { return 'parcial' }
    if ($unicos[0] -eq 'bloqueado') { return 'desligado' }
    if ($unicos[0] -eq 'desativado') { return 'solto' }
    if ($unicos[0] -eq 'ativo') { return 'ligado' }
    return 'parcial'
}
function GuardarServico($item) {
    CarregarServicos
    foreach ($s in $item.Servicos) {
        $nome = [string]$s.Nome
        if (-not (ServicoExiste $nome)) { continue }
        $info = LerSeguranca $nome
        if ($null -ne $info) { RegistrarOriginal $estadoServicos.Dados $nome $info }
    }
}
function SalvarServicos {
    if ($null -ne $estadoServicos.Dados) { [void](SalvarEstado $estadoServicos.Dados $arquivoServicos 'Serviços') }
}
function DesligarServico($item) {
    CarregarServicos
    $codigos = New-Object System.Collections.ArrayList
    foreach ($s in $item.Servicos) {
        $rotulo = $item.Nome + ' [' + $s.Nome + ']'
        $codigo = BloquearServico 'Serviços' $estadoServicos.Dados ([string]$s.Nome) $rotulo
        [void]$codigos.Add([string]$codigo)
    }
    SalvarServicos
    return (ResumirCodigos $codigos)
}
function ReligarServico($item) {
    CarregarServicos
    $codigos = New-Object System.Collections.ArrayList
    foreach ($s in $item.Servicos) {
        $alvo = [string]$s.P10
        if ($ehWin11) { $alvo = [string]$s.P11 }
        $rotulo = $item.Nome + ' [' + $s.Nome + ']'
        $codigo = LiberarServico 'Serviços' $estadoServicos.Dados ([string]$s.Nome) $alvo $rotulo
        [void]$codigos.Add([string]$codigo)
    }
    SalvarServicos
    return (ResumirCodigos $codigos)
}
function PlanoAtivo {
    $m = [regex]::Match((& powercfg.exe /getactivescheme 2>&1 | Out-String), '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}')
    if ($m.Success) { return $m.Value.ToLowerInvariant() }
    return ''
}
function ListaPlanos {
    return (& powercfg.exe /list 2>&1 | Out-String)
}
function OverlayAtivo {
    return [string](LerValorReg $chaveOverlay 'ActiveOverlayAcPowerScheme').Valor
}
function JogosSalvar {
    try {
        New-Item -ItemType Directory -Path $pastaJogos -Force -ErrorAction Stop | Out-Null
        $jogos.Backup | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $arquivoJogos -Encoding UTF8 -ErrorAction Stop
    } catch {
        Linha 'ERRO' ('Backup da parte de jogos não salvo: ' + $_.Exception.Message)
        [void]$problemas.Add('Jogos: backup não salvo')
    }
}
function JogosCampo([string]$nome, $valor) {
    if (-not $jogos.Backup.PSObject.Properties[$nome]) { $jogos.Backup | Add-Member -NotePropertyName $nome -NotePropertyValue $valor }
}
function JogosMarcar([string]$nome, $valor) {
    if ($jogos.Backup.PSObject.Properties[$nome]) { $jogos.Backup.$nome = $valor } else { $jogos.Backup | Add-Member -NotePropertyName $nome -NotePropertyValue $valor }
    JogosSalvar
}
function JogosEntrada([string]$caminho, [string]$nome) {
    $id = $caminho + '|' + $nome
    foreach ($e in @($jogos.Backup.Registry)) { if ($null -ne $e -and ([string]$e.Path + '|' + [string]$e.Name) -eq $id) { return $e } }
    return $null
}
function JogosGuardarReg([string]$caminho, [string]$nome) {
    if ($null -ne (JogosEntrada $caminho $nome)) { return }
    $v = LerValorReg $caminho $nome
    $entrada = [pscustomobject]@{ Path = $caminho; Name = $nome; Exists = $v.Existia; Value = $v.Valor; Kind = $v.Tipo }
    $jogos.Backup.Registry = @(@($jogos.Backup.Registry) + @($entrada))
    JogosSalvar
}
function JogosDefinirReg([string]$caminho, [string]$nome, $valor, [string]$tipo) {
    if (MesmoValor (LerValorReg $caminho $nome) $valor) { return $false }
    JogosGuardarReg $caminho $nome
    $erro = GravarRegistro $caminho $nome $tipo $valor
    if ($erro) { throw ($nome + ': ' + $erro) }
    return $true
}
function PassoJogo([string]$rotulo, [scriptblock]$acao, [string]$tagOk, [string]$tagJa) {
    $ErrorActionPreference = 'Stop'
    if (-not $tagOk) { $tagOk = 'OK' }
    if (-not $tagJa) { $tagJa = 'JÁ ESTAVA' }
    try {
        $saida = @(& $acao)
        $texto = ''
        if ($saida.Count -gt 0) { $texto = [string]$saida[-1] }
        if ($texto.StartsWith('PULOU:')) { Contar 'Jogos' 'pulou' $rotulo; Linha 'PULOU' ($rotulo + ' - ' + $texto.Substring(6).Trim()); return 'pulou' }
        if ($texto.StartsWith('NAOEXISTE:')) { Contar 'Jogos' 'naoexiste' $rotulo; Linha 'NÃO EXISTE' ($rotulo + ' - ' + $texto.Substring(10).Trim()); return 'naoexiste' }
        if ($texto.StartsWith('JA:')) { Contar 'Jogos' 'ja' $rotulo; Linha $tagJa ($rotulo + ' - ' + $texto.Substring(3).Trim()); return 'ja' }
        $complemento = ''
        if ($texto) { $complemento = ' - ' + $texto }
        Contar 'Jogos' 'ok' $rotulo
        Linha $tagOk ($rotulo + $complemento)
        return 'ok'
    } catch {
        Contar 'Jogos' 'falha' ($rotulo + ': ' + $_.Exception.Message)
        Linha 'ERRO' ($rotulo + ': ' + $_.Exception.Message)
        return 'falha'
    }
}
function JogosPreparar {
    if ($null -ne $jogos.Backup) { return }
    if (Test-Path -LiteralPath $arquivoJogos) {
        try {
            $jogos.Backup = Get-Content -LiteralPath $arquivoJogos -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json
        } catch {
            $ruim = 'backup-ilegivel-' + $carimbo + '.json'
            try { Rename-Item -LiteralPath $arquivoJogos -NewName $ruim -ErrorAction Stop } catch { }
            Linha 'ERRO' ('O backup anterior de jogos estava ilegível e foi guardado como ' + $ruim + '. Um novo será criado.')
            [void]$problemas.Add('Jogos: backup anterior ilegível (guardado como ' + $ruim + ')')
            $jogos.Backup = $null
        }
    }
    if ($null -eq $jogos.Backup) { $jogos.Backup = [pscustomobject]@{ Created = (Get-Date).ToString('s'); Build = $build; Registry = @() } }
    if (-not $jogos.Backup.PSObject.Properties['Registry']) { $jogos.Backup | Add-Member -NotePropertyName Registry -NotePropertyValue @() }
    $jogos.Backup.Registry = @(@($jogos.Backup.Registry) | Where-Object { $_ })
    try {
        $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction Stop
        $arquivos = @(Get-CimInstance Win32_PageFileSetting -ErrorAction Stop | ForEach-Object { [pscustomobject]@{ Name = $_.Name; Initial = $_.InitialSize; Maximum = $_.MaximumSize } })
        JogosCampo 'Pagefile' ([pscustomobject]@{ Automatic = [bool]$cs.AutomaticManagedPagefile; Files = $arquivos })
    } catch { }
    $ativo = PlanoAtivo
    if ($ativo) { JogosCampo 'PowerScheme' $ativo }
    JogosCampo 'PowerOverlay' ((LerValorReg $chaveOverlay 'ActiveOverlayAcPowerScheme').Valor)
    try {
        $tarefaDefrag = Get-ScheduledTask -TaskPath '\Microsoft\Windows\Defrag\' -TaskName 'ScheduledDefrag' -ErrorAction Stop
        JogosCampo 'DefragEnabled' ([string]$tarefaDefrag.State -ne 'Disabled')
    } catch { }
    JogosSalvar
}
$tarefaTrim = [pscustomobject]@{ Pasta = '\Microsoft\Windows\Defrag\'; Tarefa = 'ScheduledDefrag' }
$chaveJanela = 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences'
$valorJanela = 'DirectXUserGlobalSettings'
$valoresJogos = @{
    'visual' = @(
        [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects'; Nome = 'VisualFXSetting'; Tipo = 'DWord'; Valor = 3; Padrao = $null },
        [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\DWM'; Nome = 'EnableAeroPeek'; Tipo = 'DWord'; Valor = 0; Padrao = 1 },
        [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Nome = 'ListviewAlphaSelect'; Tipo = 'DWord'; Valor = 0; Padrao = 1 }
    )
    'modojogo' = @(
        [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\GameBar'; Nome = 'AutoGameModeEnabled'; Tipo = 'DWord'; Valor = 1; Padrao = $null },
        [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\GameBar'; Nome = 'AllowAutoGameMode'; Tipo = 'DWord'; Valor = 1; Padrao = $null }
    )
    'hags' = @(
        [pscustomobject]@{ Caminho = 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; Nome = 'HwSchMode'; Tipo = 'DWord'; Valor = 2; Padrao = $null }
    )
    'gravacao' = @(
        [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR'; Nome = 'HistoricalCaptureEnabled'; Tipo = 'DWord'; Valor = 0; Padrao = $null }
    )
    'remoto' = @(
        [pscustomobject]@{ Caminho = 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server'; Nome = 'fDenyTSConnections'; Tipo = 'DWord'; Valor = 1; Padrao = 1 },
        [pscustomobject]@{ Caminho = 'HKLM:\SYSTEM\CurrentControlSet\Control\Remote Assistance'; Nome = 'fAllowToGetHelp'; Tipo = 'DWord'; Valor = 0; Padrao = 1 }
    )
    'mouse' = @(
        [pscustomobject]@{ Caminho = 'HKCU:\Control Panel\Mouse'; Nome = 'MouseSpeed'; Tipo = 'String'; Valor = '0'; Padrao = '1' },
        [pscustomobject]@{ Caminho = 'HKCU:\Control Panel\Mouse'; Nome = 'MouseThreshold1'; Tipo = 'String'; Valor = '0'; Padrao = '6' },
        [pscustomobject]@{ Caminho = 'HKCU:\Control Panel\Mouse'; Nome = 'MouseThreshold2'; Tipo = 'String'; Valor = '0'; Padrao = '10' }
    )
}
function JogosAplicarValores([string]$id) {
    $mudancas = 0
    foreach ($v in $valoresJogos[$id]) { if (JogosDefinirReg $v.Caminho $v.Nome $v.Valor $v.Tipo) { $mudancas++ } }
    return $mudancas
}
function JogosVoltarValores([string]$id) {
    $mudancas = 0
    foreach ($v in $valoresJogos[$id]) {
        if (-not (MesmoValor (LerValorReg $v.Caminho $v.Nome) $v.Valor)) { continue }
        JogosGuardarReg $v.Caminho $v.Nome
        $e = JogosEntrada $v.Caminho $v.Nome
        $erro = ''
        if ($null -ne $e -and $e.Exists -and ([string]$e.Value -ne [string]$v.Valor)) { [void](RestaurarEntradaJogos $e) }
        elseif ($null -ne $e -and -not $e.Exists) { $erro = RemoverRegistro $v.Caminho $v.Nome }
        elseif ($null -eq $v.Padrao) { $erro = RemoverRegistro $v.Caminho $v.Nome }
        elseif ([string]$v.Padrao -eq [string]$v.Valor) { continue }
        else { $erro = GravarRegistro $v.Caminho $v.Nome $v.Tipo $v.Padrao }
        if ($erro) { throw ($v.Nome + ': ' + $erro) }
        $mudancas++
    }
    return $mudancas
}
function JogosEstadoValores([string]$id) {
    $aplicados = 0
    $total = @($valoresJogos[$id]).Count
    foreach ($v in $valoresJogos[$id]) { if (MesmoValor (LerValorReg $v.Caminho $v.Nome) $v.Valor) { $aplicados++ } }
    if ($aplicados -eq $total) { return 'desligado' }
    if ($aplicados -eq 0) { return 'ligado' }
    return 'parcial'
}
function AplicarMouseAgora {
    try {
        if ($null -eq ('OtimGonello.Native' -as [type])) { Add-Type -Namespace OtimGonello -Name Native -MemberDefinition '[DllImport("user32.dll")] public static extern bool SystemParametersInfo(int a, int b, int[] c, int d);' -ErrorAction Stop }
        $mouse = Get-ItemProperty -LiteralPath 'HKCU:\Control Panel\Mouse' -ErrorAction Stop
        [void][OtimGonello.Native]::SystemParametersInfo(4, 0, [int[]]([int]$mouse.MouseThreshold1, [int]$mouse.MouseThreshold2, [int]$mouse.MouseSpeed), 3)
    } catch { }
}
$passosJogos = @{
    'memoria' = @{
        Estado = {
            $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction Stop
            if ($cs.AutomaticManagedPagefile) { return 'ligado' }
            $pf = Get-CimInstance Win32_PageFileSetting -ErrorAction Stop | Where-Object { $_.Name -like 'C:*' } | Select-Object -First 1
            if ($pf -and $pf.InitialSize -eq 16384 -and $pf.MaximumSize -eq 32768) { return 'desligado' }
            return 'ligado'
        }
        Aplicar = {
            if (-not $jogos.Backup.Pagefile) { return 'PULOU: não consegui guardar a configuração atual, então não mexi' }
            $cs = Get-CimInstance Win32_ComputerSystem
            $pf = Get-CimInstance Win32_PageFileSetting | Where-Object { $_.Name -like 'C:*' } | Select-Object -First 1
            if (-not $cs.AutomaticManagedPagefile -and $pf -and $pf.InitialSize -eq 16384 -and $pf.MaximumSize -eq 32768) { return 'JA: já estava assim' }
            $minimoLivre = 34GB
            $livre = 0
            try { $livre = [long](New-Object System.IO.DriveInfo('C')).AvailableFreeSpace } catch { $livre = [long](Get-PSDrive -Name C).Free }
            if ($livre -lt $minimoLivre) { return 'PULOU: menos de 34 GB livres no C:' }
            if ($cs.AutomaticManagedPagefile) { Set-CimInstance -InputObject $cs -Property @{ AutomaticManagedPagefile = $false } }
            if (-not $pf) { $pf = New-CimInstance -ClassName Win32_PageFileSetting -Property @{ Name = 'C:\pagefile.sys' } }
            Set-CimInstance -InputObject $pf -Property @{ InitialSize = [uint32]16384; MaximumSize = [uint32]32768 }
            $novo = Get-CimInstance Win32_PageFileSetting | Where-Object { $_.Name -like 'C:*' } | Select-Object -First 1
            if (-not $novo -or $novo.InitialSize -ne 16384 -or $novo.MaximumSize -ne 32768) { throw 'o Windows não guardou o tamanho novo' }
            $estadoRun.Reiniciar = $true
            'vale depois de reiniciar'
        }
        Voltar = {
            $cs = Get-CimInstance Win32_ComputerSystem
            $antes = $jogos.Backup.Pagefile
            $arquivosAntes = @()
            if ($antes) { $arquivosAntes = @(@($antes.Files) | Where-Object { $_ }) }
            $fixoAntes = @($arquivosAntes | Where-Object { -not ($_.Initial -eq 16384 -and $_.Maximum -eq 32768) })
            if ($antes -and -not $antes.Automatic -and $fixoAntes.Count -gt 0) {
                foreach ($f in $fixoAntes) {
                    $pf = Get-CimInstance Win32_PageFileSetting | Where-Object { $_.Name -eq $f.Name } | Select-Object -First 1
                    if (-not $pf) { $pf = New-CimInstance -ClassName Win32_PageFileSetting -Property @{ Name = $f.Name } }
                    Set-CimInstance -InputObject $pf -Property @{ InitialSize = [uint32]$f.Initial; MaximumSize = [uint32]$f.Maximum }
                }
                $estadoRun.Reiniciar = $true
                return 'tamanhos anteriores de volta; vale depois de reiniciar'
            }
            if ($cs.AutomaticManagedPagefile) { return 'JA: já era gerenciada pelo Windows' }
            Set-CimInstance -InputObject $cs -Property @{ AutomaticManagedPagefile = $true }
            $estadoRun.Reiniciar = $true
            'gerenciada pelo Windows; vale depois de reiniciar'
        }
    }
    'trim' = @{
        Estado = {
            $s = EstadoTarefa $tarefaTrim
            if ($s -eq 'naoexiste') { return 'naoexiste' }
            if ($s -eq 'ligado') { return 'desligado' }
            return 'ligado'
        }
        Aplicar = {
            $s = SituacaoTarefa $tarefaTrim.Pasta $tarefaTrim.Tarefa
            if ($s -eq '') { return 'NAOEXISTE: tarefa não encontrada' }
            if ($s -ne 'Disabled') { return 'JA: já estava assim' }
            $erro = MudarTarefa $tarefaTrim $true
            if ($erro) { throw $erro }
            'estava desligada, liguei de novo'
        }
        Voltar = { 'JA: o padrão do Windows já é deixar ligada' }
    }
    'prioridade' = @{
        Estado = {
            $v = LerValorReg 'HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl' 'Win32PrioritySeparation'
            if ($v.Existia -and [int]$v.Valor -eq 24) { return 'ligado' }
            return 'desligado'
        }
        Aplicar = {
            $p = 'HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl'
            $v = LerValorReg $p 'Win32PrioritySeparation'
            if (-not $v.Existia -or [int]$v.Valor -ne 24) { return 'JA: já estava assim' }
            [void](JogosDefinirReg $p 'Win32PrioritySeparation' 38 'DWord')
            'estava em Serviços, mudei para Programas'
        }
        Voltar = {
            $p = 'HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl'
            $e = JogosEntrada $p 'Win32PrioritySeparation'
            if ($null -eq $e) { return 'JA: o padrão do Windows já é este' }
            $agora = LerValorReg $p 'Win32PrioritySeparation'
            if (-not $e.Exists) { $erro = RemoverRegistro $p 'Win32PrioritySeparation'; if ($erro) { throw $erro }; return 'voltou ao padrão' }
            if ([string]$agora.Valor -eq [string]$e.Value) { return 'JA: já estava como antes' }
            [void](RestaurarEntradaJogos $e)
            'voltou ao valor de antes'
        }
    }
    'visual' = @{
        Estado = { JogosEstadoValores 'visual' }
        Aplicar = {
            if ((JogosAplicarValores 'visual') -eq 0) { return 'JA: já estava assim' }
            'o resto do visual não mudou'
        }
        Voltar = {
            if ((JogosVoltarValores 'visual') -eq 0) { return 'JA: já estava no padrão' }
            'voltou; saia da conta e entre de novo para ver'
        }
    }
    'modojogo' = @{
        Estado = { if ($build -lt 15063) { return 'naoexiste' }; JogosEstadoValores 'modojogo' }
        Aplicar = {
            if ($build -lt 15063) { return 'NAOEXISTE: Windows antigo demais' }
            if ((JogosAplicarValores 'modojogo') -eq 0) { return 'JA: já estava assim' }
            ''
        }
        Voltar = {
            if ((JogosVoltarValores 'modojogo') -eq 0) { return 'JA: já estava no padrão' }
            'voltou ao padrão do Windows'
        }
    }
    'hags' = @{
        Estado = { if ($build -lt 19041) { return 'naoexiste' }; JogosEstadoValores 'hags' }
        Aplicar = {
            if ($build -lt 19041) { return 'NAOEXISTE: precisa do Windows 10 versão 2004 ou mais novo' }
            $gpu = Get-CimInstance Win32_VideoController | Where-Object { $_.Name -match 'NVIDIA|Radeon|Arc' }
            if (-not $gpu) { return 'PULOU: placa de vídeo dedicada não encontrada' }
            if ((JogosAplicarValores 'hags') -eq 0) { return 'JA: já estava assim' }
            $estadoRun.Reiniciar = $true
            'vale depois de reiniciar'
        }
        Voltar = {
            if ((JogosVoltarValores 'hags') -eq 0) { return 'JA: já estava no padrão' }
            $estadoRun.Reiniciar = $true
            'voltou ao padrão; vale depois de reiniciar'
        }
    }
    'gravacao' = @{
        Estado = { JogosEstadoValores 'gravacao' }
        Aplicar = {
            if ((JogosAplicarValores 'gravacao') -eq 0) { return 'JA: já estava assim' }
            ''
        }
        Voltar = {
            if ((JogosVoltarValores 'gravacao') -eq 0) { return 'JA: já estava no padrão' }
            'voltou ao padrão do Windows'
        }
    }
    'plano' = @{
        Estado = {
            $ativo = PlanoAtivo
            if ($ativo -eq '') { return 'naoexiste' }
            if (@($planoDesempenhoMaximo, $modeloDesempenhoMaximo, $planoAltoDesempenho) -contains $ativo) { return 'desligado' }
            if ((OverlayAtivo) -eq $overlayMelhorDesempenho) { return 'desligado' }
            return 'ligado'
        }
        Aplicar = {
            $ErrorActionPreference = 'Continue'
            $ativo = PlanoAtivo
            if ($ativo -eq $planoDesempenhoMaximo -or $ativo -eq $modeloDesempenhoMaximo) { return 'JA: já estava assim' }
            $lista = ListaPlanos
            $criado = $false
            if ($lista -notmatch $planoDesempenhoMaximo) {
                & powercfg.exe /duplicatescheme $modeloDesempenhoMaximo $planoDesempenhoMaximo 2>&1 | Out-Null
                $lista = ListaPlanos
                if ($lista -match $planoDesempenhoMaximo) { $criado = $true }
            }
            if ($lista -match $planoDesempenhoMaximo) {
                & powercfg.exe /setactive $planoDesempenhoMaximo 2>&1 | Out-Null
                if ((PlanoAtivo) -eq $planoDesempenhoMaximo) {
                    if ($criado) { JogosMarcar 'DesempenhoMaximoCriado' $true }
                    return ''
                }
                if ($criado) { & powercfg.exe /delete $planoDesempenhoMaximo 2>&1 | Out-Null }
            }
            if ($ativo -eq $planoAltoDesempenho) { return 'JA: o notebook não aceita o Desempenho máximo; o Alto desempenho já estava ativo' }
            if ((OverlayAtivo) -eq $overlayMelhorDesempenho) { return 'JA: o notebook bloqueia a troca de plano; o modo Melhor desempenho já estava ativo' }
            if ((ListaPlanos) -notmatch $planoAltoDesempenho) { & powercfg.exe /duplicatescheme $planoAltoDesempenho $planoAltoDesempenho 2>&1 | Out-Null }
            & powercfg.exe /setactive $planoAltoDesempenho 2>&1 | Out-Null
            if ((PlanoAtivo) -eq $planoAltoDesempenho) { return 'o notebook não aceitou o Desempenho máximo; Alto desempenho ativado' }
            & powercfg.exe /overlaysetactive $overlayMelhorDesempenho 2>&1 | Out-Null
            if ((OverlayAtivo) -eq $overlayMelhorDesempenho) { return 'o notebook bloqueia a troca de plano; modo de energia Melhor desempenho ativado' }
            'PULOU: o notebook não deixa trocar o plano; escolha Melhor desempenho em Configurações > Sistema > Energia, ou use o modo Desempenho da Lenovo (Fn+Q)'
        }
        Voltar = {
            $ErrorActionPreference = 'Continue'
            $antes = [string]$jogos.Backup.PowerScheme
            if ($antes -eq '' -or @($planoDesempenhoMaximo, $modeloDesempenhoMaximo) -contains $antes) { $antes = $planoEquilibrado }
            $mensagem = VoltarPlano $antes ([string]$jogos.Backup.PowerOverlay)
            $mensagem
        }
    }
    'remoto' = @{
        Estado = { JogosEstadoValores 'remoto' }
        Aplicar = {
            if ((JogosAplicarValores 'remoto') -eq 0) { return 'JA: já estava assim' }
            ''
        }
        Voltar = {
            if ((JogosVoltarValores 'remoto') -eq 0) { return 'JA: já estava no padrão' }
            if (MesmoValor (LerValorReg 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server' 'fDenyTSConnections') 1) { return 'voltou ao padrão do Windows (a Área de Trabalho Remota continua desligada, que é o padrão)' }
            'voltou ao que era antes (a Área de Trabalho Remota ficou ligada)'
        }
    }
    'janela' = @{
        Estado = {
            if (-not $ehWin11) { return 'naoexiste' }
            if ([string](LerValorReg $chaveJanela $valorJanela).Valor -match 'SwapEffectUpgradeEnable=1;') { return 'desligado' }
            return 'ligado'
        }
        Aplicar = {
            if (-not $ehWin11) { return 'NAOEXISTE: só existe no Windows 11' }
            $cur = [string](LerValorReg $chaveJanela $valorJanela).Valor
            if ($cur -match 'SwapEffectUpgradeEnable=1;') { return 'JA: já estava assim' }
            if ($cur -match 'SwapEffectUpgradeEnable=\d;') {
                $novo = $cur -replace 'SwapEffectUpgradeEnable=\d;', 'SwapEffectUpgradeEnable=1;'
            } else {
                if ($cur -and -not $cur.EndsWith(';')) { $cur = $cur + ';' }
                $novo = $cur + 'SwapEffectUpgradeEnable=1;'
            }
            [void](JogosDefinirReg $chaveJanela $valorJanela $novo 'String')
            ''
        }
        Voltar = {
            if (-not $ehWin11) { return 'NAOEXISTE: só existe no Windows 11' }
            VoltarJanela
        }
    }
    'mouse' = @{
        Estado = { JogosEstadoValores 'mouse' }
        Aplicar = {
            if ((JogosAplicarValores 'mouse') -eq 0) { return 'JA: já estava assim' }
            AplicarMouseAgora
            ''
        }
        Voltar = {
            if ((JogosVoltarValores 'mouse') -eq 0) { return 'JA: já estava no padrão' }
            AplicarMouseAgora
            'voltou ao padrão do Windows'
        }
    }
}
function VoltarPlano([string]$antes, [string]$overlayAntes) {
    & powercfg.exe /setactive $antes 2>&1 | Out-Null
    $mensagem = 'plano anterior restaurado'
    if ($antes -eq $planoEquilibrado) { $mensagem = 'Equilibrado' }
    if ((PlanoAtivo) -ne $antes) {
        & powercfg.exe /setactive SCHEME_BALANCED 2>&1 | Out-Null
        $mensagem = 'Equilibrado (o plano anterior não existe mais)'
    }
    $alvo = '00000000-0000-0000-0000-000000000000'
    if ($overlayAntes -and $overlayAntes -ne $overlayMelhorDesempenho) { $alvo = $overlayAntes }
    $atual = OverlayAtivo
    if ($atual -and $atual -ne $alvo) {
        & powercfg.exe /overlaysetactive $alvo 2>&1 | Out-Null
        if ((OverlayAtivo) -ne $alvo) { $mensagem = $mensagem + '; confira o Modo de energia em Configurações > Sistema > Energia' }
    }
    if ($jogos.Backup.PSObject.Properties['DesempenhoMaximoCriado'] -and $jogos.Backup.DesempenhoMaximoCriado -and ((PlanoAtivo) -ne $planoDesempenhoMaximo) -and ((ListaPlanos) -match $planoDesempenhoMaximo)) {
        & powercfg.exe /delete $planoDesempenhoMaximo 2>&1 | Out-Null
        $mensagem = $mensagem + '; plano Desempenho máximo removido'
    }
    return $mensagem
}
function VoltarJanela {
    $entrada = JogosEntrada $chaveJanela $valorJanela
    $antes = ''
    if ($null -ne $entrada -and $entrada.Exists) {
        $achado = [regex]::Match([string]$entrada.Value, 'SwapEffectUpgradeEnable=\d;')
        if ($achado.Success -and $achado.Value -ne 'SwapEffectUpgradeEnable=1;') { $antes = $achado.Value }
    }
    $atual = LerValorReg $chaveJanela $valorJanela
    if (-not $atual.Existia -or [string]$atual.Valor -notmatch 'SwapEffectUpgradeEnable=1;') { return 'JA: já estava no padrão' }
    JogosGuardarReg $chaveJanela $valorJanela
    $novo = ([string]$atual.Valor) -replace 'SwapEffectUpgradeEnable=\d;', ''
    if ($antes) {
        if ($novo -and -not $novo.EndsWith(';')) { $novo = $novo + ';' }
        $novo = $novo + $antes
    }
    $erro = ''
    if ($novo) { $erro = GravarRegistro $chaveJanela $valorJanela 'String' $novo } else { $erro = RemoverRegistro $chaveJanela $valorJanela }
    if ($erro) { throw $erro }
    return 'voltou ao padrão'
}
function EstadoJogo($item) {
    $ErrorActionPreference = 'Stop'
    try { return [string](& $passosJogos[$item.Id].Estado) } catch { return 'erro' }
}
function DesligarJogo($item) {
    JogosPreparar
    $codigo = PassoJogo $item.Nome $passosJogos[$item.Id].Aplicar 'OK' 'JÁ ESTAVA'
    JogosSalvar
    return $codigo
}
function ReligarJogo($item) {
    JogosPreparar
    $codigo = PassoJogo $item.Nome $passosJogos[$item.Id].Voltar 'REATIVADO' 'JÁ ESTAVA'
    JogosSalvar
    return $codigo
}
function RestaurarEntradaJogos($e) {
    if ($e.Exists) {
        $val = $e.Value
        switch ([string]$e.Kind) {
            'DWord' { if ([long]$val -gt [int]::MaxValue) { $val = [int]([long]$val - 4294967296) } else { $val = [int]$val } }
            'QWord' { $val = [long]$val }
            'Binary' { $val = [byte[]]$val }
            'MultiString' { $val = [string[]]$val }
            default { $val = [string]$val }
        }
        $erro = GravarRegistro ([string]$e.Path) ([string]$e.Name) ([string]$e.Kind) $val
        if ($erro) { throw $erro }
        return 'restaurado'
    }
    $agora = LerValorReg ([string]$e.Path) ([string]$e.Name)
    if (-not $agora.Existia) { return 'JA: já estava no padrão' }
    $erro = RemoverRegistro ([string]$e.Path) ([string]$e.Name)
    if ($erro) { throw $erro }
    'voltou ao padrão'
}
function DesfazerJogos {
    NovaSecao 'Jogos'
    $b = $null
    $ilegivel = $false
    if (Test-Path -LiteralPath $arquivoJogos) {
        try { $b = Get-Content -LiteralPath $arquivoJogos -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json } catch { $b = $null; $ilegivel = $true }
    }
    if ($null -eq $b) {
        if ($ilegivel) {
            Contar 'Jogos' 'falha' 'backup ilegível'
            Linha 'ERRO' ('O backup da parte de jogos está ilegível (' + $arquivoJogos + '). Use o ponto de restauração para esta parte.')
            return
        }
        $usado = Get-ChildItem -LiteralPath $pastaJogos -Filter 'backup-restaurado-*.json' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 1
        if ($usado) { Linha 'NÃO EXISTE' ('A parte de jogos já foi revertida em ' + $usado.LastWriteTime.ToString('dd/MM/yyyy HH:mm') + '; nada para desfazer') }
        else { Linha 'NÃO EXISTE' 'Sem backup da parte de jogos: ela não foi aplicada nesta conta' }
        return
    }
    $quando = [string]$b.Created
    try { $quando = ([datetime]$b.Created).ToString('dd/MM/yyyy HH:mm') } catch { }
    Linha 'INFO' ('Backup encontrado (criado em ' + $quando + ').')
    $jogos.Backup = $b
    [void](PassoJogo 'Memória virtual' {
        if (-not $b.Pagefile) { return 'PULOU: o backup não tem a configuração anterior; nada foi mudado' }
        $cs = Get-CimInstance Win32_ComputerSystem
        if ($b.Pagefile.Automatic) {
            if ($cs.AutomaticManagedPagefile) { return 'JA: já estava gerenciada pelo Windows' }
            Set-CimInstance -InputObject $cs -Property @{ AutomaticManagedPagefile = $true }
            return 'gerenciada pelo Windows; vale depois de reiniciar'
        }
        if ($cs.AutomaticManagedPagefile) { Set-CimInstance -InputObject $cs -Property @{ AutomaticManagedPagefile = $false } }
        $mudou = $false
        foreach ($f in @(@($b.Pagefile.Files) | Where-Object { $_ })) {
            $pf = Get-CimInstance Win32_PageFileSetting | Where-Object { $_.Name -eq $f.Name } | Select-Object -First 1
            if ($pf -and $pf.InitialSize -eq $f.Initial -and $pf.MaximumSize -eq $f.Maximum) { continue }
            if (-not $pf) { $pf = New-CimInstance -ClassName Win32_PageFileSetting -Property @{ Name = $f.Name } }
            Set-CimInstance -InputObject $pf -Property @{ InitialSize = [uint32]$f.Initial; MaximumSize = [uint32]$f.Maximum }
            $mudou = $true
        }
        if (-not $mudou) { return 'JA: já estava como antes' }
        'tamanhos anteriores restaurados; vale depois de reiniciar'
    } 'RESTAURADO' 'MANTIDA')
    [void](PassoJogo 'Otimização semanal das unidades (TRIM)' {
        $s = SituacaoTarefa $tarefaTrim.Pasta $tarefaTrim.Tarefa
        if ($s -eq '') { return 'NAOEXISTE: tarefa não encontrada' }
        if ($b.PSObject.Properties['DefragEnabled'] -and $b.DefragEnabled -eq $false) {
            if ($s -eq 'Disabled') { return 'JA: já estava desativada, como antes' }
            $erro = MudarTarefa $tarefaTrim $false
            if ($erro) { throw $erro }
            return 'desativada, como estava antes'
        }
        if ($s -ne 'Disabled') { return 'JA: já estava ativada, como antes' }
        $erro = MudarTarefa $tarefaTrim $true
        if ($erro) { throw $erro }
        'ativada, como estava antes'
    } 'RESTAURADO' 'MANTIDA')
    [void](PassoJogo 'Plano de energia' {
        $ErrorActionPreference = 'Continue'
        $antes = [string]$b.PowerScheme
        if ($antes -eq '') { $antes = $planoEquilibrado }
        VoltarPlano $antes ([string]$b.PowerOverlay)
    } 'RESTAURADO' 'MANTIDA')
    [void](PassoJogo 'Otimizações para jogos em janela' {
        if (-not $ehWin11) { return 'NAOEXISTE: só existe no Windows 11' }
        $p = 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences'
        $n = 'DirectXUserGlobalSettings'
        $reg = @(@($b.Registry) | Where-Object { $_ -and $_.Name -eq $n }) | Select-Object -First 1
        if (-not $reg) { return 'JA: o script não mexeu nisso' }
        $antes = $null
        if ($reg.Exists) {
            $mt = [regex]::Match([string]$reg.Value, 'SwapEffectUpgradeEnable=\d;')
            if ($mt.Success) { $antes = $mt.Value }
        }
        $atual = LerValorReg $p $n
        if (-not $atual.Existia) { return 'JA: já estava no padrão' }
        $novo = ([string]$atual.Valor) -replace 'SwapEffectUpgradeEnable=\d;', ''
        if ($antes) {
            if ($novo -and -not $novo.EndsWith(';')) { $novo = $novo + ';' }
            $novo = $novo + $antes
        }
        if ($novo) { New-ItemProperty -LiteralPath $p -Name $n -Value $novo -PropertyType String -Force | Out-Null } else { Remove-ItemProperty -LiteralPath $p -Name $n }
        if ($antes) { return 'restaurado' }
        'voltou ao padrão'
    } 'RESTAURADO' 'MANTIDA')
    foreach ($entrada in @(@($b.Registry) | Where-Object { $_ })) {
        if ([string]$entrada.Name -eq 'DirectXUserGlobalSettings') { continue }
        $idEntrada = ([string]$entrada.Path + '|' + [string]$entrada.Name).ToLowerInvariant()
        if ($sobreposicao -contains $idEntrada) { continue }
        $rotuloEntrada = $rotulosJogos[[string]$entrada.Name]
        if (-not $rotuloEntrada) { $rotuloEntrada = [string]$entrada.Name }
        [void](PassoJogo $rotuloEntrada { RestaurarEntradaJogos $entrada } 'RESTAURADO' 'MANTIDA')
    }
    AplicarMouseAgora
    if ($placar['Jogos'].falha -eq 0) {
        try { Rename-Item -LiteralPath $arquivoJogos -NewName ('backup-restaurado-' + $carimbo + '.json') -ErrorAction Stop } catch { }
        $jogos.Backup = $null
    } else {
        Aviso 'Houve itens com erro, então o backup da parte de jogos foi mantido para você tentar de novo.' 'Yellow'
    }
}
function ReconciliarOriginais {
    if (-not (Test-Path -LiteralPath $arquivoJogos)) { return }
    $b = $null
    try { $b = Get-Content -LiteralPath $arquivoJogos -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json } catch { return }
    if ($null -eq $b -or -not $b.PSObject.Properties['Registry']) { return }
    $arquivoPol = Join-Path $pasta 'politicas-estado-original.xml'
    $estado = @{}
    if (Test-Path -LiteralPath $arquivoPol) {
        try { $estado = Import-Clixml -LiteralPath $arquivoPol -ErrorAction Stop } catch { return }
        if ($estado -isnot [hashtable]) { return }
    }
    $mudou = $false
    foreach ($e in @(@($b.Registry) | Where-Object { $_ })) {
        $idJogos = ([string]$e.Path + '|' + [string]$e.Name).ToLowerInvariant()
        if ($sobreposicao -notcontains $idJogos) { continue }
        $alvo = $null
        foreach ($p in $politicas) { if (($p.Caminho + '|' + $p.Nome).ToLowerInvariant() -eq $idJogos) { $alvo = $p } }
        if ($null -eq $alvo) { continue }
        $idPol = $alvo.Caminho + '|' + $alvo.Nome
        $daJogos = [pscustomobject]@{ Caminho = $alvo.Caminho; Nome = $alvo.Nome; Existia = [bool]$e.Exists; Valor = $e.Value; Tipo = $e.Kind }
        if (-not $estado.ContainsKey($idPol)) { $estado[$idPol] = $daJogos; $mudou = $true; continue }
        $atual = $estado[$idPol]
        $polNoAlvo = [bool]$atual.Existia -and ([string]$atual.Valor -eq [string]$alvo.Valor)
        $jogosNoAlvo = $daJogos.Existia -and ([string]$daJogos.Valor -eq [string]$alvo.Valor)
        if ($polNoAlvo -and -not $jogosNoAlvo) { $estado[$idPol] = $daJogos; $mudou = $true }
    }
    if ($mudou) { try { $estado | Export-Clixml -LiteralPath $arquivoPol -ErrorAction Stop } catch { } }
}
function InformarCriptografia {
    $v = $null
    try { $v = Get-CimInstance -Namespace 'root\CIMV2\Security\MicrosoftVolumeEncryption' -ClassName 'Win32_EncryptableVolume' -Filter "DriveLetter='C:'" -ErrorAction Stop | Select-Object -First 1 } catch { $v = $null }
    if ($null -eq $v) { Linha 'INFO' 'Não consegui ler o estado da criptografia do C: (normal em algumas edições)'; return }
    $conversao = $null
    $porcentagem = $null
    try {
        $r = Invoke-CimMethod -InputObject $v -MethodName GetConversionStatus -ErrorAction Stop
        if ([int]$r.ReturnValue -eq 0) { $conversao = [int]$r.ConversionStatus; $porcentagem = $r.EncryptionPercentage }
    } catch { }
    if ($null -eq $conversao -and $null -ne $v.ConversionStatus) { $conversao = [int]$v.ConversionStatus }
    if ($null -eq $conversao) { Linha 'INFO' 'Não consegui ler o estado da criptografia do C:'; return }
    $textoPorcentagem = ''
    if ($null -ne $porcentagem) { $textoPorcentagem = ' (' + $porcentagem + '% ainda criptografado)' }
    if ($conversao -eq 0) { Linha 'INFO' 'O C: não está criptografado, como você deixou' }
    elseif ($conversao -eq 3 -or $conversao -eq 5) { Linha 'INFO' ('O C: está sendo descriptografado' + $textoPorcentagem + '; deixe o notebook ligado até acabar') }
    else {
        Linha 'INFO' ('O C: ainda está criptografado' + $textoPorcentagem + '. A trava só impede que a criptografia ligue sozinha de novo')
        Aviso 'Para desligar: Configurações > Privacidade e segurança > Criptografia do dispositivo (ou Gerenciar BitLocker).' 'Yellow'
    }
}
function HibernacaoLigada {
    $v = LerValorReg $chaveEnergia 'HibernateEnabled'
    if ($v.Existia) { return ([int]$v.Valor -ne 0) }
    return $true
}
function MudarHibernacao([bool]$ligar) {
    $opcao = 'off'
    if ($ligar) { $opcao = 'on' }
    $saida = ''
    try { $saida = (& powercfg.exe /hibernate $opcao 2>&1 | Out-String) } catch { $saida = $_.Exception.Message }
    if ((HibernacaoLigada) -eq $ligar) { return '' }
    $numero = 0
    if ($ligar) { $numero = 1 }
    $erro = GravarRegistro $chaveEnergia 'HibernateEnabled' 'DWord' $numero
    if ((HibernacaoLigada) -eq $ligar) { $estadoRun.Reiniciar = $true; return '' }
    return ((TextoSaida $saida) + ' | ' + $erro)
}
function EstadoHibernacao {
    if (HibernacaoLigada) { return 'ligado' }
    return 'desligado'
}
function DesligarHibernacao($item) {
    if (-not (HibernacaoLigada)) { Linha 'JÁ ESTAVA' $item.Nome; return 'ja' }
    $estado = EstadoDaFonte 'disco'
    if (-not $estado.ContainsKey('hibernacao')) { $estado['hibernacao'] = @{ Tipo = 'hiber'; EstavaLigada = $true }; $fontesMudadas['disco'] = $true; SalvarFontes }
    $erro = MudarHibernacao $false
    if ($erro) { $motivos[$item.Uid] = $erro; Linha 'FALHOU' ($item.Nome + ' - ' + $erro); return 'falha' }
    $nota = ' (o arquivo hiberfil.sys saiu do disco)'
    if ([System.IO.File]::Exists('C:\hiberfil.sys') -or $estadoRun.Reiniciar) { $nota = ' (o arquivo hiberfil.sys sai do disco ao reiniciar)' }
    Linha 'OK' ($item.Nome + $nota)
    return 'ok'
}
function ReligarHibernacao($item) {
    if (HibernacaoLigada) { Linha 'JÁ ESTAVA' ($item.Nome + ' (já estava ativa)'); return 'ja' }
    $erro = MudarHibernacao $true
    if ($erro) { $motivos[$item.Uid] = $erro; Linha 'FALHOU' ($item.Nome + ' - ' + $erro); return 'falha' }
    Linha 'REATIVADO' $item.Nome
    return 'ok'
}
function DesfazerDisco {
    $secao = 'Disco e login'
    NovaSecao $secao
    $arquivo = $arquivosFonte['disco']
    if (-not (Test-Path -LiteralPath $arquivo)) { Linha 'NÃO EXISTE' ($secao + ': nada guardado para desfazer'); return }
    $falhasAntes = $placar[$secao].falha
    foreach ($item in $itens) {
        if ($item.Tipo -ne 'reg') { continue }
        foreach ($v in $item.Valores) {
            if ($v.Fonte -ne 'disco') { continue }
            $original = OriginalDe $v
            if ($null -eq $original) { continue }
            $erro = ''
            if ($original.Existia) { $erro = GravarRegistro $v.Caminho $v.Nome ([string]$original.Tipo) $original.Valor }
            else { $erro = RemoverRegistro $v.Caminho $v.Nome }
            if ($erro) { Contar $secao 'falha' ($item.Nome + ': ' + $erro); Linha 'ERRO' ($item.Nome + ': ' + $erro) }
            else { Contar $secao 'ok' $item.Nome; Linha 'RESTAURADO' $item.Nome }
        }
    }
    $estado = EstadoDaFonte 'disco'
    if ($estado.ContainsKey('hibernacao') -and [bool]$estado['hibernacao'].EstavaLigada) {
        if (HibernacaoLigada) { Contar $secao 'ja' 'Hibernação'; Linha 'MANTIDA' 'Hibernação (já estava ligada)' }
        else {
            $erro = MudarHibernacao $true
            if ($erro) { Contar $secao 'falha' ('Hibernação: ' + $erro); Linha 'ERRO' ('Hibernação: ' + $erro) }
            else { Contar $secao 'ok' 'Hibernação'; Linha 'RESTAURADO' 'Hibernação' }
        }
    }
    if ($placar[$secao].falha -eq $falhasAntes) { MarcarUsado $arquivo; [void]$estadosReg.Remove('disco') }
}
$cacheApps = @{ Instalados = $null; Provisionados = $null }
$estadoApps = @{ Dados = $null }
$loja = @{ Aberta = $false; Situacao = '' }
function CarregarApps {
    if ($null -eq $estadoApps.Dados) { $estadoApps.Dados = CarregarEstado $arquivoApps }
}
function SalvarApps {
    if ($null -ne $estadoApps.Dados) { [void](SalvarEstado $estadoApps.Dados $arquivoApps 'Aplicativos') }
}
function AppProtegido([string]$nome) {
    foreach ($p in $appsProtegidos) { if ($nome -like $p) { return $true } }
    return $false
}
function InstaladoParaAlguem($pacote) {
    $usuarios = @($pacote.PackageUserInformation | Where-Object { $null -ne $_ })
    if ($usuarios.Count -eq 0) { return $true }
    foreach ($u in $usuarios) { if ([string]$u.InstallState -eq 'Installed') { return $true } }
    return $false
}
function LerApps {
    $cacheApps.Instalados = $null
    $cacheApps.Provisionados = $null
    try { $cacheApps.Instalados = @(Get-AppxPackage -AllUsers -ErrorAction Stop | Where-Object { InstaladoParaAlguem $_ }) } catch { }
    try { $cacheApps.Provisionados = @(Get-AppxProvisionedPackage -Online -ErrorAction Stop) } catch { }
}
function PacotesInstalados([string]$nome) {
    try { return @(Get-AppxPackage -AllUsers -Name $nome -ErrorAction Stop | Where-Object { InstaladoParaAlguem $_ }) } catch { return @() }
}
function PacotesProvisionados([string]$nome) {
    if ($null -eq $cacheApps.Provisionados) { LerApps }
    return @($cacheApps.Provisionados | Where-Object { [string]$_.DisplayName -eq $nome })
}
function FamiliaDoProvisionado($p) {
    $partes = ([string]$p.PackageName) -split '_'
    return ([string]$p.DisplayName + '_' + $partes[-1])
}
function ChaveDeprovision([string]$familia) {
    return ('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Appx\AppxAllUserStore\Deprovisioned\' + $familia)
}
function RegistrarRemovido([string]$id, [string]$familia) {
    if (-not $estadoApps.Dados.ContainsKey($id)) { $estadoApps.Dados[$id] = New-Object System.Collections.ArrayList }
    $lista = $estadoApps.Dados[$id]
    if ($familia -and @($lista) -notcontains $familia) {
        $nova = New-Object System.Collections.ArrayList
        foreach ($f in @($lista)) { [void]$nova.Add([string]$f) }
        [void]$nova.Add($familia)
        $estadoApps.Dados[$id] = $nova
    }
}
function EstadoApp($item) {
    if ($null -eq $cacheApps.Instalados) { LerApps }
    if ($null -eq $cacheApps.Instalados) { return 'erro' }
    CarregarApps
    $presentes = New-Object System.Collections.ArrayList
    foreach ($pac in $item.Pacotes) {
        $tem = @($cacheApps.Instalados | Where-Object { [string]$_.Name -eq $pac }).Count -gt 0
        if (-not $tem) { $tem = @($cacheApps.Provisionados | Where-Object { [string]$_.DisplayName -eq $pac }).Count -gt 0 }
        if ($tem) { [void]$presentes.Add($pac) }
    }
    if ($presentes.Count -eq 0) { return 'desligado' }
    if ($estadoApps.Dados.ContainsKey($item.Id)) {
        foreach ($familia in @($estadoApps.Dados[$item.Id])) {
            $nome = ([string]$familia -split '_')[0]
            if (@($item.Pacotes) -contains $nome -and @($presentes) -notcontains $nome) { return 'parcial' }
        }
    }
    return 'ligado'
}
function TirarPacote($p) {
    $completo = [string]$p.PackageFullName
    $ultimo = ''
    try { Remove-AppxPackage -Package $completo -AllUsers -ErrorAction Stop } catch { $ultimo = $_.Exception.Message }
    if (@(PacotesInstalados ([string]$p.Name)).Count -eq 0) { return '' }
    try { Remove-AppxPackage -Package $completo -ErrorAction Stop } catch { $ultimo = $_.Exception.Message }
    $restam = @(PacotesInstalados ([string]$p.Name))
    if ($restam.Count -eq 0) { return '' }
    foreach ($r in $restam) {
        foreach ($u in @($r.PackageUserInformation | Where-Object { $null -ne $_ -and [string]$_.InstallState -eq 'Installed' })) {
            $sid = [string]$u.UserSecurityId
            if ($sid -notmatch '^S-1-') { try { $sid = [string]$u.UserSecurityId.Sid } catch { $sid = '' } }
            if ($sid -match 'S-1-[0-9-]+') { $sid = $matches[0] } else { continue }
            try { Remove-AppxPackage -Package ([string]$r.PackageFullName) -User $sid -ErrorAction Stop } catch { $ultimo = $_.Exception.Message }
        }
    }
    if (@(PacotesInstalados ([string]$p.Name)).Count -eq 0) { return '' }
    if (-not $ultimo) { $ultimo = 'continua instalado' }
    return $ultimo
}
function TirarProvisionado($p) {
    $nome = [string]$p.PackageName
    try { Remove-AppxProvisionedPackage -Online -PackageName $nome -ErrorAction Stop | Out-Null; return '' } catch { $erro = $_.Exception.Message }
    $codigo = -1
    try { & dism.exe /Online /Remove-ProvisionedAppxPackage ('/PackageName:' + $nome) /NoRestart 2>&1 | Out-Null; $codigo = $LASTEXITCODE } catch { }
    if ($codigo -eq 0 -or $codigo -eq 3010) { return '' }
    return ($erro + ' | dism código ' + $codigo)
}
function ImpedirVolta([string]$familia) {
    $chave = ChaveDeprovision $familia
    if (Test-Path -LiteralPath $chave) { return }
    try { New-Item -Path $chave -Force -ErrorAction Stop | Out-Null } catch { }
}
function DesligarApp($item) {
    CarregarApps
    $existia = $false
    $presos = New-Object System.Collections.ArrayList
    $falhas = New-Object System.Collections.ArrayList
    foreach ($pac in $item.Pacotes) {
        if (AppProtegido $pac) { Linha 'PULOU' ($item.Nome + ' [' + $pac + '] - protegido, nunca removo'); continue }
        $instalados = @(PacotesInstalados $pac)
        $provisionados = @(PacotesProvisionados $pac)
        if ($instalados.Count -eq 0 -and $provisionados.Count -eq 0) { continue }
        $existia = $true
        $familias = New-Object System.Collections.ArrayList
        foreach ($p in $instalados) { if ($p.PackageFamilyName) { [void]$familias.Add([string]$p.PackageFamilyName) } }
        foreach ($p in $provisionados) { [void]$familias.Add((FamiliaDoProvisionado $p)) }
        foreach ($f in @($familias | Select-Object -Unique)) { RegistrarRemovido $item.Id $f }
        SalvarApps
        foreach ($p in $provisionados) {
            $erro = TirarProvisionado $p
            if ($erro) { [void]$falhas.Add($pac + ': ' + $erro) }
            else { $cacheApps.Provisionados = @($cacheApps.Provisionados | Where-Object { [string]$_.PackageName -ne [string]$p.PackageName }) }
        }
        foreach ($p in $instalados) {
            if (@(PacotesInstalados $pac).Count -eq 0) { break }
            if ($p.NonRemovable -eq $true) { [void]$presos.Add($pac); continue }
            $erro = TirarPacote $p
            if ($erro) { [void]$falhas.Add($pac + ': ' + $erro) }
        }
        if (@(PacotesInstalados $pac).Count -eq 0) { foreach ($f in @($familias | Select-Object -Unique)) { ImpedirVolta $f } }
    }
    if (-not $existia) { Linha 'JÁ ESTAVA' ($item.Nome + ' (não está instalado)'); return 'ja' }
    $restam = New-Object System.Collections.ArrayList
    foreach ($pac in $item.Pacotes) {
        if ((AppProtegido $pac) -or @($presos) -contains $pac) { continue }
        if (@(PacotesInstalados $pac).Count -gt 0) { [void]$restam.Add($pac) }
    }
    if ($restam.Count -gt 0) {
        $motivos[$item.Uid] = 'o Windows não deixou remover'
        if ($falhas.Count -gt 0) { $motivos[$item.Uid] = $motivos[$item.Uid] + ' (' + (@($falhas) -join ' | ') + ')' }
        Linha 'FALHOU' ($item.Nome + ' - ' + $motivos[$item.Uid])
        return 'falha'
    }
    if ($presos.Count -gt 0) {
        $motivos[$item.Uid] = 'faz parte do Windows e não sai'
        Linha 'PULOU' ($item.Nome + ' - ' + $motivos[$item.Uid])
        return 'pulou'
    }
    if ($falhas.Count -gt 0) {
        $motivos[$item.Uid] = 'saiu daqui, mas pode voltar numa atualização: ' + (@($falhas) -join ' | ')
        Linha 'FALHOU' ($item.Nome + ' - ' + $motivos[$item.Uid])
        return 'falha'
    }
    Linha 'REMOVIDO' $item.Nome
    return 'ok'
}
function CaminhoWinget {
    $c = Get-Command winget.exe -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($null -ne $c -and $c.Source) { return [string]$c.Source }
    $direto = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\winget.exe'
    if (Test-Path -LiteralPath $direto) { return $direto }
    try {
        $p = Get-AppxPackage -AllUsers -Name 'Microsoft.DesktopAppInstaller' -ErrorAction Stop | Sort-Object Version | Select-Object -Last 1
        if ($null -ne $p -and $p.InstallLocation) {
            $dentro = Join-Path $p.InstallLocation 'winget.exe'
            if (Test-Path -LiteralPath $dentro) { return $dentro }
        }
    } catch { }
    return ''
}
function RodarEspera([string]$programa, [string]$argumentos, [int]$segundos) {
    $r = [pscustomobject]@{ Codigo = -1; Erro = '' }
    try {
        $proc = $null
        if ($argumentos) { $proc = Start-Process -FilePath $programa -ArgumentList $argumentos -WindowStyle Hidden -PassThru -ErrorAction Stop }
        else { $proc = Start-Process -FilePath $programa -PassThru -ErrorAction Stop }
        [void]$proc.Handle
        if (-not $proc.WaitForExit($segundos * 1000)) { $r.Erro = 'demorou demais'; return $r }
        $r.Codigo = [int]$proc.ExitCode
    } catch { $r.Erro = $_.Exception.Message }
    return $r
}
function InstalarPelaLoja([string]$codigoLoja) {
    $winget = CaminhoWinget
    if (-not $winget) { return 'o winget não está neste Windows' }
    $origem = 'msstore'
    $r = RodarEspera $winget ('install --id ' + $codigoLoja + ' --source ' + $origem + ' --accept-package-agreements --accept-source-agreements --silent') 900
    if ($r.Erro) { return ('winget: ' + $r.Erro) }
    if ($r.Codigo -ne 0) { return ('winget código ' + $r.Codigo) }
    return ''
}
function LiberarLoja {
    if ($loja.Aberta) { return }
    $loja.Aberta = $true
    $loja.Situacao = ''
    if (-not (ServicoExiste 'wuauserv')) { return }
    $situacao = EstadoServico 'wuauserv'
    if ($situacao -eq 'ativo' -or $situacao -eq 'naoexiste') { return }
    CarregarServicos
    $loja.Situacao = $situacao
    Linha 'INFO' 'A Loja precisa do Windows Update para instalar; libero agora e travo de novo no fim'
    [void](LiberarServico 'Loja' $estadoServicos.Dados 'wuauserv' 'demand' 'Windows Update [wuauserv], só por enquanto')
}
function FecharLoja {
    if (-not $loja.Aberta) { return }
    $loja.Aberta = $false
    $situacao = [string]$loja.Situacao
    $loja.Situacao = ''
    if (-not $situacao) { return }
    if ($situacao -eq 'desativado') {
        [void](DefinirModo 'wuauserv' 'disabled')
        [void](PararServico 'wuauserv')
        Linha 'INFO' 'Windows Update desativado de novo, como estava'
        return
    }
    [void](BloquearServico 'Loja' $estadoServicos.Dados 'wuauserv' 'Windows Update [wuauserv], travado de novo')
    SalvarServicos
}
function AtualizarCacheApp($item) {
    if ($null -eq $cacheApps.Instalados) { return }
    $nomes = @($item.Pacotes)
    $outros = @($cacheApps.Instalados | Where-Object { $nomes -notcontains [string]$_.Name })
    $agora = New-Object System.Collections.ArrayList
    foreach ($pac in $nomes) { foreach ($p in @(PacotesInstalados $pac)) { [void]$agora.Add($p) } }
    $cacheApps.Instalados = @($outros) + @($agora)
}
function VoltarPacote([string]$pac) {
    if (@(PacotesInstalados $pac).Count -gt 0) { return $true }
    try {
        foreach ($p in @(Get-AppxPackage -AllUsers -Name $pac -ErrorAction Stop)) {
            if (-not $p.InstallLocation) { continue }
            $manifesto = Join-Path $p.InstallLocation 'AppxManifest.xml'
            if (-not (Test-Path -LiteralPath $manifesto)) { continue }
            try { Add-AppxPackage -DisableDevelopmentMode -Register $manifesto -ErrorAction Stop } catch { }
        }
    } catch { }
    return (@(PacotesInstalados $pac).Count -gt 0)
}
function ReligarApp($item) {
    CarregarApps
    $familias = @()
    if ($estadoApps.Dados.ContainsKey($item.Id)) { $familias = @($estadoApps.Dados[$item.Id]) }
    foreach ($pac in $item.Pacotes) { $familias += ($pac + '_8wekyb3d8bbwe') }
    foreach ($familia in @($familias | Select-Object -Unique)) {
        $chave = ChaveDeprovision ([string]$familia)
        if (Test-Path -LiteralPath $chave) { try { Remove-Item -LiteralPath $chave -Recurse -Force -ErrorAction Stop } catch { } }
    }
    $faltam = New-Object System.Collections.ArrayList
    foreach ($l in @($item.Loja)) {
        if (@(PacotesInstalados ([string]$l.Pacote)).Count -gt 0) { continue }
        [void]$faltam.Add($l)
    }
    if (@($item.Loja).Count -gt 0 -and $faltam.Count -eq 0) { Linha 'JÁ ESTAVA' ($item.Nome + ' (já está instalado)'); return 'ja' }
    if (@($item.Loja).Count -eq 0) {
        foreach ($pac in $item.Pacotes) { if (VoltarPacote $pac) { Linha 'REATIVADO' $item.Nome; return 'ok' } }
        Linha 'NÃO EXISTE' ($item.Nome + ' - ' + $item.SemVolta)
        return 'naoexiste'
    }
    $erros = New-Object System.Collections.ArrayList
    $parte = 0
    foreach ($l in @($faltam)) {
        $parte++
        if (VoltarPacote ([string]$l.Pacote)) { continue }
        LiberarLoja
        $trecho = ''
        if ($faltam.Count -gt 1) { $trecho = ' (' + $parte + ' de ' + $faltam.Count + ')' }
        Linha 'INFO' ('Baixando ' + $item.Nome + $trecho + ' da Loja, pode demorar...')
        $erro = ''
        foreach ($codigoLoja in @($l.Codigos)) {
            $erro = InstalarPelaLoja ([string]$codigoLoja)
            Start-Sleep -Seconds 1
            if (@(PacotesInstalados ([string]$l.Pacote)).Count -gt 0) { $erro = ''; break }
            if (-not $erro) { $erro = 'a Loja terminou, mas o app não apareceu' }
        }
        if ($erro -and $l.Opcional) { Linha 'INFO' ('Uma parte de ' + $item.Nome + ' não voltou (' + [string]$l.Pacote + '): ' + $erro) }
        elseif ($erro) { [void]$erros.Add($erro) }
    }
    if ($erros.Count -eq 0) { Linha 'REATIVADO' $item.Nome; return 'ok' }
    if ($item.SemVolta) { Linha 'NÃO EXISTE' ($item.Nome + ' - ' + $item.SemVolta); return 'naoexiste' }
    $motivos[$item.Uid] = (@($erros) -join ' | ') + '. Confira a internet, ou instale pela Microsoft Store com o Windows Update liberado na aba Serviços'
    Linha 'FALHOU' ($item.Nome + ' - ' + $motivos[$item.Uid])
    return 'falha'
}
function ExecutaveisOneDrive {
    $lista = New-Object System.Collections.ArrayList
    foreach ($raiz in @((Join-Path $env:LOCALAPPDATA 'Microsoft\OneDrive'), (Join-Path $env:ProgramFiles 'Microsoft OneDrive'), (Join-Path ([string]${env:ProgramFiles(x86)}) 'Microsoft OneDrive'))) {
        if (-not $raiz) { continue }
        $exe = Join-Path $raiz 'OneDrive.exe'
        if (Test-Path -LiteralPath $exe) { [void]$lista.Add($exe) }
    }
    return @($lista)
}
function DesinstaladoresOneDrive {
    $lista = New-Object System.Collections.ArrayList
    foreach ($chave in @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\OneDriveSetup.exe', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\OneDriveSetup.exe', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\OneDriveSetup.exe')) {
        $texto = [string](LerValorReg $chave 'UninstallString').Valor
        if (-not $texto) { continue }
        $achado = [regex]::Match($texto, '^\s*"?(?<exe>.+?\.exe)"?\s*(?<arg>.*)$', 'IgnoreCase')
        if ($achado.Success -and (Test-Path -LiteralPath $achado.Groups['exe'].Value)) {
            $argumento = $achado.Groups['arg'].Value.Trim()
            if ($argumento -notmatch '/uninstall') { $argumento = ('/uninstall ' + $argumento).Trim() }
            [void]$lista.Add([pscustomobject]@{ Exe = $achado.Groups['exe'].Value; Arg = $argumento })
        }
    }
    foreach ($exe in @(InstaladoresOneDrive)) { [void]$lista.Add([pscustomobject]@{ Exe = $exe; Arg = '/uninstall' }) }
    return @($lista)
}
function InstaladoresOneDrive {
    $lista = New-Object System.Collections.ArrayList
    foreach ($exe in @((Join-Path $env:SystemRoot 'System32\OneDriveSetup.exe'), (Join-Path $env:SystemRoot 'SysWOW64\OneDriveSetup.exe'))) {
        if (Test-Path -LiteralPath $exe) { [void]$lista.Add($exe) }
    }
    return @($lista)
}
function EstadoOneDrive {
    if (@(ExecutaveisOneDrive).Count -gt 0) { return 'ligado' }
    return 'desligado'
}
function SoNaNuvem {
    $raiz = [string][Environment]::GetEnvironmentVariable('OneDrive', 'User')
    if (-not $raiz) { $raiz = [string](LerValorReg 'HKCU:\Software\Microsoft\OneDrive' 'UserFolder').Valor }
    if (-not $raiz -or -not (Test-Path -LiteralPath $raiz)) { return 0 }
    $n = 0
    try {
        foreach ($arquivo in (Get-ChildItem -LiteralPath $raiz -Recurse -File -Force -ErrorAction SilentlyContinue)) {
            if (([int]$arquivo.Attributes -band 0x400000) -ne 0) { $n++ }
        }
    } catch { }
    return $n
}
function EsperarOneDriveSair([int]$segundos) {
    $limite = (Get-Date).AddSeconds($segundos)
    while ((Get-Date) -lt $limite) {
        if (@(ExecutaveisOneDrive).Count -eq 0) { return $true }
        Start-Sleep -Milliseconds 700
    }
    return (@(ExecutaveisOneDrive).Count -eq 0)
}
function DesligarOneDrive($item) {
    CarregarApps
    if (@(ExecutaveisOneDrive).Count -eq 0) { Linha 'JÁ ESTAVA' ($item.Nome + ' (não está instalado)'); return 'ja' }
    $nuvem = SoNaNuvem
    if ($nuvem -gt 0) {
        $motivos[$item.Uid] = 'há arquivos que existem só na nuvem (' + $nuvem + ') e deixariam de abrir neste PC. Baixe-os antes, ou desinstale pelas Configurações'
        Linha 'PULOU' ($item.Nome + ' - ' + $motivos[$item.Uid])
        return 'pulou'
    }
    $auto = LerValorReg $chaveRun 'OneDrive'
    if ($auto.Existia -and -not $estadoApps.Dados.ContainsKey('__onedriverun__')) { $estadoApps.Dados['__onedriverun__'] = [string]$auto.Valor }
    $estadoApps.Dados['__onedrive__'] = $true
    SalvarApps
    $detalhes = New-Object System.Collections.ArrayList
    foreach ($d in @(DesinstaladoresOneDrive)) {
        if (@(ExecutaveisOneDrive).Count -eq 0) { break }
        try { & taskkill.exe /f /im OneDrive.exe 2>&1 | Out-Null } catch { }
        $r = RodarEspera ([string]$d.Exe) ([string]$d.Arg) 180
        if ($r.Erro) { [void]$detalhes.Add($r.Erro) } elseif ($r.Codigo -ne 0) { [void]$detalhes.Add('código ' + $r.Codigo) }
        if (EsperarOneDriveSair 25) { break }
    }
    if (@(ExecutaveisOneDrive).Count -gt 0) {
        $texto = (@($detalhes | Select-Object -Unique) -join ', ')
        if (-not $texto) { $texto = 'o desinstalador rodou, mas o programa continua lá' }
        $motivos[$item.Uid] = $texto
        Linha 'FALHOU' ($item.Nome + ' - ' + $texto + '. Ele já está impedido de abrir pela política da aba Conta e nuvem')
        return 'falha'
    }
    [void](RemoverRegistro $chaveRun 'OneDrive')
    Linha 'REMOVIDO' ($item.Nome + ' (seus arquivos continuam na pasta e em onedrive.com)')
    return 'ok'
}
function DevolverInicioOneDrive {
    if ((LerValorReg $chaveRun 'OneDrive').Existia) { return }
    if (-not $estadoApps.Dados.ContainsKey('__onedriverun__')) { return }
    $texto = [string]$estadoApps.Dados['__onedriverun__']
    $achado = [regex]::Match($texto, '^\s*"?(?<exe>.+?\.exe)"?', 'IgnoreCase')
    if ($achado.Success -and (Test-Path -LiteralPath $achado.Groups['exe'].Value)) { [void](GravarRegistro $chaveRun 'OneDrive' 'String' $texto) }
}
function ReligarOneDrive($item) {
    CarregarApps
    if (@(ExecutaveisOneDrive).Count -gt 0) { Linha 'JÁ ESTAVA' ($item.Nome + ' (já está instalado)'); return 'ja' }
    foreach ($exe in @(InstaladoresOneDrive)) {
        [void](RodarEspera $exe '' 300)
        $limite = (Get-Date).AddSeconds(60)
        while ((Get-Date) -lt $limite -and @(ExecutaveisOneDrive).Count -eq 0) { Start-Sleep -Milliseconds 700 }
        if (@(ExecutaveisOneDrive).Count -gt 0) { DevolverInicioOneDrive; Linha 'REATIVADO' $item.Nome; return 'ok' }
    }
    $winget = CaminhoWinget
    if ($winget) {
        [void](RodarEspera $winget 'install --id Microsoft.OneDrive --source winget --accept-package-agreements --accept-source-agreements --silent' 600)
        if (@(ExecutaveisOneDrive).Count -gt 0) { DevolverInicioOneDrive; Linha 'REATIVADO' $item.Nome; return 'ok' }
    }
    $motivos[$item.Uid] = 'não achei o instalador; baixe em microsoft.com/onedrive'
    Linha 'FALHOU' ($item.Nome + ' - ' + $motivos[$item.Uid])
    return 'falha'
}
function DesfazerApps {
    $secao = 'Aplicativos'
    NovaSecao $secao
    CarregarApps
    if ($estadoApps.Dados.Count -eq 0) { Linha 'NÃO EXISTE' ($secao + ': nada guardado para desfazer'); return }
    foreach ($item in $itens) {
        if ($item.Tipo -ne 'app' -and $item.Tipo -ne 'onedrive') { continue }
        $tem = $estadoApps.Dados.ContainsKey($item.Id)
        if ($item.Tipo -eq 'onedrive') { $tem = $estadoApps.Dados.ContainsKey('__onedrive__') }
        if (-not $tem) { continue }
        $codigo = ReligarItem $item
        Contar $secao $codigo ($item.Nome + ': ' + [string]$motivos[$item.Uid])
        [void](AvisarEstado $item)
    }
    FecharLoja
    if ($placar[$secao].falha -eq 0) { MarcarUsado $arquivoApps; $estadoApps.Dados = $null }
}
$estadoEdge = @{ Dados = $null }
function CarregarEdge {
    if ($null -eq $estadoEdge.Dados) { $estadoEdge.Dados = CarregarEstado $arquivoEdge }
    foreach ($campo in @('atalhos', 'autoinicio')) {
        if (-not $estadoEdge.Dados.ContainsKey($campo)) { $estadoEdge.Dados[$campo] = New-Object System.Collections.ArrayList }
    }
}
function SalvarEdge { [void](SalvarEstado $estadoEdge.Dados $arquivoEdge 'Edge') }
function CaminhosAtalhosEdge {
    $candidatos = New-Object System.Collections.ArrayList
    foreach ($base in @((Join-Path $env:Public 'Desktop'), (Join-Path $env:USERPROFILE 'Desktop'), [Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('CommonDesktopDirectory'), (Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs'), (Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs'), (Join-Path $env:APPDATA 'Microsoft\Internet Explorer\Quick Launch'))) {
        if (-not $base) { continue }
        $caminho = Join-Path $base 'Microsoft Edge.lnk'
        if (@($candidatos | ForEach-Object { ([string]$_).ToLowerInvariant() }) -notcontains $caminho.ToLowerInvariant()) { [void]$candidatos.Add($caminho) }
    }
    return @($candidatos)
}
function AtalhosPresentes {
    return @(@(CaminhosAtalhosEdge) | Where-Object { Test-Path -LiteralPath $_ })
}
function EstadoEdgeAtalhos {
    if (@(AtalhosPresentes).Count -gt 0) { return 'ligado' }
    return 'desligado'
}
function NomeLivre([string]$nomeArquivo) {
    $base = [System.IO.Path]::GetFileNameWithoutExtension($nomeArquivo)
    $n = 1
    while ($true) {
        $caminho = Join-Path $pastaAtalhos ([string]$n + '_' + $base + '.lnk')
        if (-not (Test-Path -LiteralPath $caminho)) { return $caminho }
        $n++
    }
}
function DesligarEdgeAtalhos($item) {
    CarregarEdge
    $achados = @(AtalhosPresentes)
    if ($achados.Count -eq 0) { Linha 'JÁ ESTAVA' ($item.Nome + ' (nenhum atalho encontrado)'); return 'ja' }
    if (-not (Test-Path -LiteralPath $pastaAtalhos)) { New-Item -ItemType Directory -Path $pastaAtalhos -Force | Out-Null }
    $falhas = New-Object System.Collections.ArrayList
    foreach ($original in $achados) {
        $antiga = $null
        foreach ($a in @($estadoEdge.Dados['atalhos'])) { if ([string]$a.Orig -eq [string]$original -and (Test-Path -LiteralPath ([string]$a.Bak))) { $antiga = $a } }
        $destino = ''
        if ($null -ne $antiga) { $destino = [string]$antiga.Bak } else { $destino = NomeLivre 'Microsoft Edge.lnk' }
        try {
            Move-Item -LiteralPath $original -Destination $destino -Force -ErrorAction Stop
            if ($null -eq $antiga) { [void]$estadoEdge.Dados['atalhos'].Add(@{ Orig = [string]$original; Bak = $destino }) }
        } catch { [void]$falhas.Add($_.Exception.Message) }
    }
    SalvarEdge
    if (@(AtalhosPresentes).Count -gt 0) {
        $motivos[$item.Uid] = (@($falhas) -join ' | ')
        Linha 'FALHOU' ($item.Nome + ' - ' + $motivos[$item.Uid])
        return 'falha'
    }
    Linha 'OK' ($item.Nome + ' (guardados no backup: ' + $achados.Count + ')')
    return 'ok'
}
function CaminhoEdge {
    foreach ($raiz in @([string]${env:ProgramFiles(x86)}, [string]$env:ProgramFiles)) {
        if (-not $raiz) { continue }
        $exe = Join-Path $raiz 'Microsoft\Edge\Application\msedge.exe'
        if (Test-Path -LiteralPath $exe) { return $exe }
    }
    return ''
}
function DevolverAtalhosEdge {
    CarregarEdge
    $voltaram = 0
    $restam = New-Object System.Collections.ArrayList
    foreach ($a in @($estadoEdge.Dados['atalhos'])) {
        if (-not (Test-Path -LiteralPath ([string]$a.Bak))) { continue }
        try { Move-Item -LiteralPath ([string]$a.Bak) -Destination ([string]$a.Orig) -Force -ErrorAction Stop; $voltaram++ }
        catch { [void]$restam.Add($a); [void]$problemas.Add('Atalho do Edge não voltou: ' + [string]$a.Orig) }
    }
    $estadoEdge.Dados['atalhos'] = $restam
    SalvarEdge
    return $voltaram
}
function ReligarEdgeAtalhos($item) {
    if (@(AtalhosPresentes).Count -gt 0) { [void](DevolverAtalhosEdge); Linha 'JÁ ESTAVA' ($item.Nome + ' (já existem)'); return 'ja' }
    $n = DevolverAtalhosEdge
    if ($n -gt 0) { Linha 'REATIVADO' ($item.Nome + ' (' + $n + ' de volta)'); return 'ok' }
    $exe = CaminhoEdge
    if (-not $exe) { Linha 'NÃO EXISTE' ($item.Nome + ' - o Edge não está instalado'); return 'naoexiste' }
    try {
        $casca = New-Object -ComObject WScript.Shell -ErrorAction Stop
        $atalho = $casca.CreateShortcut((Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs\Microsoft Edge.lnk'))
        $atalho.TargetPath = $exe
        $atalho.Save()
    } catch {
        $motivos[$item.Uid] = $_.Exception.Message
        Linha 'FALHOU' ($item.Nome + ' - ' + $_.Exception.Message)
        return 'falha'
    }
    Linha 'REATIVADO' ($item.Nome + ' (criei o atalho no menu Iniciar)')
    return 'ok'
}
function ValoresAutoInicio {
    if (-not (Test-Path -LiteralPath $chaveRun)) { return @() }
    try { $k = Get-Item -LiteralPath $chaveRun -ErrorAction Stop } catch { return @() }
    return @($k.GetValueNames() | Where-Object { $_ -like 'MicrosoftEdgeAutoLaunch*' -or $_ -like '*MicrosoftEdge*AutoLaunch*' })
}
function EstadoEdgeInicio {
    if (@(ValoresAutoInicio).Count -gt 0) { return 'ligado' }
    return 'desligado'
}
function DesligarEdgeInicio($item) {
    CarregarEdge
    $nomes = @(ValoresAutoInicio)
    if ($nomes.Count -eq 0) { Linha 'JÁ ESTAVA' $item.Nome; return 'ja' }
    foreach ($n in $nomes) {
        $v = LerValorReg $chaveRun $n
        $outros = New-Object System.Collections.ArrayList
        foreach ($a in @($estadoEdge.Dados['autoinicio'])) { if ([string]$a.Nome -ne $n) { [void]$outros.Add($a) } }
        [void]$outros.Add(@{ Nome = $n; Valor = [string]$v.Valor; Tipo = [string]$v.Tipo })
        $estadoEdge.Dados['autoinicio'] = $outros
    }
    SalvarEdge
    $falhas = New-Object System.Collections.ArrayList
    foreach ($n in $nomes) {
        $erro = RemoverRegistro $chaveRun $n
        if ($erro) { [void]$falhas.Add($erro) }
    }
    if (@(ValoresAutoInicio).Count -gt 0) {
        $motivos[$item.Uid] = (@($falhas) -join ' | ')
        Linha 'FALHOU' ($item.Nome + ' - ' + $motivos[$item.Uid])
        return 'falha'
    }
    Linha 'OK' $item.Nome
    return 'ok'
}
function ReligarEdgeInicio($item) {
    CarregarEdge
    if (@(ValoresAutoInicio).Count -gt 0) { Linha 'JÁ ESTAVA' ($item.Nome + ' (já estava ativo)'); return 'ja' }
    $guardados = @($estadoEdge.Dados['autoinicio'])
    if ($guardados.Count -eq 0) { Linha 'NÃO EXISTE' ($item.Nome + ' - não havia início automático para devolver; para ligar, abra o Edge em Configurações > Sistema e desempenho'); return 'naoexiste' }
    $falhas = New-Object System.Collections.ArrayList
    foreach ($a in $guardados) {
        $erro = GravarRegistro $chaveRun ([string]$a.Nome) ([string]$a.Tipo) ([string]$a.Valor)
        if ($erro) { [void]$falhas.Add($erro) }
    }
    if ($falhas.Count -gt 0) {
        $motivos[$item.Uid] = (@($falhas) -join ' | ')
        Linha 'FALHOU' ($item.Nome + ' - ' + $motivos[$item.Uid])
        return 'falha'
    }
    $estadoEdge.Dados['autoinicio'] = New-Object System.Collections.ArrayList
    SalvarEdge
    Linha 'REATIVADO' $item.Nome
    return 'ok'
}
function DesfazerEdge {
    $secao = 'Edge'
    NovaSecao $secao
    if (-not (Test-Path -LiteralPath $arquivoEdge)) { Linha 'NÃO EXISTE' ($secao + ': nada guardado para desfazer'); return }
    $n = DevolverAtalhosEdge
    if ($n -gt 0) { Contar $secao 'ok' 'Atalhos'; Linha 'RESTAURADO' ('Atalhos do Edge (' + $n + ')') }
    $guardados = @($estadoEdge.Dados['autoinicio'])
    foreach ($a in $guardados) {
        $erro = GravarRegistro $chaveRun ([string]$a.Nome) ([string]$a.Tipo) ([string]$a.Valor)
        if ($erro) { Contar $secao 'falha' ([string]$a.Nome + ': ' + $erro); Linha 'ERRO' ([string]$a.Nome + ': ' + $erro) }
        else { Contar $secao 'ok' ([string]$a.Nome); Linha 'RESTAURADO' 'Edge iniciando com o Windows' }
    }
    if ($placar[$secao].falha -eq 0 -and @($estadoEdge.Dados['atalhos']).Count -eq 0) { MarcarUsado $arquivoEdge; $estadoEdge.Dados = $null }
}
function EstadoPoliticaRegiao([string]$texto) {
    try { $j = $texto | ConvertFrom-Json -ErrorAction Stop } catch { return '' }
    foreach ($p in @($j.policies)) { if ($null -ne $p -and [string]$p.'$comment' -eq 'Edge is uninstallable.') { return [string]$p.defaultState } }
    return ''
}
function FecharPortaoEdge {
    $arquivoPortao = Join-Path $pastaPortao 'edge-estado.xml'
    $copia = Join-Path $pastaPortao 'IntegratedServicesRegionPolicySet.json.bak'
    $json = Join-Path $env:SystemRoot 'System32\IntegratedServicesRegionPolicySet.json'
    if (-not (Test-Path -LiteralPath $copia) -or -not (Test-Path -LiteralPath $json)) { return 'nada' }
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    $original = ''
    $atual = ''
    try {
        $original = [System.IO.File]::ReadAllText($copia, $utf8)
        $atual = [System.IO.File]::ReadAllText($json, $utf8)
    } catch { return 'nada' }
    if ((EstadoPoliticaRegiao $original) -ne 'disabled') { return 'nada' }
    if ((EstadoPoliticaRegiao $atual) -ne 'enabled') { return 'nada' }
    $padrao = '(?s)("\$comment":\s*"' + [regex]::Escape('Edge is uninstallable.') + '"(?:(?!"\$comment").)*?"defaultState":\s*")enabled(")'
    $novo = (New-Object System.Text.RegularExpressions.Regex($padrao)).Replace($atual, '${1}disabled${2}', 1)
    if ((EstadoPoliticaRegiao $novo) -ne 'disabled') { return 'falha' }
    try {
        & takeown.exe /f $json /a 2>&1 | Out-Null
        & icacls.exe $json /grant '*S-1-5-32-544:F' 2>&1 | Out-Null
    } catch { }
    try {
        if ($novo -eq $original) { [System.IO.File]::WriteAllBytes($json, [System.IO.File]::ReadAllBytes($copia)) }
        else { [System.IO.File]::WriteAllText($json, $novo, $utf8) }
    } catch { }
    $lido = ''
    try { $lido = [System.IO.File]::ReadAllText($json, $utf8) } catch { }
    if ($lido -ne $novo) { return 'falha' }
    try {
        & icacls.exe $json /grant:r '*S-1-5-32-544:RX' 2>&1 | Out-Null
        & icacls.exe $json /setowner '*S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464' 2>&1 | Out-Null
    } catch { }
    if (Test-Path -LiteralPath $arquivoPortao) { MarcarUsado $arquivoPortao }
    return 'ok'
}
$escolhas = @{ Dados = $null; Servicos = $null }
function CarregarEscolhas {
    if ($null -eq $escolhas.Dados) { $escolhas.Dados = CarregarEstado $arquivoEscolhas }
    if ($null -eq $escolhas.Servicos) { $escolhas.Servicos = CarregarEstado $arquivoLiberados }
}
function EstaEscolhido($item) {
    CarregarEscolhas
    if ($item.Tipo -eq 'servico') { return $escolhas.Servicos.ContainsKey($item.Id) }
    return $escolhas.Dados.ContainsKey($item.Uid)
}
function MarcarEscolha($item, [bool]$manterAtivo) {
    CarregarEscolhas
    $mapa = $escolhas.Dados
    $chave = $item.Uid
    if ($item.Tipo -eq 'servico') { $mapa = $escolhas.Servicos; $chave = $item.Id }
    if ($manterAtivo) { $mapa[$chave] = [pscustomobject]@{ Id = $chave; Nome = $item.Nome; Quando = (Get-Date).ToString('dd/MM/yyyy HH:mm') } }
    elseif ($mapa.ContainsKey($chave)) { $mapa.Remove($chave) }
}
function SalvarEscolhas {
    CarregarEscolhas
    [void](SalvarEstado $escolhas.Dados $arquivoEscolhas 'Escolhas do painel')
    [void](SalvarEstado $escolhas.Servicos $arquivoLiberados 'Escolhas do painel')
}
function EstadoDe($item) {
    try {
        switch ($item.Tipo) {
            'reg' { return (EstadoReg $item) }
            'tarefa' { return (EstadoTarefa $item) }
            'servico' { return (EstadoItemServico $item) }
            'jogo' { return (EstadoJogo $item) }
            'hiber' { return (EstadoHibernacao) }
            'app' { return (EstadoApp $item) }
            'onedrive' { return (EstadoOneDrive) }
            'edge-atalhos' { return (EstadoEdgeAtalhos) }
            'edge-inicio' { return (EstadoEdgeInicio) }
        }
    } catch { }
    return 'erro'
}
function DesligarItem($item) {
    try {
        switch ($item.Tipo) {
            'reg' { return (DesligarReg $item) }
            'tarefa' { return (DesligarTarefa $item) }
            'servico' { return (DesligarServico $item) }
            'jogo' { return (DesligarJogo $item) }
            'hiber' { return (DesligarHibernacao $item) }
            'app' { $codigo = DesligarApp $item; AtualizarCacheApp $item; return $codigo }
            'onedrive' { return (DesligarOneDrive $item) }
            'edge-atalhos' { return (DesligarEdgeAtalhos $item) }
            'edge-inicio' { return (DesligarEdgeInicio $item) }
        }
    } catch {
        $motivos[$item.Uid] = $_.Exception.Message
        Linha 'ERRO' ($item.Nome + ': ' + $_.Exception.Message)
    }
    return 'falha'
}
function ReligarItem($item) {
    try {
        switch ($item.Tipo) {
            'reg' { return (ReligarReg $item) }
            'tarefa' { return (ReligarTarefa $item) }
            'servico' { return (ReligarServico $item) }
            'jogo' { return (ReligarJogo $item) }
            'hiber' { return (ReligarHibernacao $item) }
            'app' { $codigo = ReligarApp $item; AtualizarCacheApp $item; return $codigo }
            'onedrive' { return (ReligarOneDrive $item) }
            'edge-atalhos' { return (ReligarEdgeAtalhos $item) }
            'edge-inicio' { return (ReligarEdgeInicio $item) }
        }
    } catch {
        $motivos[$item.Uid] = $_.Exception.Message
        Linha 'ERRO' ($item.Nome + ': ' + $_.Exception.Message)
    }
    return 'falha'
}
function AvisarEstado($item) {
    if ($item.Tipo -eq 'tarefa') {
        $id = ([string]$item.Pasta + [string]$item.Tarefa).ToLowerInvariant()
        if ($null -ne $cacheTarefas.Mapa) {
            $s = SituacaoTarefa $item.Pasta $item.Tarefa
            if ($s -eq '') { [void]$cacheTarefas.Mapa.Remove($id) } else { $cacheTarefas.Mapa[$id] = $s }
        }
    }
    $estado = EstadoDe $item
    Enviar @{ T = 'item'; Uid = $item.Uid; Estado = $estado; Escolhido = [bool](EstaEscolhido $item) }
    return $estado
}
function SalvarTudo {
    SalvarFontes
    SalvarTarefas
}
function GuardarOriginais {
    $guardados = 0
    foreach ($item in $itens) {
        try {
            if ($item.Tipo -eq 'reg') { foreach ($v in (ValoresDoItem $item)) { GuardarOriginal $v }; $guardados++ }
            elseif ($item.Tipo -eq 'servico') { GuardarServico $item; $guardados++ }
            elseif ($item.Tipo -eq 'tarefa') {
                $s = SituacaoTarefa $item.Pasta $item.Tarefa
                if ($s -ne '') { GuardarTarefa $item $s; $guardados++ }
            }
        } catch { Gravar ('  Original não guardado: ' + $item.Nome + ' - ' + $_.Exception.Message) }
    }
    SalvarTudo
    SalvarServicos
    JogosPreparar
    return $guardados
}
function Processar($item, [string]$acao) {
    $antes = $problemas.Count
    $motivos.Remove($item.Uid)
    $codigo = 'falha'
    if ($acao -eq 'desligar') { $codigo = [string](DesligarItem $item) } else { $codigo = [string](ReligarItem $item) }
    if ($codigo -eq 'falha' -and -not $motivos[$item.Uid] -and $problemas.Count -gt $antes) {
        $texto = [string]$problemas[$problemas.Count - 1] -replace '^[^:\[]{3,14}: ', ''
        $motivos[$item.Uid] = $texto -replace ('^' + [regex]::Escape([string]$item.Nome) + '( \[[^\]]+\])?(: | - )'), ''
    }
    while ($problemas.Count -gt $antes) { $problemas.RemoveAt($problemas.Count - 1) }
    return $codigo
}
$ordemPassos = @('telemetria', 'permissoes', 'pesquisa', 'atualizacoes', 'avisos', 'explorador', 'conta', 'sistema', 'jogos', 'tarefas', 'servicos', 'apps', 'edge')
function NomesDosPassos {
    $nomes = New-Object System.Collections.ArrayList
    [void]$nomes.Add('Ponto de restauração')
    [void]$nomes.Add('Cópias de segurança')
    foreach ($id in $ordemPassos) { foreach ($a in $abas) { if ($a.Id -eq $id) { [void]$nomes.Add([string]$a.Passo) } } }
    [void]$nomes.Add('Política de Grupo do Windows')
    [void]$nomes.Add('Conferência final')
    return @($nomes)
}
function LimparMemoria {
    $placar.Clear()
    $problemas.Clear()
    $motivos.Clear()
    $filaGpo.Clear()
    $filaSoltar.Clear()
    $aplicadosDireto.Clear()
    $estadosReg.Clear()
    $fontesMudadas.Clear()
    $estadoTarefas.Dados = $null
    $estadoTarefas.Mudou = $false
    $estadoServicos.Dados = $null
    $estadoApps.Dados = $null
    $estadoEdge.Dados = $null
    $escolhas.Dados = $null
    $escolhas.Servicos = $null
    $jogos.Backup = $null
    $cacheTarefas.Mapa = $null
    $cacheApps.Instalados = $null
    $cacheApps.Provisionados = $null
}
function PassoCopias {
    $pastaCopias = Join-Path $pasta ('copias-' + $carimbo)
    try { New-Item -ItemType Directory -Force -Path $pastaCopias -ErrorAction Stop | Out-Null } catch {
        Linha 'ERRO' ('Pasta das cópias não criada: ' + $_.Exception.Message)
        [void]$problemas.Add('Cópias de segurança: pasta não criada')
        $pastaCopias = $pasta
    }
    $n = ExportarChaves $chavesCopia $pastaCopias
    Linha 'OK' ('Registro copiado (' + $n + ' chaves)')
    $pastaSvc = Join-Path $pastaCopias 'servicos'
    $copiados = 0
    $semCopia = New-Object System.Collections.ArrayList
    try { New-Item -ItemType Directory -Force -Path $pastaSvc -ErrorAction Stop | Out-Null } catch { }
    foreach ($nomeSvc in (@($nomesServicos) + @($essenciais | ForEach-Object { [string]$_.Nome }))) {
        if (-not (ServicoExiste $nomeSvc)) { continue }
        $codigoCopia = -1
        try { & reg.exe export ('HKLM\SYSTEM\CurrentControlSet\Services\' + $nomeSvc) (Join-Path $pastaSvc ($nomeSvc + '.reg')) /y 2>&1 | Out-Null; $codigoCopia = $LASTEXITCODE } catch { }
        if ($codigoCopia -eq 0) { $copiados++ } else { [void]$semCopia.Add($nomeSvc) }
    }
    if ($semCopia.Count -eq 0) { Linha 'OK' ('Serviços copiados (' + $copiados + ')') }
    else {
        Linha 'ERRO' ('Serviços sem cópia: ' + (@($semCopia) -join ', '))
        [void]$problemas.Add('Cópias de segurança: serviços sem cópia (' + (@($semCopia) -join ', ') + ')')
    }
    $pastaXml = Join-Path $pastaCopias 'tarefas'
    $tarefasCopiadas = 0
    try {
        New-Item -ItemType Directory -Force -Path $pastaXml -ErrorAction Stop | Out-Null
        foreach ($item in $itens) {
            if ($item.Tipo -ne 'tarefa') { continue }
            try {
                $texto = Export-ScheduledTask -TaskPath $item.Pasta -TaskName $item.Tarefa -ErrorAction Stop
                if ($texto) { $texto | Out-File -LiteralPath (Join-Path $pastaXml ((($item.Pasta + $item.Tarefa) -replace '[\\/:*?"<>| ]', '_') + '.xml')) -Encoding UTF8; $tarefasCopiadas++ }
            } catch { }
        }
    } catch { }
    Linha 'OK' ('Tarefas copiadas (' + $tarefasCopiadas + ')')
    $pastaGpoCopia = Join-Path $pastaCopias 'grupolocal'
    try {
        New-Item -ItemType Directory -Force -Path $pastaGpoCopia -ErrorAction Stop | Out-Null
        $arquivosGpo = CopiarArquivosGpo $pastaGpoCopia
        Linha 'OK' ('Política de Grupo local copiada (' + $arquivosGpo + ' arquivos)')
    } catch { Linha 'ERRO' 'Cópia da Política de Grupo local não gravada' }
    ReconciliarOriginais
    $guardados = GuardarOriginais
    Linha 'OK' ('Valor original de ' + $guardados + ' opções guardado, para o painel poder voltar')
    Aviso ('Tudo em ' + $pastaCopias) 'Gray'
}
function ConferirTudo($resultados) {
    Aviso 'Lendo de novo cada opção direto do Windows...' 'Gray'
    $cacheTarefas.Mapa = MapaTarefas
    LerApps
    $pendentes = New-Object System.Collections.ArrayList
    foreach ($item in $itens) {
        $antes = [string]$resultados[$item.Uid]
        if ($antes -eq 'fora' -or $antes -eq 'escolhido') { continue }
        $estado = EstadoDe $item
        if ($estado -eq 'desligado' -or $estado -eq 'naoexiste') {
            if ($antes -eq 'falha' -or $antes -eq 'aguarda') { $resultados[$item.Uid] = 'ok'; $motivos.Remove($item.Uid) }
            continue
        }
        if ($antes -eq 'pulou' -or $antes -eq 'naoexiste') { continue }
        [void]$pendentes.Add($item)
    }
    if ($pendentes.Count -eq 0) { Linha 'OK' 'Tudo que deveria estar desativado está desativado'; return }
    Linha 'DE NOVO' ((Quantas $pendentes.Count) + (Flexao $pendentes.Count ' ainda não ficou certa' ' ainda não ficaram certas') + '; tentando mais uma vez')
    $jaAvisado = @{}
    foreach ($item in $pendentes) {
        $guardado = [string]$motivos[$item.Uid]
        $jaAvisado[$item.Uid] = ((Processar $item 'desligar') -eq 'falha')
        if (-not $motivos[$item.Uid] -and $guardado) { $motivos[$item.Uid] = $guardado }
    }
    SalvarTudo
    if ($filaGpo.Count -gt 0) { FinalizarPoliticas $false }
    $cacheTarefas.Mapa = MapaTarefas
    foreach ($item in $pendentes) {
        $estado = EstadoDe $item
        if ($estado -eq 'desligado' -or $estado -eq 'naoexiste') {
            $resultados[$item.Uid] = 'ok'
            $motivos.Remove($item.Uid)
            Linha 'OK' ($item.Nome + ' (agora ficou certo)')
            continue
        }
        $motivo = [string]$motivos[$item.Uid]
        if ($motivo -match 'depois de reiniciar') { $resultados[$item.Uid] = 'reiniciar'; continue }
        if (-not $motivo) {
            if ($estado -eq 'solto') { $motivo = 'ficou desativado, mas sem a trava' }
            elseif ($estado -eq 'erro') { $motivo = 'não consegui conferir' }
            else { $motivo = 'o Windows colocou de volta' }
            $motivos[$item.Uid] = $motivo
        }
        $resultados[$item.Uid] = 'falha'
        if (-not $jaAvisado[$item.Uid]) { Linha 'FALHOU' ($item.Nome + ' - ' + $motivo) }
    }
}
function Resumir($resultados) {
    $conta = @{ ok = 0; ja = 0; naoexiste = 0; escolhido = 0; fora = 0; pulou = 0; reiniciar = 0; falha = 0; aguarda = 0 }
    foreach ($k in @($resultados.Keys)) { $conta[[string]$resultados[$k]] = [int]$conta[[string]$resultados[$k]] + 1 }
    Titulo 'RESUMO'
    Aviso ('Desativado ou ajustado agora: ' + $conta.ok) 'Green'
    Aviso ('Já estava certo: ' + $conta.ja) 'Green'
    Aviso ('Não existe neste Windows: ' + $conta.naoexiste) 'Gray'
    if ($conta.reiniciar -gt 0) { Aviso ('Vale depois de reiniciar: ' + $conta.reiniciar) 'Yellow' }
    if ($conta.escolhido -gt 0) { Aviso ('Ficou ativo porque você reativou no painel: ' + $conta.escolhido) 'Cyan' }
    if ($conta.fora -gt 0) { Aviso ('Fora deste arquivo (só no painel): ' + $conta.fora) 'Cyan' }
    if ($conta.pulou -gt 0) { Aviso ('Pulado por segurança: ' + $conta.pulou) 'Yellow' }
    if ($conta.falha -gt 0) { Aviso ('Com problema: ' + $conta.falha) 'Red' }
    foreach ($item in $itens) {
        $r = [string]$resultados[$item.Uid]
        if ($r -eq 'falha') { Aviso ('  - ' + $item.Nome + ': ' + [string]$motivos[$item.Uid]) 'Red' }
        elseif ($r -eq 'pulou') { $texto = '  - ' + $item.Nome; if ($motivos[$item.Uid]) { $texto = $texto + ': ' + [string]$motivos[$item.Uid] }; Aviso $texto 'Yellow' }
        elseif ($r -eq 'escolhido') { Aviso ('  - ' + $item.Nome) 'Cyan' }
        elseif ($r -eq 'fora' -and $motivos[$item.Uid]) { Aviso ('  - ' + [string]$motivos[$item.Uid]) 'Yellow' }
    }
    foreach ($x in @($problemas)) { Aviso ('  - ' + $x) 'Yellow' }
    if ($estadoRun.Log) { Aviso ('Relatório completo: ' + $estadoRun.Log) 'Gray' }
    return $conta
}
function FluxoTudo {
    LimparMemoria
    $estadoRun.Reiniciar = $false
    $estadoRun.Log = Join-Path $pasta ('otimizar-log-' + $carimbo + '.txt')
    $nomes = NomesDosPassos
    $total = $nomes.Count
    $resultados = @{}
    Aviso ('Início: ' + (Get-Date).ToString('dd/MM/yyyy HH:mm') + ' | ' + $nomeWindows + ' ' + $versaoWindows + ' (build ' + $build + ')') 'Gray'
    $passo = 1
    Enviar @{ T = 'passo'; N = $passo; Estado = 'fazendo' }
    Titulo ('PASSO ' + $passo + ' de ' + $total + ' - ' + $nomes[$passo - 1])
    $okPonto = CriarPontoRestauracao 'Antes de otimizar o Windows'
    $situacaoPonto = 'feito'
    if (-not $okPonto) { $situacaoPonto = 'atencao' }
    Enviar @{ T = 'passo'; N = $passo; Estado = $situacaoPonto }
    $passo = 2
    Enviar @{ T = 'passo'; N = $passo; Estado = 'fazendo' }
    Titulo ('PASSO ' + $passo + ' de ' + $total + ' - ' + $nomes[$passo - 1])
    PassoCopias
    Enviar @{ T = 'passo'; N = $passo; Estado = 'feito' }
    foreach ($id in $ordemPassos) {
        $passo++
        Enviar @{ T = 'passo'; N = $passo; Estado = 'fazendo' }
        Titulo ('PASSO ' + $passo + ' de ' + $total + ' - ' + $nomes[$passo - 1])
        if ($id -eq 'servicos') { ReligarEssenciais }
        if ($id -eq 'apps') { Aviso 'Lendo os aplicativos instalados...' 'Gray'; LerApps }
        $falhas = 0
        foreach ($item in $itens) {
            if ($item.Aba -ne $id) { continue }
            $codigo = ''
            if ($item.Fora) {
                $codigo = 'fora'
                $agoraItem = EstadoDe $item
                if ($agoraItem -eq 'desligado' -or $agoraItem -eq 'parcial') {
                    $falta = ' não está instalado'
                    if ($agoraItem -eq 'parcial') { $falta = ' está incompleto' }
                    $motivos[$item.Uid] = $item.Nome + $falta + '. Se quiser de volta: 2-painel.bat, aba Aplicativos, marque e clique em Reinstalar'
                    Linha 'INFO' ([string]$motivos[$item.Uid])
                } else { Linha 'MANTIDO' ($item.Nome + ' - ' + $item.Fora) }
            }
            elseif (EstaEscolhido $item) { Linha 'MANTIDO' ($item.Nome + ' - você reativou no painel, então não mexo'); $codigo = 'escolhido' }
            else { $codigo = Processar $item 'desligar' }
            $resultados[$item.Uid] = $codigo
            if ($codigo -eq 'falha') { $falhas++ }
            Enviar @{ T = 'avanco' }
        }
        SalvarTudo
        if ($id -eq 'sistema') { InformarCriptografia }
        if ($id -eq 'edge') {
            $portao = FecharPortaoEdge
            if ($portao -eq 'ok') { Linha 'OK' 'Arquivo do Windows que o antigo remover-edge tinha alterado: devolvido ao original' }
            elseif ($portao -eq 'falha') { Linha 'FALHOU' 'Arquivo que o antigo remover-edge alterou não voltou; a cópia está em C:\backup-edge'; [void]$problemas.Add('O arquivo de região que o antigo remover-edge alterou não voltou ao original') }
        }
        $situacao = 'feito'
        if ($falhas -gt 0) { $situacao = 'atencao' }
        Enviar @{ T = 'passo'; N = $passo; Estado = $situacao }
    }
    $passo++
    Enviar @{ T = 'passo'; N = $passo; Estado = 'fazendo' }
    Titulo ('PASSO ' + $passo + ' de ' + $total + ' - ' + $nomes[$passo - 1])
    FinalizarPoliticas $true
    Enviar @{ T = 'passo'; N = $passo; Estado = 'feito' }
    $passo++
    Enviar @{ T = 'passo'; N = $passo; Estado = 'fazendo' }
    Titulo ('PASSO ' + $passo + ' de ' + $total + ' - ' + $nomes[$passo - 1])
    ConferirTudo $resultados
    SalvarEscolhas
    $conta = Resumir $resultados
    $situacao = 'feito'
    if ($conta.falha -gt 0) { $situacao = 'atencao' }
    Enviar @{ T = 'passo'; N = $passo; Estado = $situacao }
    $frase = 'Tudo pronto: ' + ($conta.ok + $conta.ja) + ' opções desativadas ou ajustadas, nenhuma com problema.'
    if ($conta.falha -gt 0) { $frase = 'Terminou: ' + ($conta.ok + $conta.ja) + ' opções desativadas ou ajustadas e ' + $conta.falha + ' com problema (veja o fim da lista).' }
    Enviar @{ T = 'resumo'; Texto = $frase; Problema = ($conta.falha -gt 0) }
}
function FluxoLer {
    $cacheTarefas.Mapa = MapaTarefas
    foreach ($item in $itens) {
        if ($item.Tipo -eq 'app' -or $item.Tipo -eq 'onedrive') { continue }
        [void](AvisarEstado $item)
        Enviar @{ T = 'avanco' }
    }
    LerApps
    foreach ($item in $itens) {
        if ($item.Tipo -ne 'app' -and $item.Tipo -ne 'onedrive') { continue }
        [void](AvisarEstado $item)
        Enviar @{ T = 'avanco' }
    }
}
function PrepararLogPainel {
    $estadoRun.Log = Join-Path $pasta ('painel-log-' + $carimbo + '.txt')
}
function FluxoSelecionados($uids, [string]$acao) {
    PrepararLogPainel
    $estadoRun.Reiniciar = $false
    $problemas.Clear()
    $lista = New-Object System.Collections.ArrayList
    foreach ($u in @($uids)) { if ($porUid.ContainsKey([string]$u)) { [void]$lista.Add($porUid[[string]$u]) } }
    if ($acao -eq 'religar') {
        foreach ($item in @($lista)) {
            foreach ($j in @($item.Junto | Where-Object { $_ })) {
                $par = $porUid[[string]$j]
                if ($null -eq $par -or @($lista | ForEach-Object { $_.Uid }) -contains $par.Uid) { continue }
                $e = EstadoDe $par
                if ($e -eq 'desligado' -or $e -eq 'parcial') { [void]$lista.Add($par); Linha 'INFO' ('"' + $item.Nome + '" precisa também de "' + $par.Nome + '"; vai junto') }
            }
        }
    }
    $tituloAcao = 'DESATIVANDO'
    if ($acao -eq 'religar') { $tituloAcao = 'REATIVANDO' }
    Titulo ($tituloAcao + ' ' + (Quantas $lista.Count).ToUpper() + ' - ' + (Get-Date).ToString('HH:mm'))
    $contas = @{ certo = 0; falha = 0; semefeito = 0 }
    $codigos = @{}
    foreach ($item in $lista) {
        $codigos[$item.Uid] = Processar $item $acao
        Enviar @{ T = 'avanco' }
    }
    FecharLoja
    SalvarTudo
    if ($acao -eq 'desligar') { FinalizarPoliticas $false } else { SoltarPoliticas }
    foreach ($item in $lista) {
        $codigo = [string]$codigos[$item.Uid]
        $estado = AvisarEstado $item
        if ($codigo -eq 'falha' -and (($acao -eq 'desligar' -and $estado -ne 'desligado') -or ($acao -eq 'religar' -and $estado -ne 'ligado'))) { $contas.falha++; continue }
        if ($codigo -eq 'naoexiste' -or $codigo -eq 'pulou') { $contas.semefeito++; continue }
        if ($acao -eq 'desligar') { MarcarEscolha $item $false } else { MarcarEscolha $item $true }
        [void](AvisarEstado $item)
        $contas.certo++
    }
    SalvarEscolhas
    $verbo = Flexao $contas.certo ' desativada' ' desativadas'
    if ($acao -eq 'religar') { $verbo = Flexao $contas.certo ' reativada' ' reativadas' }
    $frase = (Quantas $contas.certo) + $verbo
    if ($contas.semefeito -gt 0) { $frase = $frase + ', ' + $contas.semefeito + ' sem efeito neste Windows' }
    if ($contas.falha -gt 0) { $frase = $frase + ', ' + $contas.falha + ' com problema (veja as linhas em vermelho)' }
    $corFrase = 'Green'
    if ($contas.falha -gt 0) { $corFrase = 'Red' }
    Aviso ($frase + '.') $corFrase
    if ($estadoRun.Reiniciar) { Aviso 'Reinicie o PC para tudo valer.' 'Yellow' }
    Enviar @{ T = 'resumo'; Texto = ($frase + '.'); Problema = ($contas.falha -gt 0) }
}
function FluxoReverter([bool]$comApps) {
    LimparMemoria
    $estadoRun.Reiniciar = $false
    $estadoRun.Log = Join-Path $pasta ('reverter-log-' + $carimbo + '.txt')
    Aviso ('Início: ' + (Get-Date).ToString('dd/MM/yyyy HH:mm') + ' | ' + $nomeWindows + ' (build ' + $build + ')') 'Gray'
    Titulo 'REVERTER 1 de 8 - Ponto de restauração'
    [void](CriarPontoRestauracao 'Antes de reverter a otimizacao')
    $problemas.Clear()
    ReconciliarOriginais
    $gerenciados = IdsGerenciadosGpo
    Titulo 'REVERTER 2 de 8 - Jogos e energia'
    DesfazerJogos
    Titulo 'REVERTER 3 de 8 - Disco, login e criptografia'
    DesfazerDisco
    DesfazerValores 'Criptografia' $arquivosFonte['criptografia'] $gerenciados
    Titulo 'REVERTER 4 de 8 - Serviços'
    DesfazerServicos
    Titulo 'REVERTER 5 de 8 - Tarefas agendadas'
    DesfazerTarefas 'Tarefas'
    Titulo 'REVERTER 6 de 8 - Edge'
    DesfazerEdge
    Titulo 'REVERTER 7 de 8 - Registro e políticas'
    DesfazerValores 'Notificações' $arquivosFonte['notificacoes'] $gerenciados
    DesfazerValores 'Registro' $arquivosFonte['registro'] $gerenciados
    DesfazerValores 'Políticas' $arquivosFonte['politicas'] $gerenciados
    DesfazerGrupoLocal
    Titulo 'REVERTER 8 de 8 - Aplicativos'
    $semVolta = 0
    if ($comApps) {
        DesfazerApps
        $semVolta = [int]$placar['Aplicativos'].naoexiste
    } else { Aviso 'Aplicativos ficaram como estão, como você escolheu.' 'Gray' }
    MarcarUsado $arquivoEscolhas
    MarcarUsado $arquivoLiberados
    $lista = @($problemas)
    $frase = 'Tudo voltou ao que era antes.'
    if (-not $comApps) { $frase = 'Tudo voltou ao que era antes, menos os aplicativos.' }
    elseif ($semVolta -gt 0) { $frase = 'Tudo voltou ao que era antes, menos ' + (Flexao $semVolta '1 aplicativo que a Microsoft encerrou.' ([string]$semVolta + ' aplicativos que a Microsoft encerrou.')) }
    if ($lista.Count -eq 0) { Aviso $frase 'Green' }
    else {
        Aviso ('Voltou, mas ' + (Flexao $lista.Count '1 item deu problema:' ([string]$lista.Count + ' itens deram problema:'))) 'Red'
        foreach ($x in $lista) { Aviso ('  - ' + $x) 'Red' }
    }
    $estadoRun.Reiniciar = $true
    if ($estadoRun.Log) { Aviso ('Relatório completo: ' + $estadoRun.Log) 'Gray' }
    $temProblema = $lista.Count -gt 0
    LimparMemoria
    FluxoLer
    if ($temProblema) { $frase = 'Voltou, mas ' + (Flexao $lista.Count '1 item deu problema' ([string]$lista.Count + ' itens deram problema')) + ' (veja as linhas em vermelho).' }
    Enviar @{ T = 'resumo'; Texto = $frase; Problema = $temProblema }
}
function ExecutarPedido {
    try {
        $pedido = $ponte.Pedido
        switch ([string]$pedido.Acao) {
            'tudo' { FluxoTudo }
            'ler' { FluxoLer }
            'desligar' { FluxoSelecionados $pedido.Itens 'desligar' }
            'religar' { FluxoSelecionados $pedido.Itens 'religar' }
            'reverter' { FluxoReverter ([bool]$pedido.Apps) }
        }
    } catch {
        Aviso ('Erro inesperado: ' + $_.Exception.Message + ' (linha ' + $_.InvocationInfo.ScriptLineNumber + ')') 'Red'
        Enviar @{ T = 'resumo'; Texto = ('Erro inesperado: ' + $_.Exception.Message); Problema = $true }
        try { SalvarTudo } catch { }
    } finally {
        try { FecharLoja } catch { }
        Enviar @{ T = 'fim'; Reiniciar = [bool]$estadoRun.Reiniciar }
    }
}
$trabalho = @{ Espaco = $null; Motor = $null; Andamento = $null; Pronto = $false; Carregando = $false }
$gui = @{ Form = $null; Caixa = $null; Ocupado = $false; Botoes = @(); Relogio = $null; Feitos = 0; Total = 1; Reiniciar = $false }
function LerPrograma {
    $texto = [System.IO.File]::ReadAllText($env:OTIM_SCRIPT, [System.Text.Encoding]::UTF8)
    return ($texto -split (':::PSPAY' + 'LOAD:::'))[-1]
}
function CriarPonte {
    $nova = [hashtable]::Synchronized(@{ Fila = $null; Pedido = $null })
    $nova.Fila = New-Object 'System.Collections.Concurrent.ConcurrentQueue[object]'
    return $nova
}
function AbrirMotor {
    $espaco = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace()
    $espaco.ApartmentState = [System.Threading.ApartmentState]::STA
    $espaco.ThreadOptions = [System.Management.Automation.Runspaces.PSThreadOptions]::ReuseThread
    $espaco.Open()
    $espaco.SessionStateProxy.SetVariable('ponte', $ponteJanela)
    $trabalho.Espaco = $espaco
    $trabalho.Pronto = $false
}
function LancarNoMotor([string]$texto) {
    $motor = [System.Management.Automation.PowerShell]::Create()
    $motor.Runspace = $trabalho.Espaco
    [void]$motor.AddScript($texto)
    $trabalho.Motor = $motor
    $trabalho.Andamento = $motor.BeginInvoke()
}
function IniciarPedido($pedido) {
    $ponteJanela.Pedido = $pedido
    if ($trabalho.Pronto) { LancarNoMotor 'ExecutarPedido'; return }
    $trabalho.Carregando = $true
    LancarNoMotor (LerPrograma)
}
function EsperandoCarga {
    if (-not $trabalho.Carregando) { return $false }
    if (-not $trabalho.Andamento.IsCompleted) { return $true }
    EncerrarPedido
    $trabalho.Carregando = $false
    $trabalho.Pronto = $true
    LancarNoMotor 'ExecutarPedido'
    return $true
}
function EncerrarPedido {
    if ($null -eq $trabalho.Motor) { return }
    try { [void]$trabalho.Motor.EndInvoke($trabalho.Andamento) } catch { EscreverCaixa ('Erro interno: ' + $_.Exception.Message) 'Red' }
    try {
        foreach ($e in @($trabalho.Motor.Streams.Error)) {
            if ($null -eq $e) { continue }
            [System.IO.File]::AppendAllText((Join-Path $pasta 'erros-internos.txt'), ((Get-Date).ToString('s') + ' ' + [string]$e + ' | ' + [string]$e.InvocationInfo.PositionMessage + [Environment]::NewLine), [System.Text.Encoding]::UTF8)
        }
    } catch { }
    $trabalho.Motor.Dispose()
    $trabalho.Motor = $null
    $trabalho.Andamento = $null
}
function FecharMotor {
    try { if ($null -ne $trabalho.Espaco) { $trabalho.Espaco.Close(); $trabalho.Espaco.Dispose() } } catch { }
}
function CorDaJanela([string]$nome) {
    switch ($nome) {
        'fundo' { return [System.Drawing.Color]::FromArgb(32, 34, 37) }
        'fundo2' { return [System.Drawing.Color]::FromArgb(24, 25, 28) }
        'claro' { return [System.Drawing.Color]::Gainsboro }
        'azul' { return [System.Drawing.Color]::FromArgb(53, 120, 189) }
        'verde' { return [System.Drawing.Color]::FromArgb(46, 125, 80) }
        'vermelho' { return [System.Drawing.Color]::FromArgb(150, 55, 55) }
        'cinza' { return [System.Drawing.Color]::FromArgb(70, 73, 78) }
        'apagado' { return [System.Drawing.Color]::FromArgb(48, 50, 54) }
        default { return [System.Drawing.Color]::Silver }
    }
}
function EscreverCaixa([string]$texto, [string]$corNome) {
    if ($null -eq $gui.Caixa) { return }
    try {
        $mapa = @{ 'Green' = 'LightGreen'; 'DarkGreen' = 'MediumSeaGreen'; 'Red' = 'Tomato'; 'Yellow' = 'Gold'; 'DarkYellow' = 'Goldenrod'; 'Cyan' = 'Aqua'; 'DarkCyan' = 'MediumTurquoise'; 'Gray' = 'Gainsboro'; 'DarkGray' = 'Gray'; 'White' = 'White'; 'Magenta' = 'Violet' }
        $nome = $mapa[$corNome]
        if (-not $nome) { $nome = 'Gainsboro' }
        $caixa = $gui.Caixa
        $caixa.SelectionStart = $caixa.TextLength
        $caixa.SelectionLength = 0
        $caixa.SelectionColor = [System.Drawing.Color]::FromName($nome)
        $caixa.AppendText($texto + [Environment]::NewLine)
        $caixa.SelectionStart = $caixa.TextLength
        $caixa.ScrollToCaret()
    } catch { }
}
function NovoBotao([string]$texto, [string]$cor, [int]$largura, [int]$altura) {
    $b = New-Object System.Windows.Forms.Button
    $b.Text = $texto
    if ($largura -gt 0) { $b.AutoSize = $false; $b.Size = New-Object System.Drawing.Size($largura, $altura) }
    else { $b.AutoSize = $true; $b.Height = $altura; $b.Padding = New-Object System.Windows.Forms.Padding(8, 2, 8, 2) }
    $b.Margin = New-Object System.Windows.Forms.Padding(3, 3, 5, 3)
    $b.FlatStyle = 'Flat'
    $b.ForeColor = [System.Drawing.Color]::White
    $b.BackColor = CorDaJanela $cor
    $b.FlatAppearance.BorderSize = 0
    $b.UseVisualStyleBackColor = $false
    $b.Cursor = [System.Windows.Forms.Cursors]::Hand
    return $b
}
function NovoRotulo([string]$texto, [string]$cor, [single]$tamanho, [bool]$negrito) {
    $r = New-Object System.Windows.Forms.Label
    $r.Text = $texto
    $estilo = [System.Drawing.FontStyle]::Regular
    if ($negrito) { $estilo = [System.Drawing.FontStyle]::Bold }
    $r.Font = New-Object System.Drawing.Font('Segoe UI', $tamanho, $estilo)
    $r.ForeColor = CorDaJanela $cor
    $r.AutoSize = $true
    return $r
}
function NovaTabela([int]$linhas) {
    $t = New-Object System.Windows.Forms.TableLayoutPanel
    $t.Dock = 'Fill'
    $t.ColumnCount = 1
    $t.RowCount = $linhas
    [void]$t.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 100)))
    return $t
}
function NovaLinhaTabela($tabela, [string]$tipo, [int]$valor) {
    [void]$tabela.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::$tipo, $valor)))
}
function NovaCaixaTexto {
    $log = New-Object System.Windows.Forms.RichTextBox
    $log.Dock = 'Fill'
    $log.ReadOnly = $true
    $log.BackColor = CorDaJanela 'fundo2'
    $log.ForeColor = CorDaJanela 'claro'
    $log.Font = New-Object System.Drawing.Font('Consolas', 9)
    $log.BorderStyle = 'FixedSingle'
    $log.DetectUrls = $false
    $log.WordWrap = $false
    $log.HideSelection = $false
    $log.ScrollBars = 'Both'
    return $log
}
function SuavizarLista($lista) {
    try {
        $propriedade = $lista.GetType().GetProperty('DoubleBuffered', [System.Reflection.BindingFlags]'NonPublic, Instance')
        $propriedade.SetValue($lista, $true, $null)
    } catch { }
}
function NovaLista {
    $lista = New-Object System.Windows.Forms.ListView
    $lista.Dock = 'Fill'
    $lista.View = 'Details'
    $lista.FullRowSelect = $true
    $lista.MultiSelect = $false
    $lista.HideSelection = $false
    $lista.HeaderStyle = 'None'
    $lista.BackColor = CorDaJanela 'fundo2'
    $lista.ForeColor = CorDaJanela 'claro'
    $lista.BorderStyle = 'FixedSingle'
    $altura = New-Object System.Windows.Forms.ImageList
    $altura.ImageSize = New-Object System.Drawing.Size(1, 21)
    $lista.SmallImageList = $altura
    SuavizarLista $lista
    return $lista
}
function ReiniciarPC {
    $codigo = -1
    try { & shutdown.exe /r /t 15 2>&1 | Out-Null; $codigo = $LASTEXITCODE } catch { }
    if ($codigo -eq 0) { EscreverCaixa 'Reiniciando em 15 segundos. Para cancelar, aperte Windows + R, digite shutdown /a e dê Enter.' 'Yellow' }
    else { EscreverCaixa ('Não consegui agendar o reinício (código ' + $codigo + '). Reinicie pelo menu Iniciar.') 'Red' }
}
function PrepararJanelas {
    try {
        Add-Type -AssemblyName System.Windows.Forms -ErrorAction Stop
        Add-Type -AssemblyName System.Drawing -ErrorAction Stop
    } catch { return $false }
    try { [System.Windows.Forms.Application]::EnableVisualStyles() } catch { }
    return $true
}
function UnicoAberto {
    $novo = $false
    $gui.Trava = New-Object System.Threading.Mutex($true, 'Global\OtimizacaoGonello', [ref]$novo)
    return $novo
}
$painel = @{ Aba = ''; Listas = @{}; BotoesAba = @{}; Linhas = @{}; Estados = @{}; Escolhidos = @{}; Acao = ''; Montando = $false }
function RotuloDoEstado($item, [string]$estado, [bool]$escolhido) {
    $desligado = 'DESATIVADO'
    $ligado = 'ATIVO'
    if ($item.Estilo -eq 'ajuste') { $desligado = 'OTIMIZADO'; $ligado = 'PADRÃO' }
    if ($item.Estilo -eq 'app') { $desligado = 'REMOVIDO'; $ligado = 'INSTALADO' }
    switch ($estado) {
        'desligado' { return [pscustomobject]@{ Texto = $desligado; Cor = [System.Drawing.Color]::Gold } }
        'solto' { return [pscustomobject]@{ Texto = 'SEM TRAVA'; Cor = [System.Drawing.Color]::Goldenrod } }
        'ligado' {
            if ($escolhido) { return [pscustomobject]@{ Texto = $ligado + ' (mantido)'; Cor = [System.Drawing.Color]::LightGreen } }
            return [pscustomobject]@{ Texto = $ligado; Cor = [System.Drawing.Color]::LightGreen }
        }
        'parcial' { return [pscustomobject]@{ Texto = 'EM PARTE'; Cor = [System.Drawing.Color]::Violet } }
        'naoexiste' { return [pscustomobject]@{ Texto = 'NÃO EXISTE'; Cor = [System.Drawing.Color]::Gray } }
        'erro' { return [pscustomobject]@{ Texto = 'NÃO LIDO'; Cor = [System.Drawing.Color]::Tomato } }
        default { return [pscustomobject]@{ Texto = 'lendo...'; Cor = [System.Drawing.Color]::Gray } }
    }
}
function AbaPorId([string]$id) {
    foreach ($a in $abas) { if ($a.Id -eq $id) { return $a } }
    return $null
}
function ContarAba {
    $desligados = 0
    $ligados = 0
    $total = 0
    foreach ($item in $itens) {
        if ($item.Aba -ne $painel.Aba) { continue }
        $total++
        $e = [string]$painel.Estados[$item.Uid]
        if ($e -eq 'desligado' -or $e -eq 'solto') { $desligados++ }
        elseif ($e -eq 'ligado' -or $e -eq 'parcial') { $ligados++ }
    }
    $a = AbaPorId $painel.Aba
    $txtDesligados = [string]$a.Desligados
    $txtLigados = [string]$a.Ligados
    if ($desligados -eq 1) { $txtDesligados = $txtDesligados -replace 's$', '' }
    if ($ligados -eq 1) { $txtLigados = $txtLigados -replace 's$', '' }
    $gui.Contagem.Text = [string]$total + ' opções: ' + $desligados + ' ' + $txtDesligados + ', ' + $ligados + ' ' + $txtLigados
}
function MarcadosDaAba {
    $lista = $painel.Listas[$painel.Aba]
    $r = New-Object System.Collections.ArrayList
    foreach ($linha in $lista.CheckedItems) { [void]$r.Add([string]$linha.Tag) }
    return @($r)
}
function AtualizarBotoes {
    if (-not $painel.Aba -or $null -eq $gui.BtDesligar) { return }
    $a = AbaPorId $painel.Aba
    $n = @(MarcadosDaAba).Count
    $gui.BtDesligar.Text = $a.BotaoDesligar + ' (' + $n + ')'
    $gui.BtReligar.Text = $a.BotaoReligar + ' (' + $n + ')'
}
function MostrarAba([string]$id) {
    if ($painel.Aba) {
        $painel.Listas[$painel.Aba].Visible = $false
        $painel.BotoesAba[$painel.Aba].BackColor = CorDaJanela 'apagado'
    }
    $painel.Aba = $id
    $painel.Listas[$id].Visible = $true
    $painel.BotoesAba[$id].BackColor = CorDaJanela 'azul'
    $a = AbaPorId $id
    $gui.Descricao.Text = $a.Descricao
    ContarAba
    AtualizarBotoes
    AjustarColunas $painel.Listas[$id]
}
function MostrarDescricao($lista) {
    if ($lista.SelectedItems.Count -eq 0) { return }
    $item = $porUid[[string]$lista.SelectedItems[0].Tag]
    $gui.Descricao.Text = $item.Nome + ': ' + $item.Dica
}
function AjustarColunas($lista) {
    try {
        $resto = $lista.ClientSize.Width - $lista.Columns[0].Width - $lista.Columns[1].Width - 4
        $lista.Columns[2].Width = [Math]::Max(200, $resto)
    } catch { }
}
function PintarLinha([string]$uid) {
    $linha = $painel.Linhas[$uid]
    if ($null -eq $linha) { return }
    $r = RotuloDoEstado $porUid[$uid] ([string]$painel.Estados[$uid]) ([bool]$painel.Escolhidos[$uid])
    $linha.SubItems[1].Text = $r.Texto
    $linha.SubItems[1].ForeColor = $r.Cor
}
function Ocupar([bool]$sim, [string]$texto) {
    $gui.Ocupado = $sim
    foreach ($b in $gui.Botoes) { $b.Enabled = -not $sim }
    $gui.Situacao.Text = $texto
    if ($sim) { $gui.Feitos = 0; $gui.Barra.Value = 0; $gui.Barra.Visible = $true } else { $gui.Barra.Visible = $false }
}
function PedirAoMotor($pedido, [string]$texto, [int]$total) {
    $gui.Total = [Math]::Max(1, $total)
    $gui.Barra.Maximum = $gui.Total
    $painel.Acao = [string]$pedido.Acao
    $gui.Ultimo = ''
    Ocupar $true $texto
    IniciarPedido $pedido
    $gui.Relogio.Start()
}
function TerminarPedido([bool]$reiniciar) {
    $gui.Relogio.Stop()
    EncerrarPedido
    $texto = 'Pronto.'
    if ($gui.Ultimo) { $texto = $gui.Ultimo }
    Ocupar $false $texto
    ContarAba
    if ($painel.Acao -eq 'ler') { return }
    $lista = $painel.Listas[$painel.Aba]
    foreach ($linha in @($lista.CheckedItems)) { $linha.Checked = $false }
    AtualizarBotoes
    if ($reiniciar) { $gui.Reiniciar = $true; $gui.Situacao.Text = $texto + ' Reinicie o PC quando terminar.' }
    try { $gui.Caixa.ScrollToCaret() } catch { }
}
function AtenderFilaPainel {
    if (EsperandoCarga) { return }
    $mensagem = $null
    $n = 0
    while ($n -lt 80 -and $ponteJanela.Fila.TryDequeue([ref]$mensagem)) {
        $n++
        switch ([string]$mensagem.T) {
            'log' { EscreverCaixa ([string]$mensagem.Texto) ([string]$mensagem.Cor) }
            'item' { $painel.Estados[[string]$mensagem.Uid] = [string]$mensagem.Estado; $painel.Escolhidos[[string]$mensagem.Uid] = [bool]$mensagem.Escolhido; PintarLinha ([string]$mensagem.Uid) }
            'avanco' { $gui.Feitos = [Math]::Min($gui.Total, $gui.Feitos + 1); try { $gui.Barra.Value = $gui.Feitos } catch { } }
            'resumo' { $gui.Ultimo = [string]$mensagem.Texto }
            'fim' { TerminarPedido ([bool]$mensagem.Reiniciar); return }
        }
    }
    if ($n -eq 0 -and $null -ne $trabalho.Andamento -and $trabalho.Andamento.IsCompleted) {
        EscreverCaixa 'O trabalho parou antes da hora. Clique em Atualizar para ler tudo de novo.' 'Red'
        TerminarPedido $false
    }
}
function PedirMarcados([string]$acao) {
    if ($gui.Ocupado) { return }
    $uids = @(MarcadosDaAba)
    if ($uids.Count -eq 0) {
        [void][System.Windows.Forms.MessageBox]::Show('Marque ao menos uma opção na lista (clique no quadradinho).', 'Nada marcado', 'OK', 'Information')
        return
    }
    $a = AbaPorId $painel.Aba
    $verbo = $a.VerboDesligar
    if ($acao -eq 'religar') { $verbo = $a.VerboReligar }
    $texto = $verbo + ' ' + (Quantas $uids.Count) + ' da aba ' + $a.Nome + '?'
    foreach ($u in $uids) {
        $item = $porUid[$u]
        if ($acao -eq 'desligar' -and $item.Aviso) { $texto = $texto + [Environment]::NewLine + [Environment]::NewLine + $item.Nome + ': ' + $item.Aviso }
    }
    if ($acao -eq 'religar' -and $a.Id -eq 'apps') { $texto = $texto + [Environment]::NewLine + [Environment]::NewLine + 'Os aplicativos são baixados da Microsoft Store. Precisa de internet e pode demorar.' }
    $r = [System.Windows.Forms.MessageBox]::Show($texto, 'Confirmar', 'YesNo', 'Question')
    if ($r -ne 'Yes') { return }
    PedirAoMotor @{ Acao = $acao; Itens = $uids } 'Trabalhando...' $uids.Count
}
function PedirReverter {
    if ($gui.Ocupado) { return }
    $texto = 'Isto desfaz tudo e devolve o Windows ao que era antes.' + [Environment]::NewLine + [Environment]::NewLine + 'Quer reinstalar também os aplicativos removidos? Eles vêm da Microsoft Store e podem demorar.' + [Environment]::NewLine + [Environment]::NewLine + 'Sim = desfaz tudo e reinstala os aplicativos' + [Environment]::NewLine + 'Não = desfaz tudo, menos os aplicativos' + [Environment]::NewLine + 'Cancelar = não faz nada'
    $r = [System.Windows.Forms.MessageBox]::Show($texto, 'Reverter tudo', 'YesNoCancel', 'Warning', 'Button3')
    if ($r -ne 'Yes' -and $r -ne 'No') { return }
    PedirAoMotor @{ Acao = 'reverter'; Apps = ($r -eq 'Yes') } 'Revertendo tudo...' $itens.Count
}
function AbrirJanelaPainel {
    $form = New-Object System.Windows.Forms.Form
    $form.Text = 'Painel do Windows'
    $form.StartPosition = 'CenterScreen'
    $form.ClientSize = New-Object System.Drawing.Size(1120, 700)
    $form.MinimumSize = New-Object System.Drawing.Size(900, 600)
    $form.BackColor = CorDaJanela 'fundo'
    $form.ForeColor = CorDaJanela 'claro'
    $form.Font = New-Object System.Drawing.Font('Segoe UI', 9.5)
    $raiz = NovaTabela 6
    $raiz.Padding = New-Object System.Windows.Forms.Padding(12, 8, 12, 10)
    NovaLinhaTabela $raiz 'Absolute' 62
    NovaLinhaTabela $raiz 'Absolute' 80
    NovaLinhaTabela $raiz 'Percent' 100
    NovaLinhaTabela $raiz 'Absolute' 44
    NovaLinhaTabela $raiz 'Absolute' 48
    NovaLinhaTabela $raiz 'Absolute' 126
    [void]$form.Controls.Add($raiz)

    $topo = New-Object System.Windows.Forms.Panel
    $topo.Dock = 'Fill'
    $titulo = NovoRotulo 'Painel do Windows' 'claro' 15 $true
    $titulo.Location = New-Object System.Drawing.Point(0, 0)
    [void]$topo.Controls.Add($titulo)
    $sub = NovoRotulo ($nomeWindows + ' (build ' + $build + '). Marque o que quiser e escolha desativar ou reativar. MANTIDO é o que você reativou: o arquivo 1 não mexe nele.') 'prata' 9.5 $false
    $sub.Location = New-Object System.Drawing.Point(2, 34)
    [void]$topo.Controls.Add($sub)
    $btReverter = NovoBotao 'REVERTER TUDO' 'vermelho' 150 34
    $btReverter.Anchor = 'Top, Right'
    $btReverter.Location = New-Object System.Drawing.Point(($topo.Width - 154), 6)
    [void]$topo.Controls.Add($btReverter)
    [void]$raiz.Controls.Add($topo, 0, 0)

    $faixa = New-Object System.Windows.Forms.FlowLayoutPanel
    $faixa.Dock = 'Fill'
    $faixa.WrapContents = $true
    $faixa.Margin = New-Object System.Windows.Forms.Padding(0)
    $area = New-Object System.Windows.Forms.Panel
    $area.Dock = 'Fill'
    $area.Margin = New-Object System.Windows.Forms.Padding(2)
    foreach ($a in $abas) {
        $bt = NovoBotao $a.Nome 'apagado' 0 32
        $bt.Margin = New-Object System.Windows.Forms.Padding(2, 2, 3, 3)
        $bt.Padding = New-Object System.Windows.Forms.Padding(5, 1, 5, 1)
        $bt.Tag = $a.Id
        $bt.Add_Click({ MostrarAba ([string]$this.Tag) })
        [void]$faixa.Controls.Add($bt)
        $painel.BotoesAba[$a.Id] = $bt
        $lista = NovaLista
        $lista.CheckBoxes = $true
        $lista.Visible = $false
        [void]$lista.Columns.Add('Opção', 360)
        [void]$lista.Columns.Add('Situação', 160)
        [void]$lista.Columns.Add('O que é', 560)
        foreach ($item in $itens) {
            if ($item.Aba -ne $a.Id) { continue }
            $linha = New-Object System.Windows.Forms.ListViewItem([string]$item.Nome)
            [void]$linha.SubItems.Add('lendo...')
            [void]$linha.SubItems.Add([string]$item.Dica)
            $linha.UseItemStyleForSubItems = $false
            $linha.ForeColor = [System.Drawing.Color]::Gainsboro
            $linha.SubItems[1].ForeColor = [System.Drawing.Color]::Gray
            $linha.SubItems[2].ForeColor = [System.Drawing.Color]::Silver
            $linha.Tag = [string]$item.Uid
            [void]$lista.Items.Add($linha)
            $painel.Linhas[$item.Uid] = $linha
        }
        $lista.Add_ItemChecked({ if (-not $painel.Montando) { AtualizarBotoes } })
        $lista.Add_SelectedIndexChanged({ MostrarDescricao $this })
        $lista.Add_Resize({ AjustarColunas $this })
        [void]$area.Controls.Add($lista)
        $painel.Listas[$a.Id] = $lista
    }
    [void]$raiz.Controls.Add($faixa, 0, 1)
    [void]$raiz.Controls.Add($area, 0, 2)

    $descricao = NovoRotulo '' 'claro' 9.5 $false
    $descricao.AutoSize = $false
    $descricao.Dock = 'Fill'
    $descricao.TextAlign = 'MiddleLeft'
    [void]$raiz.Controls.Add($descricao, 0, 3)

    $barraBotoes = New-Object System.Windows.Forms.FlowLayoutPanel
    $barraBotoes.Dock = 'Fill'
    $barraBotoes.WrapContents = $false
    $barraBotoes.Margin = New-Object System.Windows.Forms.Padding(0)
    $btDesligar = NovoBotao 'Desativar marcados' 'azul' 210 36
    $btReligar = NovoBotao 'Reativar marcados' 'verde' 210 36
    $btMarcar = NovoBotao 'Marcar todos' 'cinza' 110 36
    $btLimpar = NovoBotao 'Limpar' 'cinza' 80 36
    $btAtualizar = NovoBotao 'Atualizar' 'cinza' 90 36
    $contagem = NovoRotulo '' 'prata' 9.5 $false
    $contagem.Margin = New-Object System.Windows.Forms.Padding(8, 12, 0, 0)
    foreach ($c in @($btDesligar, $btReligar, $btMarcar, $btLimpar, $btAtualizar, $contagem)) { [void]$barraBotoes.Controls.Add($c) }
    [void]$raiz.Controls.Add($barraBotoes, 0, 4)

    $fundoLog = NovaTabela 2
    NovaLinhaTabela $fundoLog 'Absolute' 24
    NovaLinhaTabela $fundoLog 'Percent' 100
    $fundoLog.Margin = New-Object System.Windows.Forms.Padding(0)
    $linhaSituacao = New-Object System.Windows.Forms.Panel
    $linhaSituacao.Dock = 'Fill'
    $linhaSituacao.Margin = New-Object System.Windows.Forms.Padding(0)
    $situacao = NovoRotulo '' 'claro' 9.5 $true
    $situacao.Location = New-Object System.Drawing.Point(2, 2)
    $barra = New-Object System.Windows.Forms.ProgressBar
    $barra.Anchor = 'Top, Right'
    $barra.Size = New-Object System.Drawing.Size(260, 14)
    $barra.Location = New-Object System.Drawing.Point(($linhaSituacao.Width - 264), 5)
    $barra.Style = 'Continuous'
    [void]$linhaSituacao.Controls.Add($situacao)
    [void]$linhaSituacao.Controls.Add($barra)
    [void]$fundoLog.Controls.Add($linhaSituacao, 0, 0)
    $log = NovaCaixaTexto
    $log.Margin = New-Object System.Windows.Forms.Padding(2)
    [void]$fundoLog.Controls.Add($log, 0, 1)
    [void]$raiz.Controls.Add($fundoLog, 0, 5)

    $gui.Form = $form
    $gui.Caixa = $log
    $gui.Descricao = $descricao
    $gui.Contagem = $contagem
    $gui.Situacao = $situacao
    $gui.Barra = $barra
    $gui.BtDesligar = $btDesligar
    $gui.BtReligar = $btReligar
    $gui.Botoes = @($btDesligar, $btReligar, $btMarcar, $btLimpar, $btAtualizar, $btReverter)
    $relogio = New-Object System.Windows.Forms.Timer
    $relogio.Interval = 60
    $relogio.Add_Tick({ AtenderFilaPainel })
    $gui.Relogio = $relogio
    $btDesligar.Add_Click({ PedirMarcados 'desligar' })
    $btReligar.Add_Click({ PedirMarcados 'religar' })
    $btReverter.Add_Click({ PedirReverter })
    $btMarcar.Add_Click({
        $painel.Montando = $true
        foreach ($linha in $painel.Listas[$painel.Aba].Items) { if ([string]$painel.Estados[[string]$linha.Tag] -ne 'naoexiste') { $linha.Checked = $true } }
        $painel.Montando = $false
        AtualizarBotoes
    })
    $btLimpar.Add_Click({
        $painel.Montando = $true
        foreach ($linha in $painel.Listas[$painel.Aba].Items) { $linha.Checked = $false }
        $painel.Montando = $false
        AtualizarBotoes
    })
    $btAtualizar.Add_Click({ if (-not $gui.Ocupado) { PedirAoMotor @{ Acao = 'ler' } 'Lendo como o Windows está agora...' $itens.Count } })
    $form.Add_FormClosing({
        param($remetente, $evento)
        if ($gui.Ocupado -and $painel.Acao -ne 'ler') {
            [void][System.Windows.Forms.MessageBox]::Show('Espere terminar antes de fechar.', 'Aguarde', 'OK', 'Information')
            $evento.Cancel = $true
            return
        }
        if ($gui.Reiniciar) {
            $gui.Reiniciar = $false
            $r = [System.Windows.Forms.MessageBox]::Show('Parte das mudanças só vale depois de reiniciar. Reiniciar agora? Salve o que estiver aberto antes.', 'Reiniciar', 'YesNo', 'Question', 'Button2')
            if ($r -eq 'Yes') { ReiniciarPC }
        }
    })
    $form.Add_Shown({
        $gui.Form.Activate()
        MostrarAba ([string]$abas[0].Id)
        AbrirMotor
        PedirAoMotor @{ Acao = 'ler' } 'Lendo como o Windows está agora...' $itens.Count
    })
    [void]$form.ShowDialog()
    FecharMotor
}
if ($null -ne $ponte) { return }
if (PrepararJanelas) {
    if (UnicoAberto) {
        $ponteJanela = CriarPonte
        AbrirJanelaPainel
    } else { [void][System.Windows.Forms.MessageBox]::Show('Já existe uma janela deste programa aberta. Feche-a antes de abrir outra.', 'Já está aberto', 'OK', 'Information') }
} else {
    Write-Host '  Este Windows não abriu a janela do painel. Atualize o Windows ou o .NET Framework e tente de novo.' -ForegroundColor Red
    [void](Read-Host '  Pressione Enter para fechar')
}
