@echo off
chcp 65001 >nul
title 2 - Desfazer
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
$esteArquivo = 'desfazer'
$pasta = 'C:\backup-jogos'
$carimbo = Get-Date -Format 'yyyyMMdd-HHmmss'
$estadoRun = @{ Log = $null; Reiniciar = $false }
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
function Aviso([string]$texto, [string]$cor) {
    if (-not $cor) { $cor = 'Gray' }
    Gravar ('  ' + $texto)
    Tela $texto $cor
}
function Titulo([string]$texto) {
    Gravar ''
    Gravar ('== ' + $texto + ' ==')
    Tela '' 'Gray'
    Tela ('=== ' + $texto + ' ===') 'Cyan'
}
function Detalhe([string]$texto) {
    Gravar ('        - ' + $texto)
    Tela ('        - ' + $texto) 'DarkGray'
}
function Quantas([int]$n) {
    if ($n -eq 1) { return '1 opção' }
    return ([string]$n + ' opções')
}
function Flexao([int]$n, [string]$um, [string]$varios) {
    if ($n -eq 1) { return $um }
    return $varios
}
function Resposta([string]$codigo, [string]$texto) {
    return [pscustomobject]@{ Codigo = $codigo; Texto = $texto }
}
function ResumirRespostas($lista) {
    $codigos = @($lista | ForEach-Object { [string]$_.Codigo })
    foreach ($c in @('falha', 'pulou', 'ok', 'ja')) { if ($codigos -contains $c) { return $c } }
    return 'naoexiste'
}
$souAdmin = (New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $souAdmin) {
    Write-Host ''
    Write-Host '  Este programa precisa de permissão de administrador. Abra de novo e clique em Sim quando o Windows perguntar.' -ForegroundColor Red
    Write-Host '  Nada foi alterado.' -ForegroundColor Red
    [void](Read-Host '  Pressione Enter para fechar')
    return
}
try { New-Item -ItemType Directory -Force -Path $pasta -ErrorAction Stop | Out-Null } catch {
    Write-Host ('  Não consegui criar ' + $pasta + ': ' + $_.Exception.Message + '. Nada foi alterado.') -ForegroundColor Red
    [void](Read-Host '  Pressione Enter para fechar')
    return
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
$outraConta = ''
try {
    $tela = Get-CimInstance -ClassName Win32_Process -Filter "Name='explorer.exe'" -ErrorAction Stop | Select-Object -First 1
    if ($null -ne $tela) {
        $donoTela = Invoke-CimMethod -InputObject $tela -MethodName GetOwner -ErrorAction Stop
        if ([string]$donoTela.User -and [string]$donoTela.User -ne $env:USERNAME) { $outraConta = [string]$donoTela.User }
    }
} catch { }
$itens = New-Object System.Collections.ArrayList
foreach ($itemFixo in @(
    [pscustomobject]@{ Uid = 'desempenho:sysmain'; Id = 'sysmain'; Aba = 'desempenho'; Tipo = 'sysmain'; Estilo = 'ajuste'; Nome = 'SysMain e compressão de memória'; Faco = 'Ligo o SysMain e a compressão de memória, e tiro a trava do 1-otimizar-tudo.bat.'; Porque = 'Foi o maior efeito do teste. Com 8 GB cheios, desligar o SysMain derrubou os quadros em 90%.'; Cuidado = 'Ele fica ligado mesmo se você desfizer tudo, porque é o padrão do Windows.'; Rec = $true; Win = 'Ambos'; RotuloSim = 'LIGADO'; RotuloNao = 'BLOQUEADO' },
    [pscustomobject]@{ Uid = 'desempenho:modojogo'; Id = 'modojogo'; Aba = 'desempenho'; Tipo = 'reg'; Estilo = 'ajuste'; Nome = 'Modo de Jogo do Windows'; Faco = 'Ligo o modo que dá preferência ao jogo aberto.'; Porque = 'Segura a instalação de drivers e os avisos de reinício durante a partida.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\GameBar'; Nome = 'AutoGameModeEnabled'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\GameBar'; Nome = 'AllowAutoGameMode'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'desempenho:gravacao'; Id = 'gravacao'; Aba = 'desempenho'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Gravação de jogos em segundo plano'; Faco = 'Desligo a gravação automática da Game Bar.'; Porque = 'Gravar o tempo todo ocupa a placa de vídeo e o disco.'; Cuidado = 'Win+Alt+G deixa de salvar clipes. O OBS não muda.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\System\GameConfigStore'; Nome = 'GameDVR_Enabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = 1; P10 = 1 }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR'; Nome = 'AppCaptureEnabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR'; Nome = 'HistoricalCaptureEnabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'desempenho:hags'; Id = 'hags'; Aba = 'desempenho'; Tipo = 'reg'; Estilo = 'ajuste'; Nome = 'Fila de quadros na placa de vídeo (HAGS)'; Faco = 'Deixo a placa de vídeo cuidar da própria fila de quadros.'; Porque = 'Nos testes publicados a diferença é pequena e muda de jogo para jogo.'; Cuidado = 'Se o OBS ou um jogo engasgar, desfaça este item.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; Nome = 'HwSchMode'; Tipo = 'DWord'; Valor = 2; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'desempenho:janela'; Id = 'janela'; Aba = 'desempenho'; Tipo = 'janela'; Estilo = 'ajuste'; Nome = 'Jogos em janela com menos atraso'; Faco = 'Ligo as otimizações para jogos em janela e a taxa de atualização variável.'; Porque = 'Segundo a Microsoft, jogos DirectX 10 e 11 em janela ou sem borda respondem mais rápido.'; Cuidado = 'Se um jogo antigo piscar, desfaça este item.'; Rec = $true; Win = 'Win11'; RotuloSim = ''; RotuloNao = '' },
    [pscustomobject]@{ Uid = 'desempenho:mmcss'; Id = 'mmcss'; Aba = 'desempenho'; Tipo = 'reg'; Estilo = 'ajuste'; Nome = 'Mais processador para o jogo'; Faco = 'Reservo 10% do processador para tarefas de fundo, em vez de 20%.'; Porque = 'No Windows 10, um programa registrado no MMCSS ganhou 13% de quadros com o processador cheio. No Windows 11 não muda nada.'; Cuidado = ''; Rec = $true; Win = 'Win10'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'; Nome = 'SystemResponsiveness'; Tipo = 'DWord'; Valor = 10; Win = 'Ambos'; P11 = 20; P10 = 20 }) },
    [pscustomobject]@{ Uid = 'desempenho:energia'; Id = 'energia'; Aba = 'desempenho'; Tipo = 'energia'; Estilo = 'ajuste'; Nome = 'Modo de energia: melhor desempenho'; Faco = 'Uso o plano Equilibrado com o modo Melhor desempenho na tomada.'; Porque = 'O processador sobe de velocidade mais rápido. O plano Desempenho Máximo não mostrou ganho em nenhum teste que achei.'; Cuidado = 'Quem manda na potência do LOQ é Fn+Q: deixe a luz do botão vermelha para jogar.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = '' },
    [pscustomobject]@{ Uid = 'desempenho:plano_maximo'; Id = 'plano_maximo'; Aba = 'desempenho'; Tipo = 'planomaximo'; Estilo = 'ajuste'; Nome = 'Plano de energia Desempenho Máximo'; Faco = 'Ligo o plano Desempenho Máximo, como o arquivo antigo fazia.'; Porque = 'Não achei teste que mostrasse ganho sobre o item de cima.'; Cuidado = 'Gasta mais energia com o PC parado. O 1-aplicar.bat volta para o item de cima.'; Rec = $false; Win = 'Ambos'; RotuloSim = 'LIGADO'; RotuloNao = 'DESLIGADO' },
    [pscustomobject]@{ Uid = 'desempenho:mouse'; Id = 'mouse'; Aba = 'desempenho'; Tipo = 'reg'; Estilo = 'ajuste'; Nome = 'Mouse sem aceleração'; Faco = 'Desligo a opção Aprimorar precisão do ponteiro.'; Porque = 'O cursor anda sempre a mesma distância para o mesmo movimento, e a mira fica previsível.'; Cuidado = 'Leva alguns dias para acostumar.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\Control Panel\Mouse'; Nome = 'MouseSpeed'; Tipo = 'String'; Valor = '0'; Win = 'Ambos'; P11 = '1'; P10 = '1' }, [pscustomobject]@{ Caminho = 'HKCU:\Control Panel\Mouse'; Nome = 'MouseThreshold1'; Tipo = 'String'; Valor = '0'; Win = 'Ambos'; P11 = '6'; P10 = '6' }, [pscustomobject]@{ Caminho = 'HKCU:\Control Panel\Mouse'; Nome = 'MouseThreshold2'; Tipo = 'String'; Valor = '0'; Win = 'Ambos'; P11 = '10'; P10 = '10' }) },
    [pscustomobject]@{ Uid = 'desempenho:visual'; Id = 'visual'; Aba = 'desempenho'; Tipo = 'reg'; Estilo = 'ajuste'; Nome = 'Efeitos visuais leves'; Faco = 'Desligo a transparência e as animações das janelas e da barra.'; Porque = 'Menus e janelas abrem na hora. Não muda os quadros em tela cheia.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Nome = 'EnableTransparency'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = 1; P10 = 1 }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Nome = 'TaskbarAnimations'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = 1; P10 = 1 }, [pscustomobject]@{ Caminho = 'HKCU:\Control Panel\Desktop\WindowMetrics'; Nome = 'MinAnimate'; Tipo = 'String'; Valor = '0'; Win = 'Ambos'; P11 = '1'; P10 = '1' }, [pscustomobject]@{ Caminho = 'HKCU:\Control Panel\Desktop'; Nome = 'MenuShowDelay'; Tipo = 'String'; Valor = '100'; Win = 'Ambos'; P11 = '400'; P10 = '400' }, [pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Nome = 'TurnOffSPIAnimations'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects'; Nome = 'VisualFXSetting'; Tipo = 'DWord'; Valor = 3; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\DWM'; Nome = 'EnableAeroPeek'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = 1; P10 = 1 }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Nome = 'ListviewAlphaSelect'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = 1; P10 = 1 }) },
    [pscustomobject]@{ Uid = 'desempenho:rapida'; Id = 'rapida'; Aba = 'desempenho'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Inicialização Rápida'; Faco = 'Desligo, para o PC ligar sempre do zero.'; Porque = 'Erro de driver e memória presa não passam de um dia para o outro.'; Cuidado = 'O PC liga alguns segundos mais devagar.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power'; Nome = 'HiberbootEnabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = 1; P10 = 1 }) },
    [pscustomobject]@{ Uid = 'desempenho:hibernacao'; Id = 'hibernacao'; Aba = 'desempenho'; Tipo = 'hibernacao'; Estilo = 'desliga'; Nome = 'Hibernação'; Faco = 'Desligo e apago o arquivo hiberfil.sys.'; Porque = 'Libera de 3 a 8 GB do SSD. Suspender continua funcionando.'; Cuidado = 'Se a bateria acabar com o PC suspenso, o que estava aberto se perde.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = '' },
    [pscustomobject]@{ Uid = 'desempenho:espera'; Id = 'espera'; Aba = 'desempenho'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Internet ligada com o notebook dormindo'; Faco = 'Corto a rede enquanto o notebook está suspenso.'; Porque = 'Sem isto ele continua conectado e gastando bateria com a tampa fechada.'; Cuidado = 'Downloads só andam com o PC acordado.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Power\PowerSettings\f15576e8-98b7-4186-b944-eafa664402d9'; Nome = 'ACSettingIndex'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Power\PowerSettings\f15576e8-98b7-4186-b944-eafa664402d9'; Nome = 'DCSettingIndex'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'desempenho:rede'; Id = 'rede'; Aba = 'desempenho'; Tipo = 'reg'; Estilo = 'ajuste'; Nome = 'Freio da internet enquanto toca som'; Faco = 'Tiro o limite de rede que vale quando há áudio tocando.'; Porque = 'No teste, o teto do download dobrou. A média não melhorou de forma comprovada.'; Cuidado = 'Se o som estalar durante um download, desfaça este item.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'; Nome = 'NetworkThrottlingIndex'; Tipo = 'DWord'; Valor = 4294967295; Win = 'Ambos'; P11 = 10; P10 = 10 }) },
    [pscustomobject]@{ Uid = 'desempenho:memoria'; Id = 'memoria'; Aba = 'desempenho'; Tipo = 'memoria'; Estilo = 'ajuste'; Nome = 'Memória virtual de 16 a 32 GB'; Faco = 'Reservo de 16 a 32 GB do SSD para quando a memória encher.'; Porque = 'Foi o que resolveu o jogo que fechava por falta de memória no seu notebook.'; Cuidado = 'Só faço com 34 GB livres no C: e até 16 GB de memória. Vale depois de reiniciar.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = '' },
    [pscustomobject]@{ Uid = 'desempenho:placa_rede'; Id = 'placa_rede'; Aba = 'desempenho'; Tipo = 'placarede'; Estilo = 'ajuste'; Nome = 'Placa de rede sem economia de energia'; Faco = 'O Windows não desliga mais a placa de Wi-Fi nem a de cabo para economizar energia.'; Porque = 'Evita queda e pico de ping em placa com esse defeito. Não medi ganho.'; Cuidado = 'Gasta um pouco mais de bateria.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = '' },
    [pscustomobject]@{ Uid = 'desempenho:trim'; Id = 'trim'; Aba = 'desempenho'; Tipo = 'trim'; Estilo = 'ajuste'; Nome = 'Otimização semanal do SSD (TRIM)'; Faco = 'Confiro se o TRIM e a otimização semanal estão ligados e ligo se algum programa desligou.'; Porque = 'Mantém o SSD rápido. O Windows já vem assim.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = '' },
    [pscustomobject]@{ Uid = 'desempenho:prioridade'; Id = 'prioridade'; Aba = 'desempenho'; Tipo = 'prioridade'; Estilo = 'ajuste'; Nome = 'Processador para o programa aberto'; Faco = 'Confiro se ninguém trocou para o modo de servidor e corrijo se trocou.'; Porque = 'No teste, o modo de servidor derrubou os quadros em 24%.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = '' },
    [pscustomobject]@{ Uid = 'desempenho:gravacao_total'; Id = 'gravacao_total'; Aba = 'desempenho'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Gravação da Game Bar por completo'; Faco = 'Desligo também a gravação manual da Game Bar.'; Porque = ''; Cuidado = 'Win+Alt+R deixa de gravar. O OBS não muda.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR'; Nome = 'AllowGameDVR'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'desempenho:login'; Id = 'login'; Aba = 'desempenho'; Tipo = 'reg'; Estilo = 'ajuste'; Nome = 'Programas sem espera ao ligar'; Faco = 'Os programas que abrem com o Windows não esperam alguns segundos.'; Porque = 'O tempo total não muda: só abre tudo junto.'; Cuidado = 'Se o PC ficar lento logo que liga, desfaça este item.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize'; Nome = 'StartupDelayInMSec'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'desempenho:ntfs'; Id = 'ntfs'; Aba = 'desempenho'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Data de último acesso aos arquivos'; Faco = 'O Windows não grava a data toda vez que um arquivo é lido.'; Porque = 'Um pouco menos de escrita no SSD. Não medi ganho.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem'; Nome = 'NtfsDisableLastAccessUpdate'; Tipo = 'DWord'; Valor = 2147483649; Win = 'Ambos'; P11 = 2147483650; P10 = 2147483650 }) },
    [pscustomobject]@{ Uid = 'fundo:widgets'; Id = 'widgets'; Aba = 'fundo'; Tipo = 'app'; Estilo = 'app'; Nome = 'Widgets'; Faco = 'Removo o painel de notícias e clima e os processos que ele mantém abertos.'; Porque = 'Foi o maior ganho de memória do Windows 11: 167 MB no teste, junto com os três itens seguintes.'; Cuidado = ''; Rec = $true; Win = 'Win11'; RotuloSim = ''; RotuloNao = ''; Libera = @('fundo:widgets_politica'); Pacotes = @('MicrosoftWindows.Client.WebExperience', 'Microsoft.WidgetsPlatformRuntime'); Loja = @([pscustomobject]@{ Pacote = 'MicrosoftWindows.Client.WebExperience'; Codigo = '9MSSGKG348SP'; Opcional = $false }, [pscustomobject]@{ Pacote = 'Microsoft.WidgetsPlatformRuntime'; Codigo = '9N3RK8ZV2ZR8'; Opcional = $true }); Processos = @('Widgets', 'WidgetService', 'WidgetBoard') },
    [pscustomobject]@{ Uid = 'fundo:busca_web'; Id = 'busca_web'; Aba = 'fundo'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Internet e propaganda na busca do Iniciar'; Faco = 'A busca mostra só programas, arquivos e configurações do seu PC.'; Porque = 'Ela deixa de enviar o que você digita e de carregar imagens e sugestões.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\Software\Policies\Microsoft\Windows\Explorer'; Nome = 'DisableSearchBoxSuggestions'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search'; Nome = 'BingSearchEnabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search'; Nome = 'CortanaConsent'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\SearchSettings'; Nome = 'IsDynamicSearchBoxEnabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Nome = 'DisableWebSearch'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Nome = 'ConnectedSearchUseWeb'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Nome = 'EnableDynamicContentInWSB'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Nome = 'AllowCloudSearch'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Nome = 'AllowSearchToUseLocation'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Nome = 'ConnectedSearchPrivacy'; Tipo = 'DWord'; Valor = 3; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'fundo:apps_fundo'; Id = 'apps_fundo'; Aba = 'fundo'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Aplicativos da Loja em segundo plano'; Faco = 'Aplicativo da Loja fechado fica fechado de verdade.'; Porque = 'Menos processos disputando memória com o jogo.'; Cuidado = 'WhatsApp da Loja só avisa com o aplicativo aberto.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsRunInBackground'; Tipo = 'DWord'; Valor = 2; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'fundo:busca_webview'; Id = 'busca_webview'; Aba = 'fundo'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Edge escondido dentro da busca'; Faco = 'A busca do Iniciar volta a usar a tela própria do Windows, sem o Edge por trás.'; Porque = 'Liberou mais 128 MB no teste e ligou o PC 1,2 segundo mais rápido.'; Cuidado = 'É uma chave interna, sem documentação da Microsoft. Se a busca abrir em branco, desfaça este item.'; Rec = $true; Win = 'Win11'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SYSTEM\CurrentControlSet\Control\FeatureManagement\Overrides\8\1694661260'; Nome = 'EnabledState'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'fundo:noticias'; Id = 'noticias'; Aba = 'fundo'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Notícias e interesses na barra'; Faco = 'Desligo o painel de notícias e clima da barra do Windows 10.'; Porque = 'Ele mantém processos do Edge abertos.'; Cuidado = ''; Rec = $true; Win = 'Win10'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Feeds'; Nome = 'EnableFeeds'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'fundo:widgets_politica'; Id = 'widgets_politica'; Aba = 'fundo'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Widgets impedidos de voltar'; Faco = 'Uma política do Windows impede o painel de notícias de voltar.'; Porque = 'Uma atualização pode reinstalar os Widgets. Assim eles não abrem.'; Cuidado = ''; Rec = $true; Win = 'Win11'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh'; Nome = 'AllowNewsAndInterests'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'propaganda:sugeridos'; Id = 'sugeridos'; Aba = 'propaganda'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Aplicativos instalados sozinhos'; Faco = 'O Windows para de instalar jogos e aplicativos patrocinados e de sugerir coisas.'; Porque = 'Evita download, instalação e aviso que você não pediu.'; Cuidado = 'Se o seu papel de parede troca sozinho (Destaques do Windows), ele para na imagem atual.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Nome = 'SilentInstalledAppsEnabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = 1; P10 = 1 }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Nome = 'PreInstalledAppsEnabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = 1; P10 = 1 }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Nome = 'OemPreInstalledAppsEnabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = 1; P10 = 1 }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Nome = 'SystemPaneSuggestionsEnabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = 1; P10 = 1 }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Nome = 'SoftLandingEnabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = 1; P10 = 1 }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Nome = 'SubscribedContent-310093Enabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Nome = 'SubscribedContent-338388Enabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = 1 }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Nome = 'SubscribedContent-338389Enabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = 1; P10 = 1 }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Nome = 'SubscribedContent-338393Enabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Nome = 'SubscribedContent-353694Enabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Nome = 'SubscribedContent-353696Enabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Nome = 'DisableWindowsConsumerFeatures'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Nome = 'DisableSoftLanding'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Policies\Microsoft\Windows\Explorer'; Nome = 'NoBalloonFeatureAdvertisements'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Nome = 'DisableCloudOptimizedContent'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Nome = 'DisableThirdPartySuggestions'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\WindowsInkWorkspace'; Nome = 'AllowSuggestedAppsInWindowsInkWorkspace'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'propaganda:bloqueio'; Id = 'bloqueio'; Aba = 'propaganda'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Dicas e curiosidades na tela de bloqueio'; Faco = 'A tela de bloqueio fica só com a imagem e o relógio.'; Porque = 'Tira textos e links de propaganda da entrada.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Nome = 'RotatingLockScreenOverlayEnabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = 1; P10 = 1 }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Nome = 'SubscribedContent-338387Enabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'propaganda:identidade'; Id = 'identidade'; Aba = 'propaganda'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Anúncios feitos para você'; Faco = 'Desligo o número que identifica você para anunciantes e as ofertas personalizadas.'; Porque = 'Privacidade.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo'; Nome = 'Enabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = 1; P10 = $null }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy'; Nome = 'TailoredExperiencesWithDiagnosticDataEnabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = 2; P10 = 2 }, [pscustomobject]@{ Caminho = 'HKCU:\Control Panel\International\User Profile'; Nome = 'HttpAcceptLanguageOptOut'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Nome = 'DisableTailoredExperiencesWithDiagnosticData'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo'; Nome = 'DisabledByGroupPolicy'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'propaganda:iniciar'; Id = 'iniciar'; Aba = 'propaganda'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Recomendações no menu Iniciar'; Faco = 'Tiro sugestões de aplicativos, sites e avisos de conta do menu Iniciar.'; Porque = 'O menu mostra só o que é seu.'; Cuidado = ''; Rec = $true; Win = 'Win11'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Nome = 'Start_IrisRecommendations'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Nome = 'Start_AccountNotifications'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Policies\Microsoft\Windows\CurrentVersion\AccountNotifications'; Nome = 'DisableAccountNotifications'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Nome = 'DisableConsumerAccountStateContent'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'propaganda:terminar'; Id = 'terminar'; Aba = 'propaganda'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Tela "Vamos terminar de configurar o PC"'; Faco = 'Desligo a tela cheia que pede conta, OneDrive e Microsoft 365.'; Porque = 'Ela aparece depois de atualizações, na hora de usar o PC.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement'; Nome = 'ScoobeSystemSettingEnabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'propaganda:nuvem'; Id = 'nuvem'; Aba = 'propaganda'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Propaganda do OneDrive no Explorador'; Faco = 'Desligo os anúncios de armazenamento na nuvem dentro das pastas.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Nome = 'ShowSyncProviderNotifications'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'propaganda:conta'; Id = 'conta'; Aba = 'propaganda'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Lembretes de conta nas Configurações'; Faco = 'Desligo os cartões que pedem conta Microsoft, backup e assinatura.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Win11'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\SystemSettings\AccountNotifications'; Nome = 'EnableAccountNotifications'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'propaganda:dicas'; Id = 'dicas'; Aba = 'propaganda'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Dicas e vídeos nas Configurações'; Faco = 'A tela de Configurações não carrega conteúdo da internet.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Nome = 'AllowOnlineTips'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'propaganda:ia'; Id = 'ia'; Aba = 'propaganda'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Botões de IA no Paint, no Bloco de Notas e na tela'; Faco = 'Escondo os botões de IA e impeço o Recall e o Click to Do.'; Porque = 'O Recall e o Click to Do exigem um chip que o seu notebook não tem. Os outros pedem conta e créditos.'; Cuidado = ''; Rec = $true; Win = 'Win11'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Nome = 'AllowRecallEnablement'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Nome = 'DisableAIDataAnalysis'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Nome = 'DisableClickToDo'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\WindowsNotepad'; Nome = 'DisableAIFeatures'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint'; Nome = 'DisableCocreator'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint'; Nome = 'DisableImageCreator'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint'; Nome = 'DisableGenerativeFill'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Nome = 'DisableSettingsAgent'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'propaganda:reuniao'; Id = 'reuniao'; Aba = 'propaganda'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Botão Reunir Agora na barra'; Faco = 'Tiro o botão de chamada do Skype da barra do Windows 10.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Win10'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Nome = 'HideSCAMeetNow'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'propaganda:copilot'; Id = 'copilot'; Aba = 'propaganda'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Copilot e Cortana impedidos de voltar'; Faco = 'Políticas do Windows seguram o Copilot e desligam a Cortana.'; Porque = 'A Cortana já foi encerrada pela Microsoft.'; Cuidado = 'No meu teste, atualizar o Windows 10 ainda trouxe o Copilot. O botão TRAVAR ATUALIZAÇÕES mostra e tira de novo.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Nome = 'RemoveMicrosoftCopilotApp'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Nome = 'AllowCortana'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Nome = 'AllowCortanaAboveLock'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'avisos:telinhas'; Id = 'telinhas'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Avisos de aplicativos na tela'; Faco = 'Nenhum aplicativo mostra aviso por cima do jogo.'; Porque = 'Alertas de vírus, perguntas do Firewall e avisos de reinício continuam.'; Cuidado = 'O Discord tem aviso próprio: desligue nas configurações dele.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\Software\Policies\Microsoft\Windows\CurrentVersion\PushNotifications'; Nome = 'NoToastApplicationNotification'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Nome = 'TaskbarNoNotification'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'avisos:aderencia'; Id = 'aderencia'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Janela das Teclas de Aderência'; Faco = 'Apertar Shift cinco vezes não abre mais nada.'; Porque = 'O jogo não perde o foco.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\Control Panel\Accessibility\StickyKeys'; Nome = 'Flags'; Tipo = 'String'; Valor = '506'; Win = 'Ambos'; P11 = '510'; P10 = '510' }, [pscustomobject]@{ Caminho = 'HKCU:\Control Panel\Accessibility\ToggleKeys'; Nome = 'Flags'; Tipo = 'String'; Valor = '58'; Win = 'Ambos'; P11 = '62'; P10 = '62' }, [pscustomobject]@{ Caminho = 'HKCU:\Control Panel\Accessibility\Keyboard Response'; Nome = 'Flags'; Tipo = 'String'; Valor = '122'; Win = 'Ambos'; P11 = '126'; P10 = '126' }) },
    [pscustomobject]@{ Uid = 'avisos:gamebar'; Id = 'gamebar'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Dica da Game Bar e botão Xbox do controle'; Faco = 'A Game Bar não mostra dica ao abrir um jogo nem abre pelo botão do controle.'; Porque = 'O botão fica livre para o jogo e para a Steam.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\GameBar'; Nome = 'ShowStartupPanel'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\GameBar'; Nome = 'UseNexusForGameBarEnabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'avisos:volume'; Id = 'volume'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Som do jogo baixando durante chamadas'; Faco = 'O Windows não abaixa mais o volume dos outros programas quando você fala.'; Porque = 'Por padrão ele corta o som do jogo em até 80% durante uma chamada.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Multimedia\Audio'; Nome = 'UserDuckingPreference'; Tipo = 'DWord'; Valor = 3; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'avisos:pendrive'; Id = 'pendrive'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Janela ao conectar pendrive ou celular'; Faco = 'Conectar um aparelho não abre mais nada sozinho.'; Porque = 'Também é proteção: impede programa de pendrive de abrir sem você pedir.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\AutoplayHandlers'; Nome = 'DisableAutoplay'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = 0; P10 = 0 }) },
    [pscustomobject]@{ Uid = 'avisos:arrastar'; Id = 'arrastar'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Bandeja que aparece ao arrastar arquivos'; Faco = 'Tiro a faixa de compartilhar que desce do topo da tela.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Win11'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\CDP'; Nome = 'DragTrayEnabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'avisos:sugestoes'; Id = 'sugestoes'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Sugestões do próprio Windows'; Faco = 'Desligo avisos sugeridos, ações ao copiar texto e contadores nos ícones.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Win11'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Notifications\Settings\Windows.SystemToast.Suggested'; Nome = 'Enabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Notifications\Settings\Windows.ActionCenter.SmartOptOut'; Nome = 'Enabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\SmartActionPlatform\SmartClipboard'; Nome = 'Disabled'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Nome = 'TaskbarBadges'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'avisos:antivirus'; Id = 'antivirus'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Resumos do antivírus'; Faco = 'O Defender não avisa mais que não achou nada.'; Porque = 'Aviso de vírus encontrado continua aparecendo.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Reporting'; Nome = 'DisableEnhancedNotifications'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender Security Center\Notifications'; Nome = 'DisableEnhancedNotifications'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'avisos:opiniao'; Id = 'opiniao'; Aba = 'avisos'; Tipo = 'tarefas'; Estilo = 'desliga'; Nome = 'Pesquisas de opinião e avisos de conta'; Faco = 'Desligo as tarefas que pedem nota para o Windows e dados de recuperação da conta.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Tarefas = @([pscustomobject]@{ Pasta = '\Microsoft\Windows\Feedback\Siuf\'; Nome = 'DmClient'; Parada = $false }, [pscustomobject]@{ Pasta = '\Microsoft\Windows\Feedback\Siuf\'; Nome = 'DmClientOnScenarioDownload'; Parada = $false }, [pscustomobject]@{ Pasta = '\Microsoft\Windows\AccountHealth\'; Nome = 'RecoverabilityToastTask'; Parada = $false }, [pscustomobject]@{ Pasta = '\Microsoft\Windows\PerformanceTrace\'; Nome = 'WhesvcToast'; Parada = $false }) },
    [pscustomobject]@{ Uid = 'avisos:encaixe'; Id = 'encaixe'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Faixa de encaixe ao arrastar janelas'; Faco = 'Tiro os modelos de encaixe que aparecem no topo ao arrastar uma janela.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Win11'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Nome = 'EnableSnapBar'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'avisos:bloqueio'; Id = 'bloqueio'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Avisos na tela de bloqueio e em outros aparelhos'; Faco = 'Nada aparece com o PC bloqueado nem vai para outro aparelho.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Policies\Microsoft\Windows\CurrentVersion\PushNotifications'; Nome = 'NoToastApplicationNotificationOnLockScreen'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Nome = 'DisableLockScreenAppNotifications'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Policies\Microsoft\Windows\CurrentVersion\PushNotifications'; Nome = 'DisallowNotificationMirroring'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'avisos:novo_app'; Id = 'novo_app'; Aba = 'avisos'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Aviso de aplicativo novo'; Faco = 'Desligo o aviso de aplicativo instalado e a sugestão de procurar na Loja.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer'; Nome = 'NoNewAppAlert'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer'; Nome = 'NoUseStoreOpenWith'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'telemetria:diagnostico'; Id = 'diagnostico'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Dados opcionais de diagnóstico'; Faco = 'O Windows envia só o mínimo obrigatório e não pede opinião.'; Porque = 'Uso o valor 1. O valor 0, que muitos scripts usam, desliga o Smart App Control.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Nome = 'AllowTelemetry'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Nome = 'DoNotShowFeedbackNotifications'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Siuf\Rules'; Nome = 'NumberOfSIUFInPeriod'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Nome = 'DisableTelemetryOptInChangeNotification'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Nome = 'LimitDumpCollection'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Nome = 'LimitDiagnosticLogCollection'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'telemetria:coletas'; Id = 'coletas'; Aba = 'telemetria'; Tipo = 'tarefas'; Estilo = 'desliga'; Nome = 'Coletas quando o PC está parado'; Faco = 'Desligo as tarefas que vasculham programas e disco para enviar relatórios.'; Porque = 'A principal delas, o Compatibility Appraiser, usa bastante processador e disco quando roda.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Tarefas = @([pscustomobject]@{ Pasta = '\Microsoft\Windows\Application Experience\'; Nome = 'Microsoft Compatibility Appraiser'; Parada = $false }, [pscustomobject]@{ Pasta = '\Microsoft\Windows\Application Experience\'; Nome = 'Microsoft Compatibility Appraiser Exp'; Parada = $false }, [pscustomobject]@{ Pasta = '\Microsoft\Windows\Application Experience\'; Nome = 'ProgramDataUpdater'; Parada = $false }, [pscustomobject]@{ Pasta = '\Microsoft\Windows\Application Experience\'; Nome = 'MareBackup'; Parada = $false }, [pscustomobject]@{ Pasta = '\Microsoft\Windows\Autochk\'; Nome = 'Proxy'; Parada = $false }, [pscustomobject]@{ Pasta = '\Microsoft\Windows\Customer Experience Improvement Program\'; Nome = 'Consolidator'; Parada = $false }, [pscustomobject]@{ Pasta = '\Microsoft\Windows\Customer Experience Improvement Program\'; Nome = 'UsbCeip'; Parada = $false }, [pscustomobject]@{ Pasta = '\Microsoft\Windows\DiskDiagnostic\'; Nome = 'Microsoft-Windows-DiskDiagnosticDataCollector'; Parada = $false }, [pscustomobject]@{ Pasta = '\Microsoft\Windows\Power Efficiency Diagnostics\'; Nome = 'AnalyzeSystem'; Parada = $false }, [pscustomobject]@{ Pasta = '\Microsoft\Windows\Maintenance\'; Nome = 'WinSAT'; Parada = $false }, [pscustomobject]@{ Pasta = '\Microsoft\Windows\Maps\'; Nome = 'MapsToastTask'; Parada = $false }, [pscustomobject]@{ Pasta = '\Microsoft\Windows\Shell\'; Nome = 'FamilySafetyMonitor'; Parada = $false }, [pscustomobject]@{ Pasta = '\Microsoft\Windows\Shell\'; Nome = 'FamilySafetyRefreshTask'; Parada = $false }) },
    [pscustomobject]@{ Uid = 'telemetria:nvidia'; Id = 'nvidia'; Aba = 'telemetria'; Tipo = 'tarefas'; Estilo = 'desliga'; Nome = 'Relatórios da NVIDIA'; Faco = 'Desligo as tarefas de relatório que o driver da NVIDIA instala.'; Porque = 'O driver, o DLSS e o NVIDIA App continuam normais.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Tarefas = @([pscustomobject]@{ Pasta = '\'; Nome = 'NvTmRep_{B2FE1952-0186-46C3-BAEC-A80AA35AC5B8}'; Parada = $false }, [pscustomobject]@{ Pasta = '\'; Nome = 'NvTmRepOnLogon_{B2FE1952-0186-46C3-BAEC-A80AA35AC5B8}'; Parada = $false }, [pscustomobject]@{ Pasta = '\'; Nome = 'NvTmMon_{B2FE1952-0186-46C3-BAEC-A80AA35AC5B8}'; Parada = $false }, [pscustomobject]@{ Pasta = '\'; Nome = 'NvTmRep_CrashReport1_{B2FE1952-0186-46C3-BAEC-A80AA35AC5B8}'; Parada = $false }, [pscustomobject]@{ Pasta = '\'; Nome = 'NvTmRep_CrashReport2_{B2FE1952-0186-46C3-BAEC-A80AA35AC5B8}'; Parada = $false }, [pscustomobject]@{ Pasta = '\'; Nome = 'NvTmRep_CrashReport3_{B2FE1952-0186-46C3-BAEC-A80AA35AC5B8}'; Parada = $false }, [pscustomobject]@{ Pasta = '\'; Nome = 'NvTmRep_CrashReport4_{B2FE1952-0186-46C3-BAEC-A80AA35AC5B8}'; Parada = $false }) },
    [pscustomobject]@{ Uid = 'telemetria:atividades'; Id = 'atividades'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Histórico do que você abre'; Faco = 'O Windows para de guardar e enviar a lista de programas e arquivos abertos.'; Porque = 'Privacidade.'; Cuidado = 'Continuar no PC, a partir do celular, deixa de funcionar.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Nome = 'EnableActivityFeed'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Nome = 'PublishUserActivities'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Nome = 'UploadUserActivities'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'telemetria:digitacao'; Id = 'digitacao'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Voz e digitação enviadas à Microsoft'; Faco = 'Desligo o reconhecimento de voz pela internet e o aprendizado do que você digita.'; Porque = 'Privacidade.'; Cuidado = 'O ditado por voz (Win+H) para. O microfone nos jogos não muda.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Speech_OneCore\Settings\OnlineSpeechPrivacy'; Nome = 'HasAccepted'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\InputPersonalization'; Nome = 'RestrictImplicitInkCollection'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = 0; P10 = 0 }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\InputPersonalization'; Nome = 'RestrictImplicitTextCollection'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = 0; P10 = 0 }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\InputPersonalization\TrainedDataStore'; Nome = 'HarvestContacts'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = 1; P10 = 1 }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Personalization\Settings'; Nome = 'AcceptedPrivacyPolicy'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = 1; P10 = 1 }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Input\TIPC'; Nome = 'Enabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\InputPersonalization'; Nome = 'RestrictImplicitTextCollection'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\InputPersonalization'; Nome = 'RestrictImplicitInkCollection'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\TextInput'; Nome = 'AllowLinguisticDataCollection'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\TabletPC'; Nome = 'PreventHandwritingDataSharing'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\HandwritingErrorReports'; Nome = 'PreventHandwritingErrorReports'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\InputPersonalization'; Nome = 'AllowInputPersonalization'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Speech'; Nome = 'AllowSpeechModelUpdate'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'telemetria:programas'; Id = 'programas'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Coleta sobre os programas que você usa'; Faco = 'O Windows não anota instalações, arquivos usados e compatibilidade para enviar.'; Porque = 'Privacidade, e menos trabalho em segundo plano.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\SQMClient\Windows'; Nome = 'CEIPEnable'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Nome = 'AITEnable'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Nome = 'DisableInventory'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Nome = 'DisableUAR'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Nome = 'DisableAPISamping'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Nome = 'DisableApplicationFootprint'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Nome = 'DisableWin32AppBackup'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Nome = 'DisableInstallTracing'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'telemetria:relatorios'; Id = 'relatorios'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Outros relatórios do Windows'; Faco = 'Desligo relatórios de driver, de ativação de empresa e de desempenho.'; Porque = 'A sua ativação do Windows não muda.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeviceInstall\Settings'; Nome = 'DisableSendGenericDriverNotFoundToWER'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeviceInstall\Settings'; Nome = 'DisableSendRequestAdditionalSoftwareToWER'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\EventViewer'; Nome = 'MicrosoftEventVwrDisableLinks'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\CurrentVersion\Software Protection Platform'; Nome = 'NoGenTicket'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WDI\{9c5a40da-b965-4fc3-8781-88dd50a6299d}'; Nome = 'ScenarioExecutionEnabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'telemetria:erros'; Id = 'erros'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Relatórios de erro enviados à Microsoft'; Faco = 'O relatório de um programa que travou deixa de ser enviado.'; Porque = 'Privacidade.'; Cuidado = 'Se um jogo passar a fechar sozinho, desfaça este item: o relatório ajuda a achar a causa.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting'; Nome = 'Disabled'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting'; Nome = 'DontSendAdditionalData'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting\Consent'; Nome = 'DefaultConsent'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'telemetria:travamentos'; Id = 'travamentos'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Registro dos travamentos'; Faco = 'O Visualizador de Eventos deixa de guardar o relatório do travamento.'; Porque = ''; Cuidado = 'A anotação de que o programa fechou continua lá.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting'; Nome = 'LoggingDisabled'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'telemetria:remoto'; Id = 'remoto'; Aba = 'telemetria'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Ajustes remotos da Microsoft'; Faco = 'O Windows não baixa ajustes à distância (OneSettings).'; Porque = ''; Cuidado = 'É por aí que a Microsoft desfaz uma atualização com defeito.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Nome = 'DisableOneSettingsDownloads'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'permissoes:localizacao'; Id = 'localizacao'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Localização'; Faco = 'Os aplicativos da Loja ficam sem acesso a isto.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsAccessLocation'; Tipo = 'DWord'; Valor = 2; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'permissoes:contatos'; Id = 'contatos'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Contatos'; Faco = 'Os aplicativos da Loja ficam sem acesso a isto.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsAccessContacts'; Tipo = 'DWord'; Valor = 2; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'permissoes:calendario'; Id = 'calendario'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Calendário'; Faco = 'Os aplicativos da Loja ficam sem acesso a isto.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsAccessCalendar'; Tipo = 'DWord'; Valor = 2; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'permissoes:email'; Id = 'email'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'E-mail'; Faco = 'Os aplicativos da Loja ficam sem acesso a isto.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsAccessEmail'; Tipo = 'DWord'; Valor = 2; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'permissoes:mensagens'; Id = 'mensagens'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Mensagens (SMS)'; Faco = 'Os aplicativos da Loja ficam sem acesso a isto.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsAccessMessaging'; Tipo = 'DWord'; Valor = 2; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'permissoes:chamadas'; Id = 'chamadas'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Fazer chamadas telefônicas'; Faco = 'Os aplicativos da Loja ficam sem acesso a isto.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsAccessPhone'; Tipo = 'DWord'; Valor = 2; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'permissoes:historico_chamadas'; Id = 'historico_chamadas'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Histórico de chamadas'; Faco = 'Os aplicativos da Loja ficam sem acesso a isto.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsAccessCallHistory'; Tipo = 'DWord'; Valor = 2; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'permissoes:tarefas'; Id = 'tarefas'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Tarefas e lembretes'; Faco = 'Os aplicativos da Loja ficam sem acesso a isto.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsAccessTasks'; Tipo = 'DWord'; Valor = 2; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'permissoes:diagnostico'; Id = 'diagnostico'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Diagnóstico de outros apps'; Faco = 'Os aplicativos da Loja ficam sem acesso a isto.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsGetDiagnosticInfo'; Tipo = 'DWord'; Valor = 2; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'permissoes:voz'; Id = 'voz'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Ativação por voz'; Faco = 'Os aplicativos da Loja ficam sem acesso a isto.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsActivateWithVoice'; Tipo = 'DWord'; Valor = 2; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'permissoes:voz_bloqueado'; Id = 'voz_bloqueado'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Ativação por voz com o PC bloqueado'; Faco = 'Os aplicativos da Loja ficam sem acesso a isto.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsActivateWithVoiceAboveLock'; Tipo = 'DWord'; Valor = 2; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'permissoes:ia'; Id = 'ia'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Modelos de IA do Windows'; Faco = 'Os aplicativos da Loja ficam sem acesso a isto.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsAccessSystemAIModels'; Tipo = 'DWord'; Valor = 2; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'permissoes:movimento'; Id = 'movimento'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Sensores de movimento'; Faco = 'Os aplicativos da Loja ficam sem acesso a isto.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsAccessMotion'; Tipo = 'DWord'; Valor = 2; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'permissoes:movimento_plano'; Id = 'movimento_plano'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Movimentos em segundo plano (realidade mista)'; Faco = 'Os aplicativos da Loja ficam sem acesso a isto.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsAccessBackgroundSpatialPerception'; Tipo = 'DWord'; Valor = 2; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'permissoes:presenca'; Id = 'presenca'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Sensor de presença'; Faco = 'Os aplicativos da Loja ficam sem acesso a isto.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsAccessHumanPresence'; Tipo = 'DWord'; Valor = 2; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'permissoes:olhos'; Id = 'olhos'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Rastreamento dos olhos'; Faco = 'Os aplicativos da Loja ficam sem acesso a isto.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsAccessGazeInput'; Tipo = 'DWord'; Valor = 2; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'permissoes:conta'; Id = 'conta'; Aba = 'permissoes'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Nome e foto da conta'; Faco = 'Os aplicativos da Loja ficam sem ver o seu nome e a sua foto.'; Porque = ''; Cuidado = 'O aplicativo Xbox usa isto para mostrar o seu perfil.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; Nome = 'LetAppsAccessAccountInfo'; Tipo = 'DWord'; Valor = 2; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Nome = 'AllowUserInfoAccess'; Tipo = 'DWord'; Valor = 2; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'servicos:impressao'; Id = 'impressao'; Aba = 'servicos'; Tipo = 'servicos'; Estilo = 'desliga'; Nome = 'Impressão'; Faco = 'Desligo a fila de impressão e os serviços ligados a ela.'; Porque = 'Você disse que não imprime. Também fecha um serviço que já teve falhas graves.'; Cuidado = 'Impressora e Imprimir em PDF param. Se precisar, desfaça este item no 2-desfazer.bat.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Servicos = @([pscustomobject]@{ Nome = 'PrintNotify'; P11 = 'demand'; P10 = 'demand' }, [pscustomobject]@{ Nome = 'PrintScanBrokerService'; P11 = 'demand'; P10 = 'demand' }, [pscustomobject]@{ Nome = 'PrintDeviceConfigurationService'; P11 = 'demand'; P10 = 'demand' }, [pscustomobject]@{ Nome = 'Spooler'; P11 = 'auto'; P10 = 'auto' }) },
    [pscustomobject]@{ Uid = 'servicos:telemetria'; Id = 'telemetria'; Aba = 'servicos'; Tipo = 'servicos'; Estilo = 'desliga'; Nome = 'Envio de telemetria'; Faco = 'Desligo o serviço que junta e envia dados de uso.'; Porque = 'Privacidade, e um processo a menos.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Servicos = @([pscustomobject]@{ Nome = 'DiagTrack'; P11 = 'auto'; P10 = 'auto' }, [pscustomobject]@{ Nome = 'dmwappushservice'; P11 = 'demand'; P10 = 'demand' }) },
    [pscustomobject]@{ Uid = 'servicos:inventario'; Id = 'inventario'; Aba = 'servicos'; Tipo = 'servicos'; Estilo = 'desliga'; Nome = 'Inventário de programas'; Faco = 'Desligo o serviço que analisa seus programas para a Microsoft.'; Porque = 'Existe só no Windows 11 novo e roda desde que o PC liga.'; Cuidado = ''; Rec = $true; Win = 'Win11'; RotuloSim = ''; RotuloNao = ''; Servicos = @([pscustomobject]@{ Nome = 'InventorySvc'; P11 = 'delayed-auto'; P10 = 'demand' }) },
    [pscustomobject]@{ Uid = 'servicos:saude'; Id = 'saude'; Aba = 'servicos'; Tipo = 'servicos'; Estilo = 'desliga'; Nome = 'Saúde e experiências otimizadas do Windows'; Faco = 'Desligo o serviço que mede o PC e sugere mudanças.'; Porque = 'Ele coleta dados de desempenho e mostra avisos.'; Cuidado = ''; Rec = $true; Win = 'Win11'; RotuloSim = ''; RotuloNao = ''; Servicos = @([pscustomobject]@{ Nome = 'whesvc'; P11 = 'delayed-auto'; P10 = 'demand' }) },
    [pscustomobject]@{ Uid = 'servicos:ia'; Id = 'ia'; Aba = 'servicos'; Tipo = 'servicos'; Estilo = 'desliga'; Nome = 'Serviço de IA do Windows'; Faco = 'Desligo o serviço que carrega modelos de IA.'; Porque = 'Ele serve a PCs com chip de IA, que o seu não tem, mas liga assim mesmo.'; Cuidado = ''; Rec = $true; Win = 'Win11'; RotuloSim = ''; RotuloNao = ''; Servicos = @([pscustomobject]@{ Nome = 'WSAIFabricSvc'; P11 = 'auto'; P10 = 'demand' }) },
    [pscustomobject]@{ Uid = 'servicos:indexacao'; Id = 'indexacao'; Aba = 'servicos'; Tipo = 'servicos'; Estilo = 'desliga'; Nome = 'Indexação da pesquisa'; Faco = 'O Windows para de ler seus arquivos para montar o índice de busca.'; Porque = 'Evita uso de disco depois que um jogo é instalado ou atualizado. No PC parado não achei ganho.'; Cuidado = 'A busca no Explorador fica mais lenta. A do menu Iniciar continua achando programas e mostra um aviso para religar a indexação: pode ignorar.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Servicos = @([pscustomobject]@{ Nome = 'WSearch'; P11 = 'delayed-auto'; P10 = 'delayed-auto' }) },
    [pscustomobject]@{ Uid = 'servicos:compatibilidade'; Id = 'compatibilidade'; Aba = 'servicos'; Tipo = 'servicos'; Estilo = 'desliga'; Nome = 'Assistente de Compatibilidade'; Faco = 'Desligo o serviço que vigia programas antigos e abre janelas de sugestão.'; Porque = 'Você ainda pode ajustar um jogo antigo em Propriedades > Compatibilidade.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Servicos = @([pscustomobject]@{ Nome = 'PcaSvc'; P11 = 'delayed-auto'; P10 = 'demand' }) },
    [pscustomobject]@{ Uid = 'servicos:mapas'; Id = 'mapas'; Aba = 'servicos'; Tipo = 'servicos'; Estilo = 'desliga'; Nome = 'Mapas offline'; Faco = 'Desligo o serviço que cuida de mapas baixados.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Servicos = @([pscustomobject]@{ Nome = 'MapsBroker'; P11 = 'delayed-auto'; P10 = 'delayed-auto' }) },
    [pscustomobject]@{ Uid = 'servicos:atalhos'; Id = 'atalhos'; Aba = 'servicos'; Tipo = 'servicos'; Estilo = 'desliga'; Nome = 'Rastreio de atalhos pela rede'; Faco = 'Desligo o serviço que segue arquivos movidos entre computadores.'; Porque = 'Só serve em rede de empresa.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Servicos = @([pscustomobject]@{ Nome = 'TrkWks'; P11 = 'auto'; P10 = 'auto' }) },
    [pscustomobject]@{ Uid = 'servicos:nfc'; Id = 'nfc'; Aba = 'servicos'; Tipo = 'servicos'; Estilo = 'desliga'; Nome = 'Pagamento por aproximação (NFC)'; Faco = 'Desligo o serviço de pagamento por NFC.'; Porque = 'Só serve para pagar encostando o celular ou o cartão. No Windows 10 ele fica rodando.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Servicos = @([pscustomobject]@{ Nome = 'SEMgrSvc'; P11 = 'demand'; P10 = 'demand' }) },
    [pscustomobject]@{ Uid = 'servicos:agenda'; Id = 'agenda'; Aba = 'servicos'; Tipo = 'servicos'; Estilo = 'desliga'; Nome = 'Sincronização de e-mail, contatos e agenda'; Faco = 'Desligo o serviço que alimenta os aplicativos de e-mail e agenda.'; Porque = 'No Windows 10 ele liga junto com o PC.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Servicos = @([pscustomobject]@{ Nome = 'OneSyncSvc'; P11 = 'demand'; P10 = 'delayed-auto' }) },
    [pscustomobject]@{ Uid = 'servicos:hotspot'; Id = 'hotspot'; Aba = 'servicos'; Tipo = 'servicos'; Estilo = 'desliga'; Nome = 'Hotspot móvel'; Faco = 'Desligo o serviço que divide a internet do notebook por Wi-Fi.'; Porque = 'Já ficava parado. Agora nada consegue ligar.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Servicos = @([pscustomobject]@{ Nome = 'icssvc'; P11 = 'demand'; P10 = 'demand' }) },
    [pscustomobject]@{ Uid = 'servicos:cartao'; Id = 'cartao'; Aba = 'servicos'; Tipo = 'servicos'; Estilo = 'desliga'; Nome = 'Cartão inteligente'; Faco = 'Desligo os serviços de leitor de cartão e certificado digital.'; Porque = 'Já ficava parado. Agora nada consegue ligar.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Servicos = @([pscustomobject]@{ Nome = 'SCardSvr'; P11 = 'demand'; P10 = 'demand' }, [pscustomobject]@{ Nome = 'ScDeviceEnum'; P11 = 'demand'; P10 = 'demand' }, [pscustomobject]@{ Nome = 'SCPolicySvc'; P11 = 'demand'; P10 = 'demand' }) },
    [pscustomobject]@{ Uid = 'servicos:parados'; Id = 'parados'; Aba = 'servicos'; Tipo = 'servicos'; Estilo = 'desliga'; Nome = 'Fax, telefone, carteira e modo vitrine'; Faco = 'Desligo quatro serviços de recursos antigos.'; Porque = 'Já ficava parado. Agora nada consegue ligar.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Servicos = @([pscustomobject]@{ Nome = 'Fax'; P11 = 'demand'; P10 = 'demand' }, [pscustomobject]@{ Nome = 'PhoneSvc'; P11 = 'demand'; P10 = 'demand' }, [pscustomobject]@{ Nome = 'WalletService'; P11 = 'demand'; P10 = 'demand' }, [pscustomobject]@{ Nome = 'RetailDemo'; P11 = 'demand'; P10 = 'demand' }) },
    [pscustomobject]@{ Uid = 'servicos:insider'; Id = 'insider'; Aba = 'servicos'; Tipo = 'servicos'; Estilo = 'desliga'; Nome = 'Programa Windows Insider'; Faco = 'Desligo o serviço das versões de teste do Windows.'; Porque = 'Já ficava parado. Agora nada consegue ligar.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Servicos = @([pscustomobject]@{ Nome = 'wisvc'; P11 = 'demand'; P10 = 'demand' }) },
    [pscustomobject]@{ Uid = 'servicos:pais'; Id = 'pais'; Aba = 'servicos'; Tipo = 'servicos'; Estilo = 'desliga'; Nome = 'Controle dos pais'; Faco = 'Desligo o serviço das regras de família.'; Porque = 'Já ficava parado. Agora nada consegue ligar.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Servicos = @([pscustomobject]@{ Nome = 'WpcMonSvc'; P11 = 'demand'; P10 = 'demand' }) },
    [pscustomobject]@{ Uid = 'servicos:telefonia'; Id = 'telefonia'; Aba = 'servicos'; Tipo = 'servicos'; Estilo = 'desliga'; Nome = 'Telefonia antiga'; Faco = 'Desligo o serviço usado por modems e VPNs discadas.'; Porque = 'Já ficava parado. Agora nada consegue ligar.'; Cuidado = 'A VPN do próprio Windows pode parar. A Microsoft pede para manter este serviço.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Servicos = @([pscustomobject]@{ Nome = 'TapiSrv'; P11 = 'demand'; P10 = 'demand' }) },
    [pscustomobject]@{ Uid = 'servicos:temas'; Id = 'temas'; Aba = 'servicos'; Tipo = 'servicos'; Estilo = 'desliga'; Nome = 'Temas'; Faco = 'Desligo o serviço de temas e cores.'; Porque = 'Um serviço a menos. Não medi ganho.'; Cuidado = 'No meu teste a aparência e a troca de tema continuaram normais, mas a Microsoft pede para manter este serviço.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Servicos = @([pscustomobject]@{ Nome = 'Themes'; P11 = 'auto'; P10 = 'auto' }) },
    [pscustomobject]@{ Uid = 'servicos:assinaturas'; Id = 'assinaturas'; Aba = 'servicos'; Tipo = 'assinaturas'; Estilo = 'ajuste'; Nome = 'Serviços de criptografia'; Faco = 'Confiro se este serviço está ligado e ligo se alguém desligou.'; Porque = 'É ele que confere a assinatura dos programas. Sem ele, a Loja e vários instaladores falham.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = 'LIGADO'; RotuloNao = 'DESLIGADO' },
    [pscustomobject]@{ Uid = 'servicos:sysmain'; Id = 'sysmain'; Aba = 'servicos'; Tipo = 'semsysmain'; Estilo = 'desliga'; Nome = 'SysMain desligado'; Faco = 'Desligo e travo o SysMain, como o arquivo antigo fazia.'; Porque = ''; Cuidado = 'Com 8 GB cheios, desligar derrubou os quadros em 90% no meu teste. O 1-aplicar.bat liga de novo.'; Rec = $false; Win = 'Ambos'; RotuloSim = ''; RotuloNao = '' },
    [pscustomobject]@{ Uid = 'apps:teams'; Id = 'teams'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Teams'; Faco = 'Removo. Chat e reuniões da Microsoft.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Pacotes = @('MSTeams', 'MicrosoftTeams'); Loja = @([pscustomobject]@{ Pacote = 'MSTeams'; Codigo = 'https://go.microsoft.com/fwlink/?linkid=2261411|XP8BT8DW290MPQ'; Opcional = $false }); Processos = @() },
    [pscustomobject]@{ Uid = 'apps:outlook'; Id = 'outlook'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Outlook, Email e Calendário'; Faco = 'Removo. Os aplicativos de e-mail que vêm com o Windows.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Pacotes = @('Microsoft.OutlookForWindows', 'microsoft.windowscommunicationsapps'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.OutlookForWindows'; Codigo = '9NRX63209R7B'; Opcional = $false }); Processos = @() },
    [pscustomobject]@{ Uid = 'apps:office'; Id = 'office'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Microsoft 365 Copilot (antigo Office Hub)'; Faco = 'Removo. Atalho de assinatura do Office. No Windows 10 ele abre sozinho e ocupava 208 MB no teste.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Pacotes = @('Microsoft.MicrosoftOfficeHub'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.MicrosoftOfficeHub'; Codigo = '9WZDNCRD29V9'; Opcional = $false }); Processos = @() },
    [pscustomobject]@{ Uid = 'apps:copilot'; Id = 'copilot'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Copilot'; Faco = 'Removo. Assistente de IA da Microsoft, o aplicativo e o programa.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Libera = @('propaganda:copilot'); Pacotes = @('Microsoft.Copilot', 'Microsoft.MicrosoftCopilot', 'Microsoft.Windows.Ai.Copilot.Provider', 'Microsoft.Windows.Copilot'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.Copilot'; Codigo = '9NHT9RB2F4HD|XP9CXNGPPJ97XX'; Opcional = $false }); Processos = @() },
    [pscustomobject]@{ Uid = 'apps:celular'; Id = 'celular'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Vincular ao Celular'; Faco = 'Removo. Mensagens e avisos do celular no PC. Deixa um processo aberto o tempo todo.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Libera = @('conta:celular'); Pacotes = @('Microsoft.YourPhone', 'MicrosoftWindows.CrossDevice'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.YourPhone'; Codigo = '9NMPJ99VJBWV'; Opcional = $false }, [pscustomobject]@{ Pacote = 'MicrosoftWindows.CrossDevice'; Codigo = '9NTXGKQ8P7N0'; Opcional = $true }); Processos = @() },
    [pscustomobject]@{ Uid = 'apps:noticias'; Id = 'noticias'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Notícias, Clima e Bing'; Faco = 'Removo. Aplicativos de conteúdo da Microsoft.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Pacotes = @('Microsoft.BingNews', 'Microsoft.BingWeather', 'Microsoft.BingSearch'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.BingNews'; Codigo = '9WZDNCRFHVFW'; Opcional = $false }, [pscustomobject]@{ Pacote = 'Microsoft.BingWeather'; Codigo = '9WZDNCRFJ3Q2'; Opcional = $false }, [pscustomobject]@{ Pacote = 'Microsoft.BingSearch'; Codigo = '9NZBF4GT040C'; Opcional = $false }); Processos = @() },
    [pscustomobject]@{ Uid = 'apps:paciencia'; Id = 'paciencia'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Solitaire Collection'; Faco = 'Removo. Paciência com anúncios.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Pacotes = @('Microsoft.MicrosoftSolitaireCollection'); Loja = @(); Processos = @() },
    [pscustomobject]@{ Uid = 'apps:clipchamp'; Id = 'clipchamp'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Clipchamp'; Faco = 'Removo. Editor de vídeo da Microsoft.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Pacotes = @('Clipchamp.Clipchamp'); Loja = @([pscustomobject]@{ Pacote = 'Clipchamp.Clipchamp'; Codigo = '9P1J8S7CCWWT'; Opcional = $false }); Processos = @() },
    [pscustomobject]@{ Uid = 'apps:ajuda'; Id = 'ajuda'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Obter Ajuda e Dicas'; Faco = 'Removo. Ajuda e tutorial do Windows.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Pacotes = @('Microsoft.GetHelp', 'Microsoft.Getstarted'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.GetHelp'; Codigo = '9PKDZBMV1H3T'; Opcional = $false }); Processos = @() },
    [pscustomobject]@{ Uid = 'apps:comentarios'; Id = 'comentarios'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Hub de Comentários'; Faco = 'Removo. Envio de opinião para a Microsoft.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Pacotes = @('Microsoft.WindowsFeedbackHub'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.WindowsFeedbackHub'; Codigo = '9NBLGGH4R32N'; Opcional = $false }); Processos = @() },
    [pscustomobject]@{ Uid = 'apps:todo'; Id = 'todo'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Microsoft To Do'; Faco = 'Removo. Lista de tarefas.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Pacotes = @('Microsoft.Todos'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.Todos'; Codigo = '9NBLGGH5R558'; Opcional = $false }); Processos = @() },
    [pscustomobject]@{ Uid = 'apps:automate'; Id = 'automate'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Power Automate'; Faco = 'Removo. Automação de tarefas de escritório.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Pacotes = @('Microsoft.PowerAutomateDesktop'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.PowerAutomateDesktop'; Codigo = '9NFTCH6J7FHV'; Opcional = $false }); Processos = @() },
    [pscustomobject]@{ Uid = 'apps:devhome'; Id = 'devhome'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Dev Home'; Faco = 'Removo. Painel para programadores.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Pacotes = @('Microsoft.Windows.DevHome'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.Windows.DevHome'; Codigo = '9N8MHTPHNGVV'; Opcional = $false }); Processos = @() },
    [pscustomobject]@{ Uid = 'apps:remota'; Id = 'remota'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Assistência Rápida'; Faco = 'Removo. Deixa outra pessoa controlar o seu PC. É muito usada por golpistas.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Pacotes = @('MicrosoftCorporationII.QuickAssist'); Loja = @([pscustomobject]@{ Pacote = 'MicrosoftCorporationII.QuickAssist'; Codigo = '9P7BP5VNWKX5'; Opcional = $false }); Processos = @() },
    [pscustomobject]@{ Uid = 'apps:familia'; Id = 'familia'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Family'; Faco = 'Removo. Controle dos pais.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Pacotes = @('MicrosoftCorporationII.MicrosoftFamily'); Loja = @([pscustomobject]@{ Pacote = 'MicrosoftCorporationII.MicrosoftFamily'; Codigo = '9PDJDJS743XF'; Opcional = $false }); Processos = @() },
    [pscustomobject]@{ Uid = 'apps:antigos'; Id = 'antigos'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Aplicativos encerrados do Windows 10'; Faco = 'Removo. Cortana, Skype, Pessoas, Carteira, Mapas, OneNote antigo e outros que a Microsoft já encerrou.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Pacotes = @('Microsoft.549981C3F5F10', 'Microsoft.SkypeApp', 'Microsoft.People', 'Microsoft.Wallet', 'Microsoft.MixedReality.Portal', 'Microsoft.Print3D', 'Microsoft.3DBuilder', 'Microsoft.Office.OneNote', 'Microsoft.WindowsMaps', 'Microsoft.Messaging', 'Microsoft.OneConnect'); Loja = @(); Processos = @() },
    [pscustomobject]@{ Uid = 'apps:3d'; Id = '3d'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Visualizador 3D'; Faco = 'Removo. Abre arquivos 3D.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Pacotes = @('Microsoft.Microsoft3DViewer'); Loja = @(); Processos = @() },
    [pscustomobject]@{ Uid = 'apps:gravador'; Id = 'gravador'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Gravador de Som'; Faco = 'Removo. Grava o microfone. O OBS não depende dele.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Pacotes = @('Microsoft.WindowsSoundRecorder'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.WindowsSoundRecorder'; Codigo = '9WZDNCRFHWKN'; Opcional = $false }); Processos = @() },
    [pscustomobject]@{ Uid = 'apps:notas'; Id = 'notas'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Notas Autoadesivas'; Faco = 'Removo. Lembretes na tela. Só ocupa memória quando aberto.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Pacotes = @('Microsoft.MicrosoftStickyNotes'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.MicrosoftStickyNotes'; Codigo = '9NBLGGH4QGHW'; Opcional = $false }); Processos = @() },
    [pscustomobject]@{ Uid = 'apps:relogio'; Id = 'relogio'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Relógio'; Faco = 'Removo. Alarmes e cronômetro.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Pacotes = @('Microsoft.WindowsAlarms'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.WindowsAlarms'; Codigo = '9WZDNCRFJ3PR'; Opcional = $false }); Processos = @() },
    [pscustomobject]@{ Uid = 'apps:camera'; Id = 'camera'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Câmera'; Faco = 'Removo. Foto e vídeo da webcam. O OBS e o Discord não dependem dele.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Pacotes = @('Microsoft.WindowsCamera'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.WindowsCamera'; Codigo = '9WZDNCRFJBBG'; Opcional = $false }); Processos = @() },
    [pscustomobject]@{ Uid = 'apps:midia'; Id = 'midia'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Media Player e Filmes'; Faco = 'Removo. Tocador de música e vídeo do Windows.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Pacotes = @('Microsoft.ZuneMusic', 'Microsoft.ZuneVideo'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.ZuneMusic'; Codigo = '9WZDNCRFJ3PT'; Opcional = $false }); Processos = @() },
    [pscustomobject]@{ Uid = 'apps:onedrive'; Id = 'onedrive'; Aba = 'apps'; Tipo = 'onedrive'; Estilo = 'app'; Nome = 'OneDrive'; Faco = 'Desinstalo com o desinstalador da Microsoft. Suas pastas ficam onde estão.'; Porque = 'Abre com o Windows e ocupava 26 MB parado no teste.'; Cuidado = 'Se houver arquivos só na nuvem, eu não removo e aviso.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Libera = @('conta:onedrive') },
    [pscustomobject]@{ Uid = 'apps:xbox'; Id = 'xbox'; Aba = 'apps'; Tipo = 'app'; Estilo = 'app'; Nome = 'Xbox e Game Bar'; Faco = 'Removo. Lista de amigos, convites e painel da Game Bar.'; Porque = ''; Cuidado = 'Amigos e convites do Minecraft e dos jogos da Loja param. A entrada na conta Xbox continua.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Pacotes = @('Microsoft.GamingApp', 'Microsoft.XboxApp', 'Microsoft.XboxGamingOverlay', 'Microsoft.XboxGameOverlay', 'Microsoft.Xbox.TCUI', 'Microsoft.XboxSpeechToTextOverlay'); Loja = @([pscustomobject]@{ Pacote = 'Microsoft.GamingApp'; Codigo = '9MV0B5HZVK9Z'; Opcional = $false }, [pscustomobject]@{ Pacote = 'Microsoft.XboxGamingOverlay'; Codigo = '9NZKPSTSNW4P'; Opcional = $false }, [pscustomobject]@{ Pacote = 'Microsoft.Xbox.TCUI'; Codigo = '9NKNC0LD5NN6'; Opcional = $true }); Processos = @() },
    [pscustomobject]@{ Uid = 'edge:edge'; Id = 'edge'; Aba = 'edge'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Edge aberto escondido'; Faco = 'O Edge não carrega antes da hora nem continua aberto depois de fechado.'; Porque = 'São processos parados na memória. O Edge continua instalado.'; Cuidado = 'O Edge mostra Gerenciado pela sua organização. É só o aviso destas opções.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Nome = 'StartupBoostEnabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Nome = 'BackgroundModeEnabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\MicrosoftEdge\TabPreloader'; Nome = 'AllowTabPreloading'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\MicrosoftEdge\Main'; Nome = 'AllowPrelaunch'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'edge:edge_extras'; Id = 'edge_extras'; Aba = 'edge'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Compras, notícias e barra lateral do Edge'; Faco = 'Desligo os extras do Edge e a tela de boas-vindas dele.'; Porque = 'Se um programa abrir o Edge, ele abre limpo.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Nome = 'HubsSidebarEnabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Nome = 'EdgeShoppingAssistantEnabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Nome = 'PersonalizationReportingEnabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Nome = 'UserFeedbackAllowed'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Nome = 'ShowRecommendationsEnabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Nome = 'SpotlightExperiencesAndRecommendationsEnabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Nome = 'DefaultBrowserSettingsCampaignEnabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Nome = 'HideFirstRunExperience'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'edge:atalhos'; Id = 'atalhos'; Aba = 'edge'; Tipo = 'edgeatalhos'; Estilo = 'desliga'; Nome = 'Atalhos do Edge'; Faco = 'Tiro o Edge da área de trabalho e do menu Iniciar. Os atalhos ficam guardados.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = '' },
    [pscustomobject]@{ Uid = 'edge:atualizacao'; Id = 'atualizacao'; Aba = 'edge'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Atualização automática do Edge'; Faco = 'O Edge só atualiza quando você manda.'; Porque = ''; Cuidado = 'Um programa pode abrir o Edge, e desatualizado ele fica com falhas conhecidas.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\EdgeUpdate'; Nome = 'Update{56EB18F8-B008-4CBD-B6D2-8C97FE7E9062}'; Tipo = 'DWord'; Valor = 2; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'conta:onedrive'; Id = 'onedrive'; Aba = 'conta'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'OneDrive impedido de voltar'; Faco = 'O OneDrive não abre, não sincroniza e não usa a internet antes do login.'; Porque = 'Uma atualização pode reinstalar o OneDrive.'; Cuidado = 'Os seus arquivos na nuvem continuam em onedrive.com.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\OneDrive'; Nome = 'DisableFileSyncNGSC'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Microsoft\OneDrive'; Nome = 'PreventNetworkTrafficPreUserSignIn'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'conta:celular'; Id = 'celular'; Aba = 'conta'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Continuar em outro aparelho e no celular'; Faco = 'O PC não se liga ao celular nem a outros PCs seus.'; Porque = ''; Cuidado = 'O Compartilhar por Proximidade também para.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Nome = 'EnableCdp'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Nome = 'EnableMmx'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'conta:copiar'; Id = 'copiar'; Aba = 'conta'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Área de transferência e SMS pela nuvem'; Faco = 'O que você copia fica só neste PC. Win+V continua funcionando.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Nome = 'AllowCrossDeviceClipboard'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Messaging'; Nome = 'AllowMessageSync'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'conta:sincronizacao'; Id = 'sincronizacao'; Aba = 'conta'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Configurações enviadas para a conta'; Faco = 'Tema, senhas de Wi-Fi e preferências não vão para a conta Microsoft.'; Porque = ''; Cuidado = 'Em outro PC, você configura de novo.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\SettingSync'; Nome = 'DisableSettingSync'; Tipo = 'DWord'; Valor = 2; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\SettingSync'; Nome = 'DisableSettingSyncUserOverride'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'conta:entrada'; Id = 'entrada'; Aba = 'conta'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'E-mail na tela de entrada e entrada automática'; Faco = 'A tela de login não mostra o seu e-mail, e o Windows não entra sozinho após atualizar.'; Porque = 'É proteção.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Nome = 'BlockUserFromShowingAccountDetailsOnSignin'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Nome = 'DisableAutomaticRestartSignOn'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'conta:localizacao'; Id = 'localizacao'; Aba = 'conta'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Localização do Windows'; Faco = 'Nenhum programa sabe onde você está.'; Porque = 'Privacidade.'; Cuidado = 'Fuso horário automático e Localizar Meu Dispositivo param.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors'; Nome = 'DisableLocation'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors'; Nome = 'DisableLocationScripting'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors'; Nome = 'DisableWindowsLocationProvider'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'conta:achar'; Id = 'achar'; Aba = 'conta'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Localizar Meu Dispositivo'; Faco = 'O Windows não guarda onde o notebook está.'; Porque = ''; Cuidado = 'Se o notebook for roubado, ele não aparece no mapa da conta Microsoft.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\FindMyDevice'; Nome = 'AllowFindMyDevice'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'barra:extensoes'; Id = 'extensoes'; Aba = 'barra'; Tipo = 'reg'; Estilo = 'ajuste'; Nome = 'Extensões de arquivo visíveis'; Faco = 'O Explorador mostra .exe, .png e .txt no nome dos arquivos.'; Porque = 'Ajuda a reconhecer vírus disfarçado de imagem.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Nome = 'HideFileExt'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = 1; P10 = 1 }) },
    [pscustomobject]@{ Uid = 'barra:finalizar'; Id = 'finalizar'; Aba = 'barra'; Tipo = 'reg'; Estilo = 'ajuste'; Nome = 'Finalizar tarefa na barra'; Faco = 'Botão direito no ícone da barra ganha a opção Finalizar tarefa.'; Porque = 'Fecha um jogo travado sem abrir o Gerenciador de Tarefas.'; Cuidado = ''; Rec = $true; Win = 'Win11'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings'; Nome = 'TaskbarEndTask'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'barra:tarefas'; Id = 'tarefas'; Aba = 'barra'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Botão Visão de Tarefas'; Faco = 'Tiro o botão da barra. Win+Tab continua funcionando.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Nome = 'ShowTaskViewButton'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer'; Nome = 'HideTaskViewButton'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'barra:pesquisa'; Id = 'pesquisa'; Aba = 'barra'; Tipo = 'reg'; Estilo = 'ajuste'; Nome = 'Caixa de pesquisa grande na barra'; Faco = 'Troco a caixa por um ícone pequeno.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search'; Nome = 'SearchboxTaskbarMode'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = 2; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Nome = 'SearchOnTaskbarMode'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'barra:classico'; Id = 'classico'; Aba = 'barra'; Tipo = 'classico'; Estilo = 'ajuste'; Nome = 'Menu do botão direito completo'; Faco = 'O menu do Windows 11 volta a ser o antigo, sem Mostrar mais opções.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Win11'; RotuloSim = ''; RotuloNao = '' },
    [pscustomobject]@{ Uid = 'barra:este_pc'; Id = 'este_pc'; Aba = 'barra'; Tipo = 'reg'; Estilo = 'ajuste'; Nome = 'Explorador abrindo em Este Computador'; Faco = 'O Explorador abre nos discos, e não na tela de arquivos recentes.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Nome = 'LaunchTo'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'barra:fixados'; Id = 'fixados'; Aba = 'barra'; Tipo = 'reg'; Estilo = 'ajuste'; Nome = 'Mais fixados no menu Iniciar'; Faco = 'O menu Iniciar mostra mais programas fixados e menos recomendações.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Win11'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Nome = 'Start_Layout'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'barra:caneta'; Id = 'caneta'; Aba = 'barra'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Área da caneta (Windows Ink)'; Faco = 'Tiro o espaço de trabalho para caneta.'; Porque = 'O seu notebook não tem caneta.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\WindowsInkWorkspace'; Nome = 'AllowWindowsInkWorkspace'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'barra:recentes'; Id = 'recentes'; Aba = 'barra'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Arquivos recentes'; Faco = 'O Iniciar, o Explorador e os ícones da barra não mostram o que você abriu.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Nome = 'NoRecentDocsHistory'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = 0 }, [pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Nome = 'ClearRecentDocsOnExit'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer'; Nome = 'DisableGraphRecentItems'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'barra:mais_usados'; Id = 'mais_usados'; Aba = 'barra'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Programas mais usados e adicionados'; Faco = 'O menu Iniciar não mostra essas duas listas.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer'; Nome = 'ShowOrHideMostUsedApps'; Tipo = 'DWord'; Valor = 2; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer'; Nome = 'HideRecentlyAddedApps'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Nome = 'NoInstrumentation'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'barra:historico'; Id = 'historico'; Aba = 'barra'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Histórico da pesquisa'; Faco = 'As buscas que você faz não ficam guardadas.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\SOFTWARE\Policies\Microsoft\Windows\Explorer'; Nome = 'DisableSearchHistory'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'barra:login'; Id = 'login'; Aba = 'barra'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Animação e desfoque da tela de entrada'; Faco = 'Tiro a animação de usuário novo e deixo o fundo do login nítido.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Nome = 'EnableFirstLogonAnimation'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Nome = 'DisableAcrylicBackgroundOnLogon'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'sistema:tarefas'; Id = 'tarefas'; Aba = 'sistema'; Tipo = 'tarefas'; Estilo = 'desliga'; Nome = 'Tarefas de recursos que você não usa'; Faco = 'Desligo tarefas de mapas, modo vitrine, pastas de empresa, impressora de escola e chip.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Tarefas = @([pscustomobject]@{ Pasta = '\Microsoft\Windows\Device Information\'; Nome = 'Device'; Parada = $false }, [pscustomobject]@{ Pasta = '\Microsoft\Windows\Device Information\'; Nome = 'Device User'; Parada = $false }, [pscustomobject]@{ Pasta = '\Microsoft\Windows\Maps\'; Nome = 'MapsUpdateTask'; Parada = $true }, [pscustomobject]@{ Pasta = '\Microsoft\Windows\RetailDemo\'; Nome = 'CleanupOfflineContent'; Parada = $false }, [pscustomobject]@{ Pasta = '\Microsoft\Windows\Work Folders\'; Nome = 'Work Folders Logon Synchronization'; Parada = $false }, [pscustomobject]@{ Pasta = '\Microsoft\Windows\Work Folders\'; Nome = 'Work Folders Maintenance Work'; Parada = $false }, [pscustomobject]@{ Pasta = '\Microsoft\Windows\Printing\'; Nome = 'EduPrintProv'; Parada = $false }, [pscustomobject]@{ Pasta = '\Microsoft\Windows\Mobile Broadband Accounts\'; Nome = 'MNO Metadata Parser'; Parada = $false }) },
    [pscustomobject]@{ Uid = 'sistema:mapas'; Id = 'mapas'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Mapas baixados sozinhos'; Faco = 'Nada de mapas baixados em segundo plano.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Maps'; Nome = 'AutoDownloadAndUpdateMapData'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Maps'; Nome = 'AllowUntriggeredNetworkTrafficOnSettingsPage'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'sistema:diagnosticos'; Id = 'diagnosticos'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Diagnósticos automáticos'; Faco = 'Desligo testes que só anotam lentidão ao ligar, desligar e suspender.'; Porque = 'Eles não corrigem nada.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\ScheduledDiagnostics'; Nome = 'EnabledExecution'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WDI\{67144949-5132-4859-8036-a737b43825d8}'; Nome = 'ScenarioExecutionEnabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WDI\{86432a0b-3c7d-4ddf-a89c-172faa90485d}'; Nome = 'ScenarioExecutionEnabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WDI\{2698178D-FDAD-40AE-9D3C-1371703ADC5B}'; Nome = 'ScenarioExecutionEnabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WDI\{ffc42108-4920-4acf-a4fc-8abdcc68ada4}'; Nome = 'ScenarioExecutionEnabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WDI\{a7a5847a-7511-4e4e-90b1-45ad2a002f51}'; Nome = 'ScenarioExecutionEnabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WDI\{186f47ef-626c-4670-800a-4a30756babad}'; Nome = 'ScenarioExecutionEnabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WDI\{ecfb03d1-58ee-4cc7-a1b5-9bc6febcb915}'; Nome = 'ScenarioExecutionEnabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Troubleshooting\AllowRecommendations'; Nome = 'TroubleshootingAllowRecommendations'; Tipo = 'DWord'; Valor = 5; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\ScriptedDiagnosticsProvider\Policy'; Nome = 'EnableQueryRemoteServer'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'sistema:manutencao'; Id = 'manutencao'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Manutenção acordando o notebook'; Faco = 'O Windows não tira o notebook da suspensão para fazer manutenção.'; Porque = 'Com o PC ligado, a manutenção continua.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Task Scheduler\Maintenance'; Nome = 'WakeUp'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'sistema:compat_avisos'; Id = 'compat_avisos'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Avisos do Assistente de Compatibilidade'; Faco = 'Não aparece mais a pergunta se o programa foi instalado corretamente.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Nome = 'DisablePCA'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'sistema:impressao'; Id = 'impressao'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Impressão pela internet'; Faco = 'O Windows não baixa driver nem imprime pela web.'; Porque = 'Você não imprime, e isso já foi usado em ataques.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Printers'; Nome = 'DisableHTTPPrinting'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Printers'; Nome = 'DisableWebPnPDownload'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'sistema:compat'; Id = 'compat'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Correções para programas antigos'; Faco = 'O Windows não aplica ajustes em programas feitos para versões antigas.'; Porque = ''; Cuidado = 'Se um jogo antigo não abrir, desfaça este item.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Nome = 'DisableEngine'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Nome = 'SbEnable'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'sistema:indexador'; Id = 'indexador'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Regras do indexador'; Faco = 'O indexador para na bateria e com pouco espaço.'; Porque = 'Só faz diferença se a indexação estiver ligada, e eu já desligo.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Nome = 'PreventIndexOnBattery'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Nome = 'PreventRemoteQueries'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Nome = 'PreventIndexingLowDiskSpaceMB'; Tipo = 'DWord'; Valor = 5000; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Nome = 'AlwaysUseAutoLangDetection'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'sistema:assistentes'; Id = 'assistentes'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Assistentes antigos do Explorador'; Faco = 'Tiro os assistentes de publicar na web e pedir fotos.'; Porque = 'Ninguém usa mais, e tirar não muda nada.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Nome = 'NoPublishingWizard'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Nome = 'NoOnlinePrintsWizard'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Nome = 'NoWebServices'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'sistema:criptografia'; Id = 'criptografia'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Criptografia automática do disco'; Faco = 'O Windows não liga a criptografia do SSD sozinho.'; Porque = 'Pode deixar o SSD mais lento.'; Cuidado = 'Sem criptografia, quem roubar o notebook consegue ler os seus arquivos.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SYSTEM\CurrentControlSet\Control\BitLocker'; Nome = 'PreventDeviceEncryption'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'sistema:limpeza'; Id = 'limpeza'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'ajuste'; Nome = 'Limpeza dos arquivos temporários'; Faco = 'O Sensor de Armazenamento do Windows apaga os temporários uma vez por mês.'; Porque = 'SSD quase cheio grava mais devagar.'; Cuidado = 'Não mexe na Lixeira nem na pasta Downloads.'; Rec = $true; Win = 'Ambos'; RotuloSim = 'LIGADA'; RotuloNao = 'PADRÃO'; Valores = @([pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy'; Nome = '01'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = 1; P10 = 0 }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy'; Nome = '04'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy'; Nome = '08'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy'; Nome = '256'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy'; Nome = '32'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy'; Nome = '512'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy'; Nome = '2048'; Tipo = 'DWord'; Valor = 30; Win = 'Ambos'; P11 = 0; P10 = $null }) },
    [pscustomobject]@{ Uid = 'sistema:caminhos'; Id = 'caminhos'; Aba = 'sistema'; Tipo = 'reg'; Estilo = 'ajuste'; Nome = 'Caminhos de arquivo longos'; Faco = 'Programas preparados para isso passam a aceitar caminhos com mais de 260 letras.'; Porque = 'Evita erro em pastas muito fundas, como as de mods e de projetos.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem'; Nome = 'LongPathsEnabled'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = 0; P10 = 0 }) },
    [pscustomobject]@{ Uid = 'seguranca:vacinas'; Id = 'vacinas'; Aba = 'seguranca'; Tipo = 'vacinas'; Estilo = 'ajuste'; Nome = 'Vacina do antivírus sem o Windows Update'; Faco = 'Faço o Defender buscar vacina direto no site da Microsoft, a cada 4 horas.'; Porque = 'Com o Windows Update travado, é o que mantém o antivírus em dia.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = '' },
    [pscustomobject]@{ Uid = 'seguranca:update'; Id = 'update'; Aba = 'seguranca'; Tipo = 'update'; Estilo = 'desliga'; Nome = 'Windows Update'; Faco = 'Travo o Windows Update. Nada baixa, instala nem reinicia sozinho.'; Porque = 'Foi o que você pediu. O botão LIGAR ATUALIZAÇÕES do 2-desfazer.bat destrava quando você quiser.'; Cuidado = 'Sem ele o Windows não recebe correção de segurança, e Loja, Xbox e Minecraft não atualizam. Ligue uma vez por mês.'; Rec = $true; Win = 'Ambos'; RotuloSim = 'TRAVADO'; RotuloNao = 'LIGADO'; Servicos = @([pscustomobject]@{ Nome = 'WaaSMedicSvc'; P11 = 'demand'; P10 = 'demand' }, [pscustomobject]@{ Nome = 'wuauserv'; P11 = 'demand'; P10 = 'demand' }) },
    [pscustomobject]@{ Uid = 'seguranca:drivers'; Id = 'drivers'; Aba = 'seguranca'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Drivers trocados pelo Windows Update'; Faco = 'Mesmo com as atualizações ligadas, o Windows não troca o driver da NVIDIA.'; Porque = 'Evita voltar para um driver de vídeo mais antigo.'; Cuidado = 'Drivers de Wi-Fi, Bluetooth e chipset passam a depender do Lenovo Vantage.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Nome = 'ExcludeWUDriversInQualityUpdate'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'seguranca:assistencia'; Id = 'assistencia'; Aba = 'seguranca'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Acesso remoto ao seu PC'; Faco = 'Ninguém entra no seu PC pela Assistência Remota nem pela Área de Trabalho Remota.'; Porque = 'É proteção, e você não usa.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SYSTEM\CurrentControlSet\Control\Remote Assistance'; Nome = 'fAllowToGetHelp'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = 1; P10 = 1 }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services'; Nome = 'fAllowToGetHelp'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services'; Nome = 'fAllowUnsolicited'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server'; Nome = 'fDenyTSConnections'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = 1; P10 = 1 }) },
    [pscustomobject]@{ Uid = 'seguranca:autorun'; Id = 'autorun'; Aba = 'seguranca'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Programa de pendrive abrindo sozinho'; Faco = 'Nada roda sozinho ao conectar pendrive, disco, celular ou câmera.'; Porque = 'É proteção: vírus de pendrive usa isso.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Nome = 'NoAutorun'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Nome = 'NoDriveTypeAutoRun'; Tipo = 'DWord'; Valor = 255; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer'; Nome = 'NoAutoplayfornonVolume'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'seguranca:adware'; Id = 'adware'; Aba = 'seguranca'; Tipo = 'reg'; Estilo = 'ajuste'; Nome = 'Adware bloqueado pelo Defender'; Faco = 'O Defender também bloqueia programas indesejados, que vêm junto com instaladores.'; Porque = 'É proteção.'; Cuidado = 'Se um mod ou programa conhecido for bloqueado, libere em Segurança do Windows.'; Rec = $true; Win = 'Ambos'; RotuloSim = 'BLOQUEADO'; RotuloNao = 'SÓ AVISA'; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender'; Nome = 'PUAProtection'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'seguranca:antigas'; Id = 'antigas'; Aba = 'seguranca'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Ferramentas antigas usadas em ataques'; Faco = 'Desligo a MSDT e o desligamento do PC pela rede.'; Porque = 'É proteção. A Microsoft já encerrou a MSDT.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\ScriptedDiagnosticsProvider\Policy'; Nome = 'DisableQueryRemoteServer'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WDI\{C295FBBA-FD47-46ac-8BEE-B1715EC634E5}'; Nome = 'ScenarioExecutionEnabled'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Nome = 'DisableShutdownNamedPipe'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'seguranca:reinicio'; Id = 'reinicio'; Aba = 'seguranca'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Reinício no meio do jogo'; Faco = 'Com as atualizações ligadas, o Windows não reinicia com você no PC, nem das 8h às 2h.'; Porque = 'O notebook também não acorda sozinho para atualizar.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; Nome = 'NoAutoRebootWithLoggedOnUsers'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Nome = 'SetActiveHours'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Nome = 'ActiveHoursStart'; Tipo = 'DWord'; Valor = 8; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Nome = 'ActiveHoursEnd'; Tipo = 'DWord'; Valor = 2; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Nome = 'SetActiveHoursMaxRange'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Nome = 'ActiveHoursMaxRange'; Tipo = 'DWord'; Valor = 18; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Nome = 'AUPowerManagement'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'seguranca:versao'; Id = 'versao'; Aba = 'seguranca'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Troca de versão do Windows'; Faco = 'O Windows fica na versão atual e não pula para a próxima sozinho.'; Porque = 'A troca de versão demora e costuma trazer de volta o que foi removido.'; Cuidado = 'Quando a Microsoft encerrar o suporte desta versão, desfaça este item.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Nome = 'TargetReleaseVersion'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Nome = 'ProductVersion'; Tipo = 'String'; Valor = 'versao'; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Nome = 'TargetReleaseVersionInfo'; Tipo = 'String'; Valor = 'versao'; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'seguranca:compartilhar'; Id = 'compartilhar'; Aba = 'seguranca'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Atualizações enviadas para outros PCs'; Faco = 'O seu PC não usa a sua internet para mandar atualização aos outros.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization'; Nome = 'DODownloadMode'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'seguranca:fabricantes'; Id = 'fabricantes'; Aba = 'seguranca'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Programas instalados por aparelhos e pelo site'; Faco = 'Mouse, fone e controle não instalam programa, e ninguém manda instalar pelo site da Loja.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Device Metadata'; Nome = 'PreventDeviceMetadataFromNetwork'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\PushToInstall'; Nome = 'DisablePushToInstall'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'seguranca:arquivar'; Id = 'arquivar'; Aba = 'seguranca'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Jogos e aplicativos parados sendo arquivados'; Faco = 'O Windows não apaga os arquivos do que você usa pouco.'; Porque = 'Assim um jogo da Loja não precisa baixar tudo de novo.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Appx'; Nome = 'AllowAutomaticAppArchiving'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'seguranca:procura'; Id = 'procura'; Aba = 'seguranca'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Procura automática do Windows Update'; Faco = 'O Windows não procura atualização sozinho.'; Porque = 'Com as atualizações ligadas, ele só procura e baixa quando você mandar.'; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; Nome = 'NoAutoUpdate'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'seguranca:avisos_update'; Id = 'avisos_update'; Aba = 'seguranca'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Avisos do Windows Update'; Faco = 'O Windows não avisa que há atualização. O aviso de reinício continua.'; Porque = ''; Cuidado = ''; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Nome = 'SetUpdateNotificationLevel'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }, [pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Nome = 'UpdateNotificationLevel'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'seguranca:driver_novo'; Id = 'driver_novo'; Aba = 'seguranca'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Driver procurado ao conectar aparelho'; Faco = 'O Windows não procura driver na internet para aparelho novo.'; Porque = ''; Cuidado = 'Se um controle ou fone novo não funcionar, desfaça este item, reinicie e conecte de novo.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DriverSearching'; Nome = 'SearchOrderConfig'; Tipo = 'DWord'; Valor = 0; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'seguranca:banda'; Id = 'banda'; Aba = 'seguranca'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Limite de internet para downloads do Windows'; Faco = 'Downloads em segundo plano usam até metade da conexão.'; Porque = ''; Cuidado = 'Também segura o download de jogos da Loja e do Xbox.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization'; Nome = 'DOPercentageMaxBackgroundBandwidth'; Tipo = 'DWord'; Valor = 50; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'seguranca:loja_automatica'; Id = 'loja_automatica'; Aba = 'seguranca'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Atualização automática dos aplicativos da Loja'; Faco = 'Os aplicativos da Loja só atualizam quando você manda.'; Porque = ''; Cuidado = 'Para atualizar Minecraft e outros, ligue as atualizações e procure por elas dentro da Loja.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SOFTWARE\Policies\Microsoft\WindowsStore'; Nome = 'AutoDownload'; Tipo = 'DWord'; Valor = 2; Win = 'Ambos'; P11 = $null; P10 = $null }) },
    [pscustomobject]@{ Uid = 'seguranca:bios'; Id = 'bios'; Aba = 'seguranca'; Tipo = 'reg'; Estilo = 'desliga'; Nome = 'Programas instalados pela BIOS'; Faco = 'O Windows não roda mais o programa que o fabricante guarda na placa-mãe (WPBT).'; Porque = 'Impede que programas removidos voltem sozinhos.'; Cuidado = 'Rastreador antifurto instalado pela BIOS também para.'; Rec = $true; Win = 'Ambos'; RotuloSim = ''; RotuloNao = ''; Valores = @([pscustomobject]@{ Caminho = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager'; Nome = 'DisableWpbtExecution'; Tipo = 'DWord'; Valor = 1; Win = 'Ambos'; P11 = $null; P10 = $null }) }
)) {
    if ($itemFixo.Uid -eq 'seguranca:versao') {
        foreach ($valorVersao in $itemFixo.Valores) {
            if ($valorVersao.Nome -eq 'ProductVersion') { $valorVersao.Valor = $nomeWindows }
            if ($valorVersao.Nome -eq 'TargetReleaseVersionInfo') { $valorVersao.Valor = $versaoWindows }
        }
    }
    [void]$itens.Add($itemFixo)
}
$abas = @(
    [pscustomobject]@{ Id = 'desempenho'; Nome = 'Desempenho'; Descricao = 'O que ajuda o jogo de verdade. Cada item diz se o ganho foi medido no meu teste, publicado por outra pessoa ou se é só conforto.' },
    [pscustomobject]@{ Id = 'fundo'; Nome = 'Segundo plano'; Descricao = 'Programas do Windows que ficam abertos sem você pedir. É daqui que sai quase todo o ganho de memória.' },
    [pscustomobject]@{ Id = 'inicio'; Nome = 'Abre com o Windows'; Descricao = 'Programas que abrem sozinhos quando você liga o PC. Eles continuam instalados e funcionam normal quando você abrir.' },
    [pscustomobject]@{ Id = 'propaganda'; Nome = 'Propaganda'; Descricao = 'Anúncios, sugestões e aplicativos que o Windows instala sozinho.' },
    [pscustomobject]@{ Id = 'avisos'; Nome = 'Avisos e janelas'; Descricao = 'O que aparece na frente do jogo. Alertas de vírus e do firewall continuam.' },
    [pscustomobject]@{ Id = 'telemetria'; Nome = 'Telemetria'; Descricao = 'Coleta de dados. Não aumenta os quadros, mas tira trabalho do disco e do processador quando o PC está parado.' },
    [pscustomobject]@{ Id = 'permissoes'; Nome = 'Permissões'; Descricao = 'O que os aplicativos da Loja podem acessar. Jogos, OBS, Brave e programas comuns não mudam.' },
    [pscustomobject]@{ Id = 'servicos'; Nome = 'Serviços'; Descricao = 'Programas que o Windows deixa rodando escondidos. Desligado aqui fica travado: nem o Windows liga de volta.' },
    [pscustomobject]@{ Id = 'apps'; Nome = 'Aplicativos'; Descricao = 'Aplicativos que vêm com o Windows. Loja, Calculadora, Fotos, Paint e Bloco de Notas ficam.' },
    [pscustomobject]@{ Id = 'edge'; Nome = 'Edge'; Descricao = 'Deixa o Edge fora do caminho. Ele continua instalado, porque o Windows não deixa tirar no Brasil.' },
    [pscustomobject]@{ Id = 'conta'; Nome = 'Conta e nuvem'; Descricao = 'Ligação com a conta Microsoft, o OneDrive, o celular e a localização.' },
    [pscustomobject]@{ Id = 'barra'; Nome = 'Barra e menus'; Descricao = 'Aparência da barra de tarefas, do menu Iniciar e do Explorador. Não muda os jogos.' },
    [pscustomobject]@{ Id = 'sistema'; Nome = 'Sistema'; Descricao = 'Ferramentas antigas, diagnósticos e tarefas de recursos que você não usa.' },
    [pscustomobject]@{ Id = 'seguranca'; Nome = 'Atualizações e segurança'; Descricao = 'A trava do Windows Update e o que mantém o PC protegido com ela.' }
)
$chavesCopia = @('HKLM\SOFTWARE\Policies', 'HKCU\SOFTWARE\Policies', 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies', 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies', 'HKLM\SOFTWARE\Microsoft\OneDrive', 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager', 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced', 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\UserProfileEngagement', 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\AdvertisingInfo', 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Privacy', 'HKCU\SOFTWARE\Microsoft\InputPersonalization', 'HKCU\SOFTWARE\Microsoft\Siuf', 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Notifications\Settings', 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\SmartActionPlatform', 'HKCU\SOFTWARE\Microsoft\GameBar', 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects', 'HKCU\SOFTWARE\Microsoft\Windows\DWM', 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\GameDVR', 'HKCU\SOFTWARE\Microsoft\DirectX\UserGpuPreferences', 'HKCU\Control Panel\Mouse', 'HKLM\SYSTEM\CurrentControlSet\Control\PriorityControl', 'HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers', 'HKLM\SYSTEM\CurrentControlSet\Control\Terminal Server', 'HKLM\SYSTEM\CurrentControlSet\Control\Remote Assistance', 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management', 'HKLM\SYSTEM\CurrentControlSet\Control\BitLocker', 'HKLM\SYSTEM\CurrentControlSet\Control\FileSystem', 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Serialize', 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved', 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved', 'HKLM\SYSTEM\CurrentControlSet\Control\Power', 'HKCU\Control Panel\Accessibility\Keyboard Response', 'HKCU\Control Panel\Accessibility\StickyKeys', 'HKCU\Control Panel\Accessibility\ToggleKeys', 'HKCU\Control Panel\Desktop', 'HKCU\Control Panel\International\User Profile', 'HKCU\Software\Microsoft\Input\TIPC', 'HKCU\Software\Microsoft\Multimedia\Audio', 'HKCU\Software\Microsoft\Personalization\Settings', 'HKCU\Software\Microsoft\Speech_OneCore\Settings\OnlineSpeechPrivacy', 'HKCU\Software\Microsoft\Windows\CurrentVersion\CDP', 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\AutoplayHandlers', 'HKCU\Software\Microsoft\Windows\CurrentVersion\Search', 'HKCU\Software\Microsoft\Windows\CurrentVersion\SearchSettings', 'HKCU\Software\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy', 'HKCU\Software\Microsoft\Windows\CurrentVersion\SystemSettings\AccountNotifications', 'HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize', 'HKCU\System\GameConfigStore', 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile', 'HKLM\SYSTEM\CurrentControlSet\Control\FeatureManagement\Overrides\8\1694661260', 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager')
$protegidos = @('bthserv', 'BthAvctpSvc', 'BTAGService', 'BthHFSrv', 'BluetoothUserService*', 'DeviceAssociationService', 'DeviceAssociationBrokerSvc*', 'DevicePickerUserSvc*', 'DevicesFlowUserSvc*', 'RmSvc', 'Audiosrv', 'AudioEndpointBuilder', 'XblAuthManager', 'XblGameSave', 'XboxNetApiSvc', 'XboxGipSvc', 'GamingServices', 'GamingServicesNet', 'InstallService', 'ClipSVC', 'AppXSvc', 'LicenseManager', 'wlidsvc', 'TokenBroker', 'iphlpsvc', 'Dhcp', 'Dnscache', 'NlaSvc', 'netprofm', 'nsi', 'WlanSvc', 'Wcmsvc', 'CaptureService*', 'mpssvc', 'BFE', 'WinDefend', 'SecurityHealthService', 'wscsvc', 'BITS', 'DoSvc', 'W32Time', 'tzautoupdate', 'Schedule', 'EventLog', 'Winmgmt', 'CryptSvc', 'StateRepository', 'RpcSs')
$appsProtegidos = @('Microsoft.WindowsStore*', 'Microsoft.StorePurchaseApp*', 'Microsoft.DesktopAppInstaller*', 'Microsoft.SecHealthUI*', 'Microsoft.Windows.SecHealthUI*', 'Microsoft.UI.Xaml*', 'Microsoft.VCLibs*', 'Microsoft.NET.Native*', 'Microsoft.Services.Store*', 'Microsoft.WindowsAppRuntime*', 'Microsoft.WinAppRuntime*', 'MicrosoftWindows.Client.*', 'Microsoft.Windows.ShellExperienceHost*', 'Microsoft.Windows.StartMenuExperienceHost*', 'Microsoft.Windows.Search*', 'Microsoft.AAD.BrokerPlugin*', 'Microsoft.AccountsControl*', 'Microsoft.Windows.CloudExperienceHost*', 'Microsoft.LockApp*', 'Microsoft.XboxIdentityProvider*', 'Microsoft.XboxGameCallableUI*', 'Microsoft.GamingServices*', 'Microsoft.Windows.Photos*', 'Microsoft.Windows.Peop*', 'Microsoft.HEIFImageExtension*', 'Microsoft.HEVCVideoExtension*', 'Microsoft.VP9VideoExtensions*', 'Microsoft.WebpImageExtension*', 'Microsoft.RawImageExtension*', 'Microsoft.AV1VideoExtension*', 'Microsoft.MPEG2VideoExtension*', 'Microsoft.WebMediaExtensions*', 'Microsoft.AVCEncoderVideoExtension*', 'Microsoft.WindowsNotepad*', 'Microsoft.Paint*', 'Microsoft.MSPaint*', 'Microsoft.ScreenSketch*', 'Microsoft.WindowsCalculator*', 'Microsoft.WindowsTerminal*', 'Microsoft.MicrosoftEdge*', 'Microsoft.MicrosoftEdgeDevToolsClient*', 'Microsoft.AsyncTextService*', 'Microsoft.BioEnrollment*', 'Microsoft.CredDialogHost*', 'Microsoft.ECApp*', 'Microsoft.Win32WebViewHost*', 'Microsoft.Windows.NarratorQuickStart*', 'Microsoft.Windows.ParentalControls*', 'Microsoft.Windows.PeopleExperienceHost*', 'Microsoft.Windows.PinningConfirmationDialog*', 'Microsoft.Windows.XGpuEjectDialog*', 'Microsoft.XboxGameOverlay*', 'NcsiUwpApp*', 'Microsoft.Windows.AppResolverUX*', 'Microsoft.Windows.CapturePicker*', 'Microsoft.Windows.ContentDeliveryManager*', 'windows.immersivecontrolpanel*', 'c5e2524a-ea46-4f67-841f-6a9465d9d515*', 'E2A4F912-2574-4A75-9BB0-0D023378592B*', 'F46D4000-FD22-4DB4-AC8E-4E1DDDE828FE*')
$appsLiberados = @('MicrosoftWindows.Client.WebExperience', 'Microsoft.WidgetsPlatformRuntime', 'Microsoft.XboxGameOverlay')
$guardarAntes = @('Microsoft.WidgetsPlatformRuntime')
$pacoteDoCopilot = 'Microsoft.MicrosoftOfficeHub'
$linksDaGameBar = @('ms-gamebar', 'ms-gamebarservices', 'ms-gamingoverlay')
$arquivoGuardado = Join-Path $pasta 'estado-original.xml'
$arquivoEscolhas = Join-Path $pasta 'mantidos.xml'
$arquivoLiberadosAntigo = 'C:\backup-reg\servicos-liberados.xml'
$arquivoServicosAntigo = 'C:\backup-reg\servicos-estado-original.xml'
$chaveArquivos = 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem'
$chaveBusca = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\SearchSettings'
$arrastados = @{
    'fundo:busca_web' = @(@($chaveBusca, 'IsAADCloudSearchEnabled'), @($chaveBusca, 'IsMSACloudSearchEnabled'))
    'propaganda:sugeridos' = @(, @('HKCU:\Software\Microsoft\Windows\CurrentVersion\DesktopSpotlight\Settings', 'EnabledState'))
}
$chaveRun = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$chaveEnergia = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power'
$chaveOverlay = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes'
$chaveJanela = 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences'
$valorJanela = 'DirectXUserGlobalSettings'
$chaveClassico = 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}'
$planoEquilibrado = '381b4222-f694-41f0-9685-ff5bb260df2e'
$planoAltoDesempenho = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'
$planoCriadoAntigo = 'e7a6a6b2-ed43-414d-a35c-deb32e138253'
$planosMaximos = @('e9a42b02-d5df-448d-aa00-03f14749eb61', $planoCriadoAntigo)
$overlayMelhorDesempenho = 'ded574b5-45a0-4f42-8737-46345c09c238'
$sddlTrava = 'D:P(A;CI;KR;;;SY)(A;CI;0x60019;;;BA)(A;CI;KR;;;BU)(A;CI;KR;;;AC)(A;CI;KR;;;OW)'
$sddlTemporario = 'D:P(A;CI;KA;;;BA)(A;CI;KA;;;SY)(A;CI;KR;;;BU)(A;CI;KR;;;AC)'
$sddlHerdar = 'D:AI'
$privilegios = @{ Tentado = $false; Ok = $false; Detalhe = '' }
$memoria = @{ Guardado = $null; Escolhas = $null; Tarefas = $null; Instalados = $null; Antigo = $null }
$loja = @{ Aberta = $false; Situacao = ''; WingetTentado = $false; WingetPedido = $false; WingetBaixado = $false; Antes = $null }
$siteDoWinget = 'https://github.com/microsoft/winget-cli/releases/latest/download/'
$wingetRecusado = -1978335138
$wingetNaoAchou = -1978335212
function CarregarXml([string]$arquivo) {
    if (-not (Test-Path -LiteralPath $arquivo)) { return @{} }
    try {
        $e = Import-Clixml -LiteralPath $arquivo -ErrorAction Stop
        if ($e -is [hashtable]) { return $e }
        throw 'formato inesperado'
    } catch {
        $copia = [System.IO.Path]::GetFileNameWithoutExtension($arquivo) + '-ilegivel-' + $carimbo + '.xml'
        try { Rename-Item -LiteralPath $arquivo -NewName $copia -ErrorAction Stop } catch { }
        Aviso ('O arquivo ' + $arquivo + ' estava ilegível e foi guardado como ' + $copia + '.') 'Yellow'
        return @{}
    }
}
function SalvarXml($dados, [string]$arquivo) {
    $provisorio = $arquivo + '.novo'
    try {
        $dados | Export-Clixml -LiteralPath $provisorio -Depth 8 -ErrorAction Stop
        $conferido = Import-Clixml -LiteralPath $provisorio -ErrorAction Stop
        if ($conferido -isnot [hashtable] -or $conferido.Count -ne $dados.Count) { throw 'a cópia gravada não confere' }
        Move-Item -LiteralPath $provisorio -Destination $arquivo -Force -ErrorAction Stop
        return $true
    } catch {
        Aviso ('Não consegui guardar ' + $arquivo + ': ' + $_.Exception.Message) 'Red'
        return $false
    }
}
function Guardado([string]$parte) {
    if ($null -eq $memoria.Guardado) { $memoria.Guardado = CarregarXml $arquivoGuardado }
    if (-not $memoria.Guardado.ContainsKey($parte)) { $memoria.Guardado[$parte] = @{} }
    return $memoria.Guardado[$parte]
}
function SalvarGuardado {
    if ($null -eq $memoria.Guardado) { return $true }
    return (SalvarXml $memoria.Guardado $arquivoGuardado)
}
function Escolhas {
    if ($null -eq $memoria.Escolhas) { $memoria.Escolhas = CarregarXml $arquivoEscolhas }
    return $memoria.Escolhas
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
function NumeroDword($valor) {
    $n = [long]$valor
    if ($n -gt 2147483647) { $n = $n - 4294967296 }
    return [int]$n
}
function MesmoValor($lido, $valor) {
    if (-not $lido.Existia) { return $false }
    if ([string]$lido.Tipo -eq 'DWord' -and [string]$valor -match '^-?\d+$') { return ((NumeroDword $lido.Valor) -eq (NumeroDword $valor)) }
    if ([string]$lido.Tipo -eq 'Binary') { return ((@($lido.Valor) -join ',') -eq (@($valor) -join ',')) }
    return ([string]$lido.Valor -eq [string]$valor)
}
function TextoValor($lido) {
    if (-not $lido.Existia) { return 'não existia' }
    if ([string]$lido.Tipo -eq 'Binary') { return 'valor binário' }
    if ([string]$lido.Valor -eq '') { return 'vazio' }
    return [string]$lido.Valor
}
function CaminhoCurto([string]$caminho) {
    return ($caminho -replace ':', '')
}
function GravarRegistro([string]$caminho, [string]$nome, [string]$tipo, $valor) {
    $erros = New-Object System.Collections.ArrayList
    if ($tipo -eq 'DWord') { $valor = NumeroDword $valor }
    if ($tipo -eq 'Binary') { $valor = [byte[]]@($valor) }
    try {
        if (-not (Test-Path -LiteralPath $caminho)) { New-Item -Path $caminho -Force -ErrorAction Stop | Out-Null }
        New-ItemProperty -LiteralPath $caminho -Name $nome -PropertyType $tipo -Value $valor -Force -ErrorAction Stop | Out-Null
    } catch { [void]$erros.Add($_.Exception.Message) }
    if (MesmoValor (LerValorReg $caminho $nome) $valor) { return '' }
    $tiposReg = @{ 'DWord' = 'REG_DWORD'; 'String' = 'REG_SZ'; 'ExpandString' = 'REG_EXPAND_SZ' }
    if ($tiposReg.ContainsKey($tipo)) {
        $dadosReg = [string]$valor
        if ($tipo -eq 'DWord' -and $valor -lt 0) { $dadosReg = [string]([long]$valor + 4294967296) }
        $codigo = -1
        try { & reg.exe add (CaminhoCurto $caminho) /v $nome /t $tiposReg[$tipo] /d $dadosReg /f 2>&1 | Out-Null; $codigo = $LASTEXITCODE } catch { }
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
    try { & reg.exe delete (CaminhoCurto $caminho) /v $nome /f 2>&1 | Out-Null; $codigo = $LASTEXITCODE } catch { }
    if (-not (LerValorReg $caminho $nome).Existia) { return '' }
    [void]$erros.Add('reg.exe código ' + $codigo)
    return (@($erros) -join ' | ')
}
function GuardarReg([string]$caminho, [string]$nome, $lido) {
    $parte = Guardado 'registro'
    $id = $caminho + '|' + $nome
    if ($parte.ContainsKey($id)) { return }
    $parte[$id] = [pscustomobject]@{ Caminho = $caminho; Nome = $nome; Existia = [bool]$lido.Existia; Valor = $lido.Valor; Tipo = [string]$lido.Tipo }
}
function OriginalReg([string]$caminho, [string]$nome) {
    $parte = Guardado 'registro'
    $id = $caminho + '|' + $nome
    if ($parte.ContainsKey($id)) { return $parte[$id] }
    return $null
}
function DefinirValor([string]$caminho, [string]$nome, [string]$tipo, $valor) {
    $antes = LerValorReg $caminho $nome
    GuardarReg $caminho $nome $antes
    if (MesmoValor $antes $valor) { return (Resposta 'ja' '') }
    $erro = GravarRegistro $caminho $nome $tipo $valor
    if ($erro) {
        if (AdiarParaGrupo $caminho $nome $tipo $valor) { return (Resposta 'ok' '') }
        Detalhe ('não consegui gravar ' + $nome + ': ' + $erro)
        return (Resposta 'falha' ($nome + ': ' + $erro))
    }
    Detalhe ($nome + ': ' + (TextoValor $antes) + ' -> ' + [string]$valor + '   (' + (CaminhoCurto $caminho) + ')')
    return (Resposta 'ok' '')
}
function VoltarValor([string]$caminho, [string]$nome, [string]$tipo, $aplicado, $padrao, [bool]$exato) {
    $agora = LerValorReg $caminho $nome
    $original = OriginalReg $caminho $nome
    $alvo = [pscustomobject]@{ Existia = $false; Valor = $null; Tipo = $tipo }
    if ($exato) {
        if ($null -eq $original) { return (Resposta 'ja' '') }
        $alvo = $original
    } elseif ($null -ne $original -and -not (MesmoValor $original $aplicado)) {
        $alvo = $original
    } elseif ($null -ne $padrao) {
        $alvo = [pscustomobject]@{ Existia = $true; Valor = $padrao; Tipo = $tipo }
    }
    if (-not $alvo.Existia) {
        if (-not $agora.Existia) { return (Resposta 'ja' '') }
        $erro = RemoverRegistro $caminho $nome
        if ($erro) {
            if (AdiarParaGrupo $caminho $nome $tipo $aplicado) { return (Resposta 'ok' '') }
            Detalhe ('não consegui apagar ' + $nome + ': ' + $erro)
            return (Resposta 'falha' ($nome + ': ' + $erro))
        }
        Detalhe ($nome + ': ' + (TextoValor $agora) + ' -> apagado, que é o padrão do Windows')
        return (Resposta 'ok' '')
    }
    if (MesmoValor $agora $alvo.Valor) { return (Resposta 'ja' '') }
    $erro = GravarRegistro $caminho $nome ([string]$alvo.Tipo) $alvo.Valor
    if ($erro) {
        if (AdiarParaGrupo $caminho $nome $tipo $aplicado) { return (Resposta 'ok' '') }
        Detalhe ('não consegui voltar ' + $nome + ': ' + $erro)
        return (Resposta 'falha' ($nome + ': ' + $erro))
    }
    Detalhe ($nome + ': ' + (TextoValor $agora) + ' -> ' + (TextoValor $alvo))
    return (Resposta 'ok' '')
}
function ValoresDoItem($item) {
    $lista = New-Object System.Collections.ArrayList
    foreach ($v in $item.Valores) {
        if ($v.Win -eq 'Win11' -and -not $ehWin11) { continue }
        if ($v.Win -eq 'Win10' -and $ehWin11) { continue }
        [void]$lista.Add($v)
    }
    return ,$lista
}
function EstadoReg($item) {
    $valores = ValoresDoItem $item
    if ($valores.Count -eq 0) { return 'naoexiste' }
    $aplicados = 0
    foreach ($v in $valores) { if (MesmoValor (LerValorReg $v.Caminho $v.Nome) $v.Valor) { $aplicados++ } }
    if ($aplicados -eq $valores.Count) { return 'desligado' }
    if ($aplicados -eq 0) { return 'ligado' }
    return 'parcial'
}
function FecharRespostas($respostas) {
    $codigo = ResumirRespostas $respostas
    if ($codigo -eq 'falha') { return (Resposta 'falha' ((@($respostas | Where-Object { $_.Codigo -eq 'falha' } | ForEach-Object { $_.Texto })) -join ' | ')) }
    return (Resposta $codigo '')
}
function GuardarArrastados($item) {
    foreach ($a in @($arrastados[[string]$item.Uid])) { if ($a) { GuardarReg $a[0] $a[1] (LerValorReg $a[0] $a[1]) } }
}
function VoltarArrastados($item) {
    foreach ($a in @($arrastados[[string]$item.Uid])) {
        if (-not $a) { continue }
        $original = OriginalReg $a[0] $a[1]
        if ($null -eq $original) { continue }
        $agora = LerValorReg $a[0] $a[1]
        if (-not $original.Existia) { if ($agora.Existia) { [void](RemoverRegistro $a[0] $a[1]) }; continue }
        if (-not (MesmoValor $agora $original.Valor)) { [void](GravarRegistro $a[0] $a[1] ([string]$original.Tipo) $original.Valor) }
    }
}
function AplicarReg($item) {
    GuardarArrastados $item
    $respostas = New-Object System.Collections.ArrayList
    foreach ($v in (ValoresDoItem $item)) { [void]$respostas.Add((DefinirValor $v.Caminho $v.Nome $v.Tipo $v.Valor)) }
    $r = FecharRespostas $respostas
    if ($r.Codigo -eq 'ok') {
        if ($item.Id -eq 'mouse') { AplicarMouseAgora } else { $estadoRun.Reiniciar = $true }
    }
    return $r
}
function VoltarReg($item, [bool]$exato) {
    $respostas = New-Object System.Collections.ArrayList
    foreach ($v in (ValoresDoItem $item)) {
        $padrao = $v.P10
        if ($ehWin11) { $padrao = $v.P11 }
        [void]$respostas.Add((VoltarValor $v.Caminho $v.Nome $v.Tipo $v.Valor $padrao $exato))
    }
    VoltarArrastados $item
    $r = FecharRespostas $respostas
    if ($r.Codigo -eq 'ok') {
        if ($item.Id -eq 'mouse') { AplicarMouseAgora } else { $estadoRun.Reiniciar = $true }
    }
    return $r
}
function AplicarMouseAgora {
    try {
        if ($null -eq ('OtimJogos.Mouse' -as [type])) { Add-Type -Namespace OtimJogos -Name Mouse -MemberDefinition '[DllImport("user32.dll")] public static extern bool SystemParametersInfo(int a, int b, int[] c, int d);' -ErrorAction Stop }
        $mouse = Get-ItemProperty -LiteralPath 'HKCU:\Control Panel\Mouse' -ErrorAction Stop
        [void][OtimJogos.Mouse]::SystemParametersInfo(4, 0, [int[]]([int]$mouse.MouseThreshold1, [int]$mouse.MouseThreshold2, [int]$mouse.MouseSpeed), 3)
    } catch { }
}
$pendentes = New-Object System.Collections.ArrayList
$gpoCse = '{35378EAC-683F-11D2-A89A-00C04FBBCFA2}'
$gpoFerramenta = @{ 'Machine' = '{D02B1F72-3407-48AE-BA88-E8213C6761F1}'; 'User' = '{D02B1F73-3407-48AE-BA88-E8213C6761F1}' }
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
function AdiarParaGrupo([string]$caminho, [string]$nome, [string]$tipo, $valor) {
    if (-not (EhCaminhoPolitica $caminho)) { return $false }
    [void]$pendentes.Add([pscustomobject]@{ Caminho = $caminho; Nome = $nome; Tipo = $tipo; Valor = $valor })
    Detalhe ('o Windows não deixa mudar ' + $nome + ' direto. Faço no fim, pela Política de Grupo')
    return $true
}
function SoFaltaReiniciar($item) {
    if ($item.Tipo -ne 'reg') { return $false }
    $mapa = MapaGrupoLocal
    foreach ($v in (ValoresDoItem $item)) {
        if (MesmoValor (LerValorReg $v.Caminho $v.Nome) $v.Valor) { continue }
        if (-not (EhCaminhoPolitica ([string]$v.Caminho))) { return $false }
        $id = IdGpo $v.Caminho $v.Nome
        if (-not $mapa.ContainsKey($id) -or -not (MesmosDados $mapa[$id] $v)) { return $false }
    }
    return $true
}
function FecharPendentes($lista, $resultados) {
    foreach ($item in $lista) {
        if ($item.Tipo -ne 'reg') { continue }
        $presa = $false
        foreach ($v in (ValoresDoItem $item)) {
            foreach ($p in $pendentes) { if ($p.Caminho -eq $v.Caminho -and $p.Nome -eq $v.Nome -and (MesmoValor (LerValorReg $v.Caminho $v.Nome) $v.Valor)) { $presa = $true } }
        }
        if (-not $presa) { continue }
        $resultados[$item.Uid] = 'falha'
        $motivos[$item.Uid] = 'o Windows só solta isto depois de reiniciar'
        $estadoRun.Reiniciar = $true
    }
    $pendentes.Clear()
}
function CopiarGrupoLocal {
    $destino = Join-Path $pasta ('grupolocal-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
    $raiz = PastaGrupoLocal
    try {
        New-Item -ItemType Directory -Force -Path $destino -ErrorAction Stop | Out-Null
        foreach ($par in @(@('gpt.ini', 'gpt.ini'), @('Machine\Registry.pol', 'Machine-Registry.pol'), @('User\Registry.pol', 'User-Registry.pol'))) {
            $origem = Join-Path $raiz $par[0]
            if (Test-Path -LiteralPath $origem) { Copy-Item -LiteralPath $origem -Destination (Join-Path $destino $par[1]) -Force -ErrorAction Stop }
        }
    } catch { Detalhe ('cópia da Política de Grupo não gravada: ' + $_.Exception.Message) }
}
function RodarGpupdate {
    foreach ($vez in @(1, 2)) {
        $codigo = -1
        try { @('N', 'N') | & gpupdate.exe /force 2>&1 | Out-Null; $codigo = $LASTEXITCODE } catch { }
        if ($codigo -eq 0) { Detalhe 'políticas do Windows atualizadas (gpupdate)'; return }
        if ($vez -eq 1) { Start-Sleep -Seconds 3 }
    }
    Detalhe ('o gpupdate terminou com o código ' + $codigo + '; reiniciar resolve')
    $estadoRun.Reiniciar = $true
}
function CopiasDoGrupoLocal([string]$id) {
    $parte = Guardado 'grupolocal'
    if ($parte.ContainsKey($id)) { return @($parte[$id] | Where-Object { $null -ne $_ }) }
    $antigo = GrupoLocalAntigo
    if ($antigo.ContainsKey($id)) { return @($antigo[$id].Originais | Where-Object { $null -ne $_ }) }
    return @()
}
function EntradaDaCopia($o) {
    return [pscustomobject]@{ Chave = [string]$o.Chave; Nome = [string]$o.Nome; Tipo = [uint32]$o.Tipo; Dados = [Convert]::FromBase64String([string]$o.Dados) }
}
function AcertarGrupoLocal($valores, [bool]$aplicar, [bool]$exato) {
    $politicas = @($valores | Where-Object { $null -ne $_ -and (EhCaminhoPolitica ([string]$_.Caminho)) })
    if ($politicas.Count -eq 0) { return }
    $mapa = MapaGrupoLocal
    $presos = New-Object System.Collections.ArrayList
    foreach ($v in $politicas) {
        $id = IdGpo $v.Caminho $v.Nome
        $minha = ($mapa.ContainsKey($id) -and (MesmosDados $mapa[$id] $v))
        if ($aplicar) {
            if ((MesmoValor (LerValorReg $v.Caminho $v.Nome) $v.Valor) -and ($minha -or -not $mapa.ContainsKey($id))) { continue }
        } elseif (-not $minha) { continue }
        [void]$presos.Add($v)
    }
    if ($presos.Count -eq 0) { return }
    Titulo 'Política de Grupo do Windows'
    Aviso ('O que faço: ' + $presos.Count + (Flexao $presos.Count ' ajuste só vale' ' ajustes só valem') + ' se eu mudar também na Política de Grupo, a lista oficial de regras do Windows. Pode levar um minuto.') 'DarkCyan'
    CopiarGrupoLocal
    $parte = Guardado 'grupolocal'
    $raiz = PastaGrupoLocal
    $mudadas = New-Object System.Collections.ArrayList
    foreach ($secao in @('Machine', 'User')) {
        $daSecao = @($presos | Where-Object { (SecaoGpo $_.Caminho) -eq $secao })
        if ($daSecao.Count -eq 0) { continue }
        $arquivo = Join-Path $raiz ($secao + '\Registry.pol')
        try {
            $entradas = PolLer $arquivo
            foreach ($v in $daSecao) {
                $chave = ([string]$v.Caminho) -replace '^HK(LM|CU):\\', ''
                $id = IdGpo $v.Caminho $v.Nome
                $velhas = @($entradas | Where-Object { EntradaDoValor $_ $chave ([string]$v.Nome) })
                if ($aplicar -and -not $parte.ContainsKey($id)) { $parte[$id] = @($velhas | ForEach-Object { [pscustomobject]@{ Chave = [string]$_.Chave; Nome = [string]$_.Nome; Tipo = [int]$_.Tipo; Dados = [Convert]::ToBase64String([byte[]]$_.Dados) } }) }
                foreach ($x in $velhas) { [void]$entradas.Remove($x) }
                if ($aplicar) { [void]$entradas.Add([pscustomobject]@{ Chave = $chave; Nome = [string]$v.Nome; Tipo = [uint32](TipoPol $v.Tipo); Dados = (DadosPol $v.Tipo $v.Valor) }) }
                else { foreach ($o in (CopiasDoGrupoLocal $id)) { $antiga = EntradaDaCopia $o; if (-not (MesmosDados $antiga $v)) { [void]$entradas.Add($antiga) } } }
            }
            PolGravar $arquivo $entradas
            [void]$mudadas.Add($secao)
        } catch { Aviso ('[NÃO CONSEGUI] A Política de Grupo não mudou: ' + $_.Exception.Message) 'Red' }
    }
    if ($mudadas.Count -eq 0) { return }
    try { GptAtualizar @($mudadas) } catch { Detalhe ('gpt.ini não atualizado: ' + $_.Exception.Message) }
    RodarGpupdate
    foreach ($v in $presos) {
        if ($aplicar) { if (-not (MesmoValor (LerValorReg $v.Caminho $v.Nome) $v.Valor)) { [void](GravarRegistro $v.Caminho $v.Nome $v.Tipo $v.Valor) }; continue }
        $padrao = $v.P10
        if ($ehWin11) { $padrao = $v.P11 }
        [void](VoltarValor $v.Caminho $v.Nome $v.Tipo $v.Valor $padrao $exato)
    }
    Aviso '[PRONTO]' 'Green'
}
function DesfazerGrupoLocal {
    $ids = @(@((Guardado 'grupolocal').Keys) + @((GrupoLocalAntigo).Keys) | Where-Object { $_ } | Select-Object -Unique)
    if ($ids.Count -eq 0) { return }
    Titulo 'Política de Grupo do Windows'
    Aviso 'O que faço: devolvo as regras da Política de Grupo que os meus programas mudaram.' 'DarkCyan'
    CopiarGrupoLocal
    $raiz = PastaGrupoLocal
    $mudadas = New-Object System.Collections.ArrayList
    foreach ($secao in @('Machine', 'User')) {
        $arquivo = Join-Path $raiz ($secao + '\Registry.pol')
        $daSecao = @($ids | Where-Object { ([string]$_).StartsWith($secao + '|', [System.StringComparison]::OrdinalIgnoreCase) })
        if ($daSecao.Count -eq 0 -or -not (Test-Path -LiteralPath $arquivo)) { continue }
        try {
            $entradas = PolLer $arquivo
            foreach ($id in $daSecao) {
                $p = ([string]$id) -split '\|', 3
                foreach ($x in @($entradas | Where-Object { EntradaDoValor $_ $p[1] $p[2] })) { [void]$entradas.Remove($x) }
                foreach ($o in (CopiasDoGrupoLocal $id)) { [void]$entradas.Add((EntradaDaCopia $o)) }
            }
            PolGravar $arquivo $entradas
            [void]$mudadas.Add($secao)
        } catch { Aviso ('[NÃO CONSEGUI] A Política de Grupo não mudou: ' + $_.Exception.Message) 'Red' }
    }
    if ($mudadas.Count -eq 0) { return }
    try { GptAtualizar @($mudadas) } catch { Detalhe ('gpt.ini não atualizado: ' + $_.Exception.Message) }
    RodarGpupdate
    Aviso '[PRONTO]' 'Green'
}
$mapaAntigo = @{
    'app:bingnews' = 'apps:noticias'
    'app:bingweather' = 'apps:noticias'
    'app:builder3d' = 'apps:antigos'
    'app:clipchamp' = 'apps:clipchamp'
    'app:copilot' = 'apps:copilot'
    'app:cortana' = 'apps:antigos'
    'app:devhome' = 'apps:devhome'
    'app:feedback' = 'apps:comentarios'
    'app:gethelp' = 'apps:ajuda'
    'app:getstarted' = 'apps:ajuda'
    'app:mail' = 'apps:outlook'
    'app:maps' = 'apps:antigos'
    'app:media' = 'apps:midia'
    'app:mixedreality' = 'apps:antigos'
    'app:officehub' = 'apps:office'
    'app:onedrive' = 'apps:onedrive'
    'app:onenote' = 'apps:antigos'
    'app:people' = 'apps:antigos'
    'app:phonelink' = 'apps:celular'
    'app:powerautomate' = 'apps:automate'
    'app:print3d' = 'apps:antigos'
    'app:quickassist' = 'apps:remota'
    'app:skype' = 'apps:antigos'
    'app:solitaire' = 'apps:paciencia'
    'app:soundrec' = 'apps:gravador'
    'app:teams' = 'apps:teams'
    'app:todos' = 'apps:todo'
    'app:viewer3d' = 'apps:3d'
    'app:wallet' = 'apps:antigos'
    'app:xbox' = 'apps:xbox'
    'edge:atalhos' = 'edge:atalhos'
    'edge:inicio' = 'edge:atalhos'
    'jogo:gravacao' = 'desempenho:gravacao'
    'jogo:hags' = 'desempenho:hags'
    'jogo:janela' = 'desempenho:janela'
    'jogo:memoria' = 'desempenho:memoria'
    'jogo:modojogo' = 'desempenho:modojogo'
    'jogo:mouse' = 'desempenho:mouse'
    'jogo:plano' = 'desempenho:energia'
    'jogo:prioridade' = 'desempenho:prioridade'
    'jogo:remoto' = 'seguranca:assistencia'
    'jogo:trim' = 'desempenho:trim'
    'jogo:visual' = 'desempenho:visual'
    'reg:abrir_inicio' = 'barra:este_pc'
    'reg:achar_dispositivo' = 'conta:achar'
    'reg:acoes_copiar' = 'avisos:sugestoes'
    'reg:adicionados' = 'barra:mais_usados'
    'reg:amostragem_api' = 'telemetria:programas'
    'reg:animacao_login' = 'barra:login'
    'reg:animacoes' = 'desempenho:visual'
    'reg:animacoes_barra' = 'desempenho:visual'
    'reg:apps_sugeridos' = 'propaganda:sugeridos'
    'reg:aprendizado' = 'telemetria:digitacao'
    'reg:area_transferencia' = 'conta:copiar'
    'reg:arquivamento' = 'seguranca:arquivar'
    'reg:assistencia_politica' = 'seguranca:assistencia'
    'reg:assistente_compat' = 'sistema:compat_avisos'
    'reg:assistentes_web' = 'sistema:assistentes'
    'reg:atividades' = 'telemetria:atividades'
    'reg:autorun' = 'seguranca:autorun'
    'reg:autorun_celular' = 'seguranca:autorun'
    'reg:aviso_diagnostico' = 'telemetria:diagnostico'
    'reg:avisos_conta' = 'propaganda:iniciar'
    'reg:baloes' = 'avisos:telinhas'
    'reg:baloes_recursos' = 'propaganda:sugeridos'
    'reg:boas_vindas' = 'propaganda:sugeridos'
    'reg:caixa_pesquisa' = 'barra:pesquisa'
    'reg:ceip' = 'telemetria:programas'
    'reg:celular' = 'conta:celular'
    'reg:click_to_do' = 'propaganda:ia'
    'reg:comentarios' = 'telemetria:diagnostico'
    'reg:compat_backup' = 'telemetria:programas'
    'reg:concluir_config' = 'propaganda:terminar'
    'reg:contadores' = 'avisos:sugestoes'
    'reg:contatos_dicionario' = 'telemetria:digitacao'
    'reg:conteudo_conta' = 'propaganda:iniciar'
    'reg:conteudo_nuvem' = 'propaganda:sugeridos'
    'reg:continuar' = 'conta:celular'
    'reg:copilot_politica' = 'propaganda:copilot'
    'reg:cortana_politica' = 'propaganda:copilot'
    'reg:criptografia' = 'sistema:criptografia'
    'reg:dados_conta_apps' = 'permissoes:conta'
    'reg:dados_opcionais' = 'telemetria:diagnostico'
    'reg:desfoque_login' = 'barra:login'
    'reg:desligamento_remoto' = 'seguranca:antigas'
    'reg:despejo' = 'telemetria:diagnostico'
    'reg:destaques' = 'fundo:busca_web'
    'reg:diag_desligar' = 'sistema:diagnosticos'
    'reg:diag_inicializacao' = 'sistema:diagnosticos'
    'reg:diag_manutencao' = 'sistema:diagnosticos'
    'reg:diag_resposta' = 'sistema:diagnosticos'
    'reg:diag_suspender' = 'sistema:diagnosticos'
    'reg:dica_gamebar' = 'avisos:gamebar'
    'reg:dicas' = 'propaganda:sugeridos'
    'reg:digitacao' = 'telemetria:digitacao'
    'reg:edge_antigo' = 'edge:edge'
    'reg:edge_atualizacao' = 'edge:atualizacao'
    'reg:edge_boost' = 'edge:edge'
    'reg:edge_segundo_plano' = 'edge:edge'
    'reg:email_login' = 'conta:entrada'
    'reg:entrada_automatica' = 'conta:entrada'
    'reg:erros_automatico' = 'telemetria:erros'
    'reg:erros_dados_extras' = 'telemetria:erros'
    'reg:erros_log' = 'telemetria:travamentos'
    'reg:espelhamento' = 'avisos:bloqueio'
    'reg:experiencias' = 'propaganda:identidade'
    'reg:extensoes' = 'barra:extensoes'
    'reg:fala_online' = 'telemetria:digitacao'
    'reg:game_dvr' = 'desempenho:gravacao_total'
    'reg:gravador_passos' = 'telemetria:programas'
    'reg:historico_pesquisa' = 'barra:historico'
    'reg:ia_configuracoes' = 'propaganda:ia'
    'reg:id_anuncio' = 'propaganda:identidade'
    'reg:impressao_web' = 'sistema:impressao'
    'reg:indice_bateria' = 'sistema:indexador'
    'reg:indice_espaco' = 'sistema:indexador'
    'reg:indice_idioma' = 'sistema:indexador'
    'reg:indice_remoto' = 'sistema:indexador'
    'reg:inventario' = 'telemetria:programas'
    'reg:kms' = 'telemetria:relatorios'
    'reg:links_eventos' = 'telemetria:relatorios'
    'reg:localizacao' = 'conta:localizacao'
    'reg:login' = 'desempenho:login'
    'reg:logs_diagnostico' = 'telemetria:diagnostico'
    'reg:loja_abrir' = 'avisos:novo_app'
    'reg:loja_automatica' = 'seguranca:loja_automatica'
    'reg:loja_distancia' = 'seguranca:fabricantes'
    'reg:mais_usados' = 'barra:mais_usados'
    'reg:manuscrito' = 'telemetria:digitacao'
    'reg:manutencao_acordar' = 'sistema:manutencao'
    'reg:mapas_automatico' = 'sistema:mapas'
    'reg:mapas_trafego' = 'sistema:mapas'
    'reg:metadados' = 'seguranca:fabricantes'
    'reg:modelos_voz' = 'telemetria:digitacao'
    'reg:motor_compat' = 'sistema:compat'
    'reg:msdt' = 'seguranca:antigas'
    'reg:novo_app' = 'avisos:novo_app'
    'reg:ntfs' = 'desempenho:ntfs'
    'reg:onedrive_politica' = 'conta:onedrive'
    'reg:onedrive_trafego' = 'conta:onedrive'
    'reg:onesettings' = 'telemetria:remoto'
    'reg:p_calendario' = 'permissoes:calendario'
    'reg:p_chamadas' = 'permissoes:chamadas'
    'reg:p_conta' = 'permissoes:conta'
    'reg:p_contatos' = 'permissoes:contatos'
    'reg:p_diagnostico' = 'permissoes:diagnostico'
    'reg:p_email' = 'permissoes:email'
    'reg:p_historico_chamadas' = 'permissoes:historico_chamadas'
    'reg:p_ia' = 'permissoes:ia'
    'reg:p_localizacao' = 'permissoes:localizacao'
    'reg:p_mensagens' = 'permissoes:mensagens'
    'reg:p_movimento' = 'permissoes:movimento'
    'reg:p_movimento_plano' = 'permissoes:movimento_plano'
    'reg:p_olhos' = 'permissoes:olhos'
    'reg:p_presenca' = 'permissoes:presenca'
    'reg:p_segundo_plano' = 'fundo:apps_fundo'
    'reg:p_tarefas' = 'permissoes:tarefas'
    'reg:p_voz' = 'permissoes:voz'
    'reg:p_voz_bloqueado' = 'permissoes:voz_bloqueado'
    'reg:paint_cocriador' = 'propaganda:ia'
    'reg:paint_imagens' = 'propaganda:ia'
    'reg:paint_preenchimento' = 'propaganda:ia'
    'reg:pegada_app' = 'telemetria:programas'
    'reg:perftrack' = 'telemetria:relatorios'
    'reg:pesquisa_dados' = 'fundo:busca_web'
    'reg:pesquisa_local' = 'fundo:busca_web'
    'reg:pesquisa_nuvem' = 'fundo:busca_web'
    'reg:propaganda_sync' = 'propaganda:nuvem'
    'reg:pua' = 'seguranca:adware'
    'reg:rastreio_instalacao' = 'telemetria:programas'
    'reg:rastreio_uso' = 'barra:mais_usados'
    'reg:recentes' = 'barra:recentes'
    'reg:recomendados' = 'barra:recentes'
    'reg:relatorio_drivers' = 'telemetria:relatorios'
    'reg:relatorio_erros' = 'telemetria:erros'
    'reg:resumo_antivirus' = 'avisos:antivirus'
    'reg:sincronizacao' = 'conta:sincronizacao'
    'reg:sms_nuvem' = 'conta:copiar'
    'reg:solucao_automatica' = 'sistema:diagnosticos'
    'reg:solucionador_online' = 'sistema:diagnosticos'
    'reg:sugeridas' = 'avisos:sugestoes'
    'reg:sugestao_desligar' = 'avisos:sugestoes'
    'reg:sugestoes_config' = 'propaganda:sugeridos'
    'reg:sugestoes_iniciar' = 'propaganda:iniciar'
    'reg:sugestoes_ink' = 'propaganda:sugeridos'
    'reg:switchback' = 'sistema:compat'
    'reg:telemetria_apps' = 'telemetria:programas'
    'reg:terceiros' = 'propaganda:sugeridos'
    'reg:toasts' = 'avisos:telinhas'
    'reg:toasts_bloqueio' = 'avisos:bloqueio'
    'reg:visao_tarefas' = 'barra:tarefas'
    'reg:web' = 'fundo:busca_web'
    'reg:widgets' = 'fundo:widgets_politica'
    'reg:windows_ink' = 'barra:caneta'
    'reg:wu_acordar' = 'seguranca:reinicio'
    'reg:wu_automatico' = 'seguranca:procura'
    'reg:wu_avisos' = 'seguranca:avisos_update'
    'reg:wu_banda' = 'seguranca:banda'
    'reg:wu_drivers' = 'seguranca:drivers'
    'reg:wu_drivers_novos' = 'seguranca:driver_novo'
    'reg:wu_horario' = 'seguranca:reinicio'
    'reg:wu_p2p' = 'seguranca:compartilhar'
    'reg:wu_reinicio' = 'seguranca:reinicio'
    'reg:wu_versao' = 'seguranca:versao'
    'servico:DiagTrack' = 'servicos:telemetria'
    'servico:Fax' = 'servicos:parados'
    'servico:MapsBroker' = 'servicos:mapas'
    'servico:PcaSvc' = 'servicos:compatibilidade'
    'servico:PhoneSvc' = 'servicos:parados'
    'servico:PrintNotify' = 'servicos:impressao'
    'servico:RetailDemo' = 'servicos:parados'
    'servico:SCPolicySvc' = 'servicos:cartao'
    'servico:SCardSvr' = 'servicos:cartao'
    'servico:SEMgrSvc' = 'servicos:nfc'
    'servico:ScDeviceEnum' = 'servicos:cartao'
    'servico:Spooler' = 'servicos:impressao'
    'servico:SysMain' = 'desempenho:sysmain'
    'servico:TapiSrv' = 'servicos:telefonia'
    'servico:Themes' = 'servicos:temas'
    'servico:TrkWks' = 'servicos:atalhos'
    'servico:WSearch' = 'servicos:indexacao'
    'servico:WalletService' = 'servicos:parados'
    'servico:WindowsUpdate' = 'seguranca:update'
    'servico:WpcMonSvc' = 'servicos:pais'
    'servico:icssvc' = 'servicos:hotspot'
    'servico:wisvc' = 'servicos:insider'
    'sistema:hibernacao' = 'desempenho:hibernacao'
    'tarefa:analyzesystem' = 'telemetria:coletas'
    'tarefa:cleanupofflinecontent' = 'sistema:tarefas'
    'tarefa:consolidator' = 'telemetria:coletas'
    'tarefa:device' = 'sistema:tarefas'
    'tarefa:device_user' = 'sistema:tarefas'
    'tarefa:dmclient' = 'avisos:opiniao'
    'tarefa:dmclientonscenariodownload' = 'avisos:opiniao'
    'tarefa:eduprintprov' = 'sistema:tarefas'
    'tarefa:familysafetymonitor' = 'telemetria:coletas'
    'tarefa:familysafetyrefreshtask' = 'telemetria:coletas'
    'tarefa:mapstoasttask' = 'telemetria:coletas'
    'tarefa:mapsupdatetask' = 'sistema:tarefas'
    'tarefa:marebackup' = 'telemetria:coletas'
    'tarefa:microsoft_compatibility_appraiser' = 'telemetria:coletas'
    'tarefa:microsoft_compatibility_appraiser_exp' = 'telemetria:coletas'
    'tarefa:microsoft_windows_diskdiagnosticdatacollector' = 'telemetria:coletas'
    'tarefa:mno_metadata_parser' = 'sistema:tarefas'
    'tarefa:nvtmmon' = 'telemetria:nvidia'
    'tarefa:nvtmrep' = 'telemetria:nvidia'
    'tarefa:nvtmreponlogon' = 'telemetria:nvidia'
    'tarefa:proxy' = 'telemetria:coletas'
    'tarefa:usbceip' = 'telemetria:coletas'
    'tarefa:winsat' = 'telemetria:coletas'
    'tarefa:work_folders_logon_synchronization' = 'sistema:tarefas'
    'tarefa:work_folders_maintenance_work' = 'sistema:tarefas'
}
$appsAntigos = @{
    'bingnews' = 'noticias'
    'bingweather' = 'noticias'
    'builder3d' = 'antigos'
    'clipchamp' = 'clipchamp'
    'copilot' = 'copilot'
    'cortana' = 'antigos'
    'devhome' = 'devhome'
    'feedback' = 'comentarios'
    'gethelp' = 'ajuda'
    'getstarted' = 'ajuda'
    'mail' = 'outlook'
    'maps' = 'antigos'
    'media' = 'midia'
    'mixedreality' = 'antigos'
    'officehub' = 'office'
    'onedrive' = 'onedrive'
    'onenote' = 'antigos'
    'people' = 'antigos'
    'phonelink' = 'celular'
    'powerautomate' = 'automate'
    'print3d' = 'antigos'
    'quickassist' = 'remota'
    'skype' = 'antigos'
    'solitaire' = 'paciencia'
    'soundrec' = 'gravador'
    'teams' = 'teams'
    'todos' = 'todo'
    'viewer3d' = '3d'
    'wallet' = 'antigos'
    'xbox' = 'xbox'
}
$arquivoJogosAntigo = Join-Path $env:ProgramData 'OtimizacaoGonello\backup.json'
$lidoAntigo = @{ GrupoLocal = $null }
function LerXmlAntigo([string]$arquivo) {
    if (-not (Test-Path -LiteralPath $arquivo)) { return @{} }
    try {
        $e = Import-Clixml -LiteralPath $arquivo -ErrorAction Stop
        if ($e -is [hashtable]) { return $e }
    } catch { Detalhe ('não consegui ler ' + $arquivo + ': ' + $_.Exception.Message) }
    return @{}
}
function GrupoLocalAntigo {
    if ($null -eq $lidoAntigo.GrupoLocal) { $lidoAntigo.GrupoLocal = LerXmlAntigo 'C:\backup-reg\grupolocal-estado-original.xml' }
    return $lidoAntigo.GrupoLocal
}
function LerJogosAntigo {
    if (-not (Test-Path -LiteralPath $arquivoJogosAntigo)) { return $null }
    try { return (Get-Content -LiteralPath $arquivoJogosAntigo -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json) } catch { return $null }
}
function GuardarAntigo([string]$caminho, [string]$nome, [bool]$existia, $valor, [string]$tipo) {
    if (-not $caminho -or -not $nome) { return 0 }
    $parte = Guardado 'registro'
    $id = $caminho + '|' + $nome
    if ($parte.ContainsKey($id)) { return 0 }
    if ($existia -and $tipo -eq 'DWord') { try { $valor = NumeroDword $valor } catch { return 0 } }
    $parte[$id] = [pscustomobject]@{ Caminho = $caminho; Nome = $nome; Existia = $existia; Valor = $valor; Tipo = $tipo }
    return 1
}
function ImportarAntigo {
    $extras = Guardado 'extras'
    $primeira = -not $extras.ContainsKey('importado')
    $achou = $false
    foreach ($p in @('C:\backup-reg', 'C:\backup-debloat', 'C:\backup-desempenho', 'C:\backup-neutralizar-edge', $arquivoJogosAntigo)) { if (Test-Path -LiteralPath $p) { $achou = $true } }
    if (-not $achou) { return }
    $valores = 0
    foreach ($nome in @('politicas', 'registro', 'notificacoes', 'criptografia')) {
        $e = LerXmlAntigo ('C:\backup-reg\' + $nome + '-estado-original.xml')
        foreach ($id in @($e.Keys)) { $o = $e[$id]; if ($null -ne $o) { $valores += (GuardarAntigo ([string]$o.Caminho) ([string]$o.Nome) ([bool]$o.Existia) $o.Valor ([string]$o.Tipo)) } }
    }
    $disco = LerXmlAntigo 'C:\backup-desempenho\desempenho-estado.xml'
    foreach ($d in @(@('ntfs', 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem', 'NtfsDisableLastAccessUpdate'), @('login', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize', 'StartupDelayInMSec'))) {
        if ($disco.ContainsKey($d[0])) { $o = $disco[$d[0]]; $valores += (GuardarAntigo $d[1] $d[2] ([bool]$o.ExistiaValor) $o.Valor ([string]$o.TipoVal)) }
    }
    if ($disco.ContainsKey('hibernacao') -and -not $extras.ContainsKey('hibernacao')) { $extras['hibernacao'] = [bool]$disco['hibernacao'].EstavaLigada }
    $b = LerJogosAntigo
    if ($null -ne $b) {
        foreach ($o in @(@($b.Registry) | Where-Object { $null -ne $_ })) { $valores += (GuardarAntigo ([string]$o.Path) ([string]$o.Name) ([bool]$o.Exists) $o.Value ([string]$o.Kind)) }
        if ([string]$b.PowerScheme -and -not $extras.ContainsKey('energia')) { $extras['energia'] = [pscustomobject]@{ Plano = [string]$b.PowerScheme; Overlay = [string]$b.PowerOverlay } }
        if ($null -ne $b.Pagefile -and -not $extras.ContainsKey('memoria')) { $extras['memoria'] = [pscustomobject]@{ Automatica = [bool]$b.Pagefile.Automatic; Arquivos = @(@($b.Pagefile.Files) | Where-Object { $null -ne $_ } | ForEach-Object { [pscustomobject]@{ Nome = [string]$_.Name; Inicial = [long]$_.Initial; Maximo = [long]$_.Maximum } }) } }
        if ($null -ne $b.PSObject.Properties['DefragEnabled'] -and -not $extras.ContainsKey('trim')) { $extras['trim'] = [bool]$b.DefragEnabled }
        if ($primeira -and $null -ne $b.PSObject.Properties['DesempenhoMaximoCriado'] -and [bool]$b.DesempenhoMaximoCriado) { $extras['planocriado'] = $true }
    }
    $edge = LerXmlAntigo 'C:\backup-neutralizar-edge\neutralizar-estado.xml'
    foreach ($a in @(@($edge['autoinicio']) | Where-Object { $null -ne $_ })) { $valores += (GuardarAntigo $chaveRun ([string]$a.Nome) $true ([string]$a.Valor) ([string]$a.Tipo)) }
    $atalhos = @(@($edge['atalhos']) | Where-Object { $null -ne $_ } | ForEach-Object { [pscustomobject]@{ Orig = [string]$_.Orig; Bak = [string]$_.Bak } })
    if ($primeira -and $atalhos.Count -gt 0) { $extras['atalhos'] = @($atalhos) + @(@($extras['atalhos']) | Where-Object { $null -ne $_ }) }
    $tarefas = 0
    $parte = Guardado 'tarefas'
    $e = LerXmlAntigo 'C:\backup-reg\tarefas-estado-original.xml'
    foreach ($id in @($e.Keys)) { if (-not $parte.ContainsKey($id) -and $null -ne $e[$id]) { $parte[$id] = [pscustomobject]@{ Pasta = [string]$e[$id].Pasta; Nome = [string]$e[$id].Nome; Estado = [string]$e[$id].Estado }; $tarefas++ } }
    $quantosServicos = 0
    $parte = Guardado 'servicos'
    $e = LerXmlAntigo $arquivoServicosAntigo
    foreach ($id in @($e.Keys)) { if (-not $parte.ContainsKey($id) -and $null -ne $e[$id]) { $parte[$id] = [pscustomobject]@{ Nome = [string]$e[$id].Nome; Modo = [string]$e[$id].Modo; Sddl = [string]$e[$id].Sddl; Travado = $false }; $quantosServicos++ } }
    $quantosApps = 0
    $parte = Guardado 'apps'
    $e = LerXmlAntigo 'C:\backup-debloat\debloat-apps-estado.xml'
    foreach ($id in @($e.Keys)) {
        if (-not $appsAntigos.ContainsKey([string]$id)) { continue }
        $idNovo = [string]$appsAntigos[[string]$id]
        $lista = New-Object System.Collections.ArrayList
        if ($parte.ContainsKey($idNovo)) { foreach ($f in @($parte[$idNovo])) { [void]$lista.Add([string]$f) } }
        foreach ($f in @(@($e[$id]) | Where-Object { $_ })) { if (@($lista) -notcontains [string]$f) { [void]$lista.Add([string]$f); $quantosApps++ } }
        if ($lista.Count -gt 0) { $parte[$idNovo] = $lista }
    }
    if ($e.ContainsKey('__onedrive__') -and -not $extras.ContainsKey('onedrive')) { $extras['onedrive'] = [string]$e['__onedriverun__'] }
    if (-not $primeira -and ($valores + $quantosServicos + $tarefas + $quantosApps) -eq 0) { return }
    $extras['importado'] = (Get-Date).ToString('dd/MM/yyyy HH:mm')
    [void](SalvarGuardado)
    Titulo 'Cópias do 1-otimizar-tudo.bat'
    Aviso 'O que faço: leio o que o arquivo antigo guardou, para o DESFAZER TUDO voltar ao Windows de antes dele.' 'DarkCyan'
    Aviso ('[PRONTO] Li ' + $valores + (Flexao $valores ' valor, ' ' valores, ') + $quantosServicos + (Flexao $quantosServicos ' serviço, ' ' serviços, ') + $tarefas + (Flexao $tarefas ' tarefa' ' tarefas') + ' e ' + $quantosApps + (Flexao $quantosApps ' aplicativo.' ' aplicativos.')) 'Green'
}
function AvisarBatAntigo($uids) {
    if (-not (Test-Path -LiteralPath 'C:\backup-reg')) { return }
    $servicosAvisar = @{}
    $itensAvisar = @{}
    foreach ($id in @($mapaAntigo.Keys)) {
        if (@($uids) -notcontains [string]$mapaAntigo[$id]) { continue }
        if (([string]$id).StartsWith('servico:')) { $servicosAvisar[([string]$id).Substring(8)] = [string]$porUid[[string]$mapaAntigo[$id]].Nome }
        else { $itensAvisar[[string]$id] = [string]$porUid[[string]$mapaAntigo[$id]].Nome }
    }
    $mudou = $false
    foreach ($par in @(@($arquivoLiberadosAntigo, $servicosAvisar), @('C:\backup-reg\itens-reativados.xml', $itensAvisar))) {
        if ($par[1].Count -eq 0) { continue }
        try {
            $lista = @{}
            if (Test-Path -LiteralPath $par[0]) {
                $lida = Import-Clixml -LiteralPath $par[0] -ErrorAction Stop
                if ($lida -is [hashtable]) { $lista = $lida }
            }
            $antes = $lista.Count
            foreach ($id in @($par[1].Keys)) { if (-not $lista.ContainsKey($id)) { $lista[$id] = [pscustomobject]@{ Id = $id; Nome = $par[1][$id]; Quando = (Get-Date).ToString('dd/MM/yyyy HH:mm') } } }
            if ($lista.Count -eq $antes) { continue }
            $lista | Export-Clixml -LiteralPath $par[0] -Depth 4 -ErrorAction Stop
            $mudou = $true
        } catch { Detalhe ('não consegui avisar o 1-otimizar-tudo.bat: ' + $_.Exception.Message) }
    }
    if ($mudou) { Detalhe 'avisei o 1-otimizar-tudo.bat para não mexer nisso de novo' }
}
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
function SituacaoTarefa([string]$pastaTarefa, [string]$nome) {
    if ($null -ne $memoria.Tarefas) {
        $id = ($pastaTarefa + $nome).ToLowerInvariant()
        if ($memoria.Tarefas.ContainsKey($id)) { return [string]$memoria.Tarefas[$id] }
        return ''
    }
    $agendador = $null
    try { $agendador = New-Object -ComObject 'Schedule.Service' -ErrorAction Stop; $agendador.Connect() } catch { $agendador = $null }
    if ($null -ne $agendador) {
        $caminho = $pastaTarefa.TrimEnd('\')
        if ($caminho -eq '') { $caminho = '\' }
        try {
            if ($agendador.GetFolder($caminho).GetTask($nome).Enabled) { return 'Ready' }
            return 'Disabled'
        } catch { return '' }
    }
    try { return [string](Get-ScheduledTask -TaskPath $pastaTarefa -TaskName $nome -ErrorAction Stop | Select-Object -First 1).State } catch { return '' }
}
function EstadoTarefas($item) {
    $total = 0
    $paradas = 0
    foreach ($t in $item.Tarefas) {
        $s = SituacaoTarefa $t.Pasta $t.Nome
        if ($s -eq '') { continue }
        $total++
        if ($s -eq 'Disabled') { $paradas++ }
    }
    if ($total -eq 0) { return 'naoexiste' }
    if ($paradas -eq $total) { return 'desligado' }
    if ($paradas -eq 0) { return 'ligado' }
    return 'parcial'
}
function MudarTarefa([string]$pastaTarefa, [string]$nome, [bool]$ligar) {
    $memoria.Tarefas = $null
    $erros = New-Object System.Collections.ArrayList
    try {
        if ($ligar) { Enable-ScheduledTask -TaskPath $pastaTarefa -TaskName $nome -ErrorAction Stop | Out-Null }
        else {
            try { Stop-ScheduledTask -TaskPath $pastaTarefa -TaskName $nome -ErrorAction Stop | Out-Null } catch { }
            Disable-ScheduledTask -TaskPath $pastaTarefa -TaskName $nome -ErrorAction Stop | Out-Null
        }
    } catch { [void]$erros.Add($_.Exception.Message) }
    if (((SituacaoTarefa $pastaTarefa $nome) -ne 'Disabled') -eq $ligar) { return '' }
    $opcao = '/DISABLE'
    if ($ligar) { $opcao = '/ENABLE' }
    $codigo = -1
    try { & schtasks.exe /Change /TN ($pastaTarefa + $nome) $opcao 2>&1 | Out-Null; $codigo = $LASTEXITCODE } catch { }
    if (((SituacaoTarefa $pastaTarefa $nome) -ne 'Disabled') -eq $ligar) { return '' }
    [void]$erros.Add('schtasks código ' + $codigo)
    try {
        $agendador = New-Object -ComObject 'Schedule.Service' -ErrorAction Stop
        $agendador.Connect()
        $caminho = $pastaTarefa.TrimEnd('\')
        if ($caminho -eq '') { $caminho = '\' }
        $agendador.GetFolder($caminho).GetTask($nome).Enabled = $ligar
    } catch { [void]$erros.Add($_.Exception.Message) }
    if (((SituacaoTarefa $pastaTarefa $nome) -ne 'Disabled') -eq $ligar) { return '' }
    return (@($erros) -join ' | ')
}
function AplicarTarefas($item) {
    $memoria.Tarefas = $null
    $parte = Guardado 'tarefas'
    $respostas = New-Object System.Collections.ArrayList
    foreach ($t in $item.Tarefas) {
        $id = [string]$t.Pasta + [string]$t.Nome
        $s = SituacaoTarefa $t.Pasta $t.Nome
        if ($s -eq '') { continue }
        if (-not $parte.ContainsKey($id)) { $parte[$id] = [pscustomobject]@{ Pasta = [string]$t.Pasta; Nome = [string]$t.Nome; Estado = $s } }
        if ($s -eq 'Disabled') { [void]$respostas.Add((Resposta 'ja' '')); continue }
        $erro = MudarTarefa $t.Pasta $t.Nome $false
        if ($erro) { Detalhe ('a tarefa ' + $t.Nome + ' não desligou: ' + $erro); [void]$respostas.Add((Resposta 'falha' ($t.Nome + ': ' + $erro))); continue }
        Detalhe ('tarefa agendada ' + $t.Nome + ': desligada')
        [void]$respostas.Add((Resposta 'ok' ''))
    }
    if ($respostas.Count -eq 0) { return (Resposta 'naoexiste' 'essas tarefas não existem neste Windows') }
    return (FecharRespostas $respostas)
}
function VoltarTarefas($item, [bool]$exato) {
    $memoria.Tarefas = $null
    $parte = Guardado 'tarefas'
    $respostas = New-Object System.Collections.ArrayList
    foreach ($t in $item.Tarefas) {
        $id = [string]$t.Pasta + [string]$t.Nome
        $s = SituacaoTarefa $t.Pasta $t.Nome
        if ($s -eq '') { continue }
        $ligar = $true
        if ($exato) {
            if (-not $parte.ContainsKey($id)) { continue }
            $ligar = ([string]$parte[$id].Estado -ne 'Disabled')
        } elseif ($t.Parada) { $ligar = $false }
        if (($s -ne 'Disabled') -eq $ligar) { [void]$respostas.Add((Resposta 'ja' '')); continue }
        $erro = MudarTarefa $t.Pasta $t.Nome $ligar
        if ($erro) { Detalhe ('a tarefa ' + $t.Nome + ' não voltou: ' + $erro); [void]$respostas.Add((Resposta 'falha' ($t.Nome + ': ' + $erro))); continue }
        Detalhe ('tarefa agendada ' + $t.Nome + ': de volta')
        [void]$respostas.Add((Resposta 'ok' ''))
    }
    if ($respostas.Count -eq 0) { return (Resposta 'ja' '') }
    return (FecharRespostas $respostas)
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
        return ', parado agora'
    } catch { }
    if (EncerrarProcessoDoServico $nome) { return ', parado agora' }
    $estadoRun.Reiniciar = $true
    return ', para de vez ao reiniciar'
}
function IniciarServico([string]$nome) {
    $atual = ObterServico $nome
    if ($null -eq $atual) { return ', liga ao reiniciar' }
    try {
        if ([string]$atual.Status -eq 'Running') { return '' }
        if ([string]$atual.Status -ne 'StartPending') { $atual.Start() }
        $atual.WaitForStatus([System.ServiceProcess.ServiceControllerStatus]::Running, [TimeSpan]::FromSeconds(20))
        return ', ligado agora'
    } catch {
        $estadoRun.Reiniciar = $true
        return ', liga ao reiniciar'
    }
}
function DependenteImportante([string]$nome) {
    $achados = New-Object System.Collections.ArrayList
    $dependentes = @()
    try { $svc = ObterServico $nome; if ($null -ne $svc) { $dependentes = @($svc.DependentServices) } } catch { $dependentes = @() }
    foreach ($d in $dependentes) {
        if ($null -eq $d) { continue }
        foreach ($padrao in $protegidos) { if ([string]$d.ServiceName -like $padrao) { [void]$achados.Add([string]$d.ServiceName) } }
    }
    return (@($achados | Select-Object -Unique) -join ', ')
}
function AtivarPrivilegios {
    if ($privilegios.Tentado) { return [bool]$privilegios.Ok }
    $privilegios.Tentado = $true
    $codigo = @'
using System;
using System.Runtime.InteropServices;
public static class OtimPrivilegio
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
        if ($null -eq ('OtimPrivilegio' -as [type])) { Add-Type -TypeDefinition $codigo -Language CSharp -ErrorAction Stop }
    } catch {
        $privilegios.Detalhe = 'não consegui preparar os privilégios de administrador (' + $_.Exception.Message + ')'
        return $false
    }
    $falhas = New-Object System.Collections.ArrayList
    foreach ($nomePriv in @('SeTakeOwnershipPrivilege', 'SeRestorePrivilege', 'SeBackupPrivilege')) {
        $codigoPriv = -1
        try { $codigoPriv = [int]([OtimPrivilegio]::Ativar($nomePriv)) } catch { }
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
function GuardarServico([string]$nome, $info) {
    $parte = Guardado 'servicos'
    if ($parte.ContainsKey($nome)) { return }
    $travado = ($null -ne $info -and (EstaTravada $info.Seguranca))
    $sddl = ''
    if ($null -ne $info -and -not $travado) { $sddl = [string]$info.Sddl }
    $parte[$nome] = [pscustomobject]@{ Nome = $nome; Modo = (ModoAtual $nome); Sddl = $sddl; Travado = $travado }
}
function ServicoAntigo([string]$nome) {
    if ($null -eq $memoria.Antigo) {
        $memoria.Antigo = @{}
        try {
            if (Test-Path -LiteralPath $arquivoServicosAntigo) {
                $lido = Import-Clixml -LiteralPath $arquivoServicosAntigo -ErrorAction Stop
                if ($lido -is [hashtable]) { $memoria.Antigo = $lido }
            }
        } catch { }
    }
    if ($memoria.Antigo.ContainsKey($nome)) { return $memoria.Antigo[$nome] }
    return $null
}
function SddlDeVolta([string]$nome) {
    $parte = Guardado 'servicos'
    if ($parte.ContainsKey($nome) -and [string]$parte[$nome].Sddl) { return [string]$parte[$nome].Sddl }
    $antigo = ServicoAntigo $nome
    if ($null -ne $antigo -and [string]$antigo.Sddl) { return [string]$antigo.Sddl }
    return $sddlHerdar
}
function BloquearServico([string]$nome) {
    if (-not (ServicoExiste $nome)) { return (Resposta 'naoexiste' '') }
    $info = LerSeguranca $nome
    if ($null -eq $info) { return (Resposta 'falha' ($nome + ': não consegui ler as permissões')) }
    GuardarServico $nome $info
    $modo = ModoAtual $nome
    if ($modo -eq 'disabled' -and (EstaTravada $info.Seguranca)) { [void](PararServico $nome); return (Resposta 'ja' '') }
    $importante = DependenteImportante $nome
    if ($importante) { return (Resposta 'pulou' ($nome + ': um serviço importante depende dele (' + $importante + ')')) }
    $abertura = AbrirEscrita $nome $info
    if (-not $abertura.Ok) {
        [void](DevolverDono $nome $abertura)
        return (Resposta 'falha' ($nome + ': ' + $abertura.Detalhe))
    }
    $r = [pscustomobject]@{ Ok = $true; Metodo = ''; Detalhe = '' }
    if ($modo -ne 'disabled') { $r = DefinirModo $nome 'disabled' }
    $nota = ''
    if ($r.Ok) { $nota = PararServico $nome }
    $desativado = $false
    try { $desativado = ((ModoAtual $nome) -eq 'disabled') } catch { }
    $final = $sddlTrava
    if (-not $desativado) { $final = SddlDeVolta $nome }
    $erroFinal = FecharEscrita $nome $final $abertura
    if (-not $r.Ok -or -not $desativado) {
        $motivo = [string]$r.Detalhe
        if (-not $motivo) { $motivo = 'não ficou desativado' }
        return (Resposta 'falha' ($nome + ': ' + $motivo))
    }
    if ($r.Metodo -eq 'registro') { $estadoRun.Reiniciar = $true }
    $depois = LerSeguranca $nome
    if ($erroFinal -or $null -eq $depois -or -not (EstaTravada $depois.Seguranca)) { return (Resposta 'falha' ($nome + ': ficou desativado, mas sem a trava ' + $erroFinal)) }
    Detalhe ('serviço ' + $nome + ': ' + (NomeModo $modo) + ' -> desativado e travado' + $nota)
    return (Resposta 'ok' '')
}
function LiberarServico([string]$nome, [string]$alvo, [bool]$ligarAgora) {
    if (-not (ServicoExiste $nome)) { return (Resposta 'naoexiste' '') }
    $info = LerSeguranca $nome
    if ($null -eq $info) { return (Resposta 'falha' ($nome + ': não consegui ler as permissões')) }
    GuardarServico $nome $info
    $modo = ModoAtual $nome
    $travado = EstaTravada $info.Seguranca
    if (-not $travado -and $modo -eq $alvo) {
        if ($ligarAgora) { [void](IniciarServico $nome) }
        return (Resposta 'ja' '')
    }
    $abertura = AbrirEscrita $nome $info
    if (-not $abertura.Ok) {
        [void](DevolverDono $nome $abertura)
        return (Resposta 'falha' ($nome + ': ' + $abertura.Detalhe))
    }
    $r = [pscustomobject]@{ Ok = $true; Metodo = ''; Detalhe = '' }
    if ($modo -ne $alvo) { $r = DefinirModo $nome $alvo }
    $erroFinal = FecharEscrita $nome (SddlDeVolta $nome) $abertura
    if (-not $r.Ok) { return (Resposta 'falha' ($nome + ': ' + $r.Detalhe)) }
    if ($erroFinal) { return (Resposta 'falha' ($nome + ': as permissões originais não voltaram (' + $erroFinal + ')')) }
    $nota = ''
    if ($r.Metodo -eq 'registro') { $estadoRun.Reiniciar = $true; $nota = ', vale ao reiniciar' }
    elseif ($ligarAgora) { $nota = IniciarServico $nome }
    $antes = NomeModo $modo
    if ($travado) { $antes = $antes + ' e travado' }
    Detalhe ('serviço ' + $nome + ': ' + $antes + ' -> ' + (NomeModo $alvo) + $nota)
    return (Resposta 'ok' '')
}
function EstadoServicos($item) {
    $existe = 0
    $travados = 0
    $soltos = 0
    foreach ($s in $item.Servicos) {
        if (-not (ServicoExiste $s.Nome)) { continue }
        $existe++
        if ((ModoAtual $s.Nome) -ne 'disabled') { continue }
        $info = LerSeguranca $s.Nome
        if ($null -ne $info -and (EstaTravada $info.Seguranca)) { $travados++ } else { $soltos++ }
    }
    if ($existe -eq 0) { return 'naoexiste' }
    if ($travados -eq $existe) { return 'desligado' }
    if (($travados + $soltos) -eq $existe) { return 'solto' }
    if (($travados + $soltos) -eq 0) { return 'ligado' }
    return 'parcial'
}
function ModoPadrao($s) {
    if ($ehWin11) { return [string]$s.P11 }
    return [string]$s.P10
}
function FecharServicos($respostas) {
    foreach ($r in $respostas) { if ($r.Codigo -eq 'pulou' -or $r.Codigo -eq 'falha') { Detalhe $r.Texto } }
    $codigo = ResumirRespostas $respostas
    $textos = @($respostas | Where-Object { $_.Codigo -eq $codigo -and $_.Texto } | ForEach-Object { $_.Texto }) -join ' | '
    if ($codigo -eq 'naoexiste') { $textos = 'esse serviço não existe neste Windows' }
    return (Resposta $codigo $textos)
}
function AplicarServicos($item) {
    $respostas = New-Object System.Collections.ArrayList
    foreach ($s in $item.Servicos) { [void]$respostas.Add((BloquearServico ([string]$s.Nome))) }
    return (FecharServicos $respostas)
}
function VoltarServicos($item, [bool]$exato) {
    $parte = Guardado 'servicos'
    $respostas = New-Object System.Collections.ArrayList
    $ordem = @($item.Servicos)
    [array]::Reverse($ordem)
    foreach ($s in $ordem) {
        $alvo = ModoPadrao $s
        if ($exato) {
            if (-not $parte.ContainsKey([string]$s.Nome)) { [void]$respostas.Add((Resposta 'ja' '')); continue }
            $e = $parte[[string]$s.Nome]
            if ($e.Travado -and [string]$e.Modo -eq 'disabled') { [void]$respostas.Add((BloquearServico ([string]$s.Nome))); continue }
            $alvo = [string]$e.Modo
        }
        if ($alvo -notin @('disabled', 'demand', 'auto', 'delayed-auto')) { $alvo = ModoPadrao $s }
        [void]$respostas.Add((LiberarServico ([string]$s.Nome) $alvo ($alvo -eq 'auto' -or $alvo -eq 'delayed-auto')))
    }
    return (FecharServicos $respostas)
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
function CompressaoLigada {
    try { return [bool](Get-MMAgent -ErrorAction Stop).MemoryCompression } catch { return $false }
}
function BootAtual {
    try { return (Get-CimInstance Win32_OperatingSystem -ErrorAction Stop).LastBootUpTime.ToUniversalTime().ToString('yyyy-MM-dd HH:mm:ss') } catch { return '' }
}
function CompressaoPedida {
    $extras = Guardado 'extras'
    if (-not $extras.ContainsKey('compressao')) { return $false }
    try { return ([Math]::Abs(([datetime][string]$extras['compressao'] - [datetime](BootAtual)).TotalMinutes) -lt 3) } catch { return $false }
}
function EstadoSysmain {
    if (-not (ServicoExiste 'SysMain')) { return 'naoexiste' }
    if ((ModoAtual 'SysMain') -eq 'disabled') { return 'ligado' }
    if ((CompressaoLigada) -or (CompressaoPedida)) { return 'desligado' }
    return 'parcial'
}
function AplicarSysmain {
    MarcarAplicado $porUid['servicos:sysmain'] $false
    $r = LiberarServico 'SysMain' 'auto' $true
    if ($r.Codigo -eq 'falha' -or $r.Codigo -eq 'naoexiste') { return $r }
    AvisarBatAntigo @('desempenho:sysmain')
    if ($r.Codigo -eq 'ja' -and ((CompressaoLigada) -or (CompressaoPedida))) { return $r }
    if ($r.Codigo -ne 'ja') { Start-Sleep -Seconds 3 }
    $estadoRun.Reiniciar = $true
    try { Enable-MMAgent -MemoryCompression -ErrorAction Stop } catch { return (Resposta 'falha' ('a compressão de memória não ligou: ' + $_.Exception.Message)) }
    (Guardado 'extras')['compressao'] = BootAtual
    Detalhe 'compressão de memória: ligada, e vale por completo depois de reiniciar'
    return (Resposta 'ok' '')
}
function EstadoJanela {
    $texto = [string](LerValorReg $chaveJanela $valorJanela).Valor
    if ($texto -match 'SwapEffectUpgradeEnable=1;' -and $texto -match 'VRROptimizeEnable=1;') { return 'desligado' }
    if ($texto -match 'SwapEffectUpgradeEnable=1;' -or $texto -match 'VRROptimizeEnable=1;') { return 'parcial' }
    return 'ligado'
}
function TextoJanela([string]$texto, [string]$campo, [string]$valor) {
    $novo = $texto -replace ($campo + '=\d;?'), ''
    if ($novo -and -not $novo.EndsWith(';')) { $novo = $novo + ';' }
    if ($valor -ne '') { $novo = $novo + $campo + '=' + $valor + ';' }
    return $novo
}
function AplicarJanela {
    $novo = [string](LerValorReg $chaveJanela $valorJanela).Valor
    $novo = TextoJanela $novo 'SwapEffectUpgradeEnable' '1'
    $novo = TextoJanela $novo 'VRROptimizeEnable' '1'
    return (DefinirValor $chaveJanela $valorJanela 'String' $novo)
}
function VoltarJanela([bool]$exato) {
    $atual = LerValorReg $chaveJanela $valorJanela
    if (-not $atual.Existia) { return (Resposta 'ja' '') }
    $original = OriginalReg $chaveJanela $valorJanela
    if ($exato -and $null -eq $original) { return (Resposta 'ja' '') }
    $antes = ''
    if ($null -ne $original -and $original.Existia) { $antes = [string]$original.Valor }
    $novo = [string]$atual.Valor
    foreach ($campo in @('SwapEffectUpgradeEnable', 'VRROptimizeEnable')) {
        $achado = [regex]::Match($antes, $campo + '=(\d)')
        $valor = ''
        if ($achado.Success -and ($exato -or $achado.Groups[1].Value -ne '1')) { $valor = $achado.Groups[1].Value }
        $novo = TextoJanela $novo $campo $valor
    }
    if ($novo -eq [string]$atual.Valor) { return (Resposta 'ja' '') }
    $erro = ''
    if ($novo) { $erro = GravarRegistro $chaveJanela $valorJanela 'String' $novo } else { $erro = RemoverRegistro $chaveJanela $valorJanela }
    if ($erro) { return (Resposta 'falha' $erro) }
    Detalhe 'otimizações para jogos em janela: como eram antes'
    return (Resposta 'ok' '')
}
function PlanoAtivo {
    $m = [regex]::Match((& powercfg.exe /getactivescheme 2>&1 | Out-String), '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}')
    if ($m.Success) { return $m.Value.ToLowerInvariant() }
    return ''
}
function OverlayAtivo {
    return ([string](LerValorReg $chaveOverlay 'ActiveOverlayAcPowerScheme').Valor).ToLowerInvariant()
}
function EstadoEnergia {
    $ativo = PlanoAtivo
    if ($ativo -eq '') { return 'naoexiste' }
    if ($planosMaximos -contains $ativo) { return 'parcial' }
    if ($ativo -eq $planoAltoDesempenho) { return 'desligado' }
    if ((OverlayAtivo) -eq $overlayMelhorDesempenho) { return 'desligado' }
    return 'ligado'
}
function SairDoDesempenhoMaximo {
    & powercfg.exe /setactive $planoEquilibrado 2>&1 | Out-Null
    if ((PlanoAtivo) -ne $planoEquilibrado) { return $false }
    Detalhe 'plano de energia: Equilibrado, no lugar do Desempenho Máximo'
    ApagarPlanoCriado
    AvisarBatAntigo @('desempenho:energia')
    return $true
}
function AplicarEnergia {
    MarcarAplicado $porUid['desempenho:plano_maximo'] $false
    $extras = Guardado 'extras'
    if (-not $extras.ContainsKey('energia')) { $extras['energia'] = [pscustomobject]@{ Plano = (PlanoAtivo); Overlay = (OverlayAtivo) } }
    if ((EstadoEnergia) -eq 'desligado') { return (Resposta 'ja' '') }
    if ($planosMaximos -contains (PlanoAtivo) -and -not (SairDoDesempenhoMaximo)) { return (Resposta 'pulou' 'este PC não tem o plano Equilibrado. Escolha outro em Configurações > Sistema > Energia') }
    if ((OverlayAtivo) -eq $overlayMelhorDesempenho) { return (Resposta 'ok' '') }
    & powercfg.exe /overlaysetactive $overlayMelhorDesempenho 2>&1 | Out-Null
    if ((OverlayAtivo) -eq $overlayMelhorDesempenho) { Detalhe 'modo de energia na tomada: Melhor desempenho'; return (Resposta 'ok' '') }
    if ($build -ge 16299 -and (Test-Path -LiteralPath $chaveOverlay)) {
        $erro = GravarRegistro $chaveOverlay 'ActiveOverlayAcPowerScheme' 'String' $overlayMelhorDesempenho
        if (-not $erro) { $estadoRun.Reiniciar = $true; Detalhe 'modo de energia na tomada: Melhor desempenho, vale ao reiniciar'; return (Resposta 'ok' '') }
    }
    & powercfg.exe /setactive $planoAltoDesempenho 2>&1 | Out-Null
    if ((PlanoAtivo) -eq $planoAltoDesempenho) { Detalhe 'plano de energia: Alto desempenho'; return (Resposta 'ok' '') }
    return (Resposta 'pulou' 'este PC não deixa trocar por aqui. Escolha em Configurações > Sistema > Energia')
}
function VoltarEnergia([bool]$exato) {
    $extras = Guardado 'extras'
    $plano = $planoEquilibrado
    $overlay = '00000000-0000-0000-0000-000000000000'
    if ($extras.ContainsKey('energia')) {
        if ([string]$extras['energia'].Plano -and ($exato -or $planosMaximos -notcontains [string]$extras['energia'].Plano)) { $plano = [string]$extras['energia'].Plano }
        if ([string]$extras['energia'].Overlay -and ($exato -or [string]$extras['energia'].Overlay -ne $overlayMelhorDesempenho)) { $overlay = [string]$extras['energia'].Overlay }
    } elseif ($exato) { return (Resposta 'ja' '') }
    $mudou = $false
    if ($plano -and (PlanoAtivo) -ne $plano) { & powercfg.exe /setactive $plano 2>&1 | Out-Null; $mudou = $true }
    $agora = OverlayAtivo
    if ($agora -and $agora -ne $overlay) {
        & powercfg.exe /overlaysetactive $overlay 2>&1 | Out-Null
        if ((OverlayAtivo) -ne $overlay) { [void](GravarRegistro $chaveOverlay 'ActiveOverlayAcPowerScheme' 'String' $overlay); $estadoRun.Reiniciar = $true }
        $mudou = $true
    }
    ApagarPlanoCriado
    if (-not $mudou) { return (Resposta 'ja' '') }
    Detalhe 'modo de energia: como era antes'
    return (Resposta 'ok' '')
}
function HibernacaoLigada {
    $v = LerValorReg $chaveEnergia 'HibernateEnabled'
    if ($v.Existia) { return ([int]$v.Valor -ne 0) }
    return ((LerValorReg $chaveEnergia 'HibernateEnabledDefault').Valor -ne 0)
}
function MudarHibernacao([bool]$ligar) {
    $opcao = 'off'
    if ($ligar) { $opcao = 'on' }
    $saida = ''
    try { $saida = (& powercfg.exe /hibernate $opcao 2>&1 | Out-String) } catch { $saida = $_.Exception.Message }
    if ((HibernacaoLigada) -eq $ligar) { return '' }
    $erro = GravarRegistro $chaveEnergia 'HibernateEnabled' 'DWord' ([int]$ligar)
    if ((HibernacaoLigada) -eq $ligar) { $estadoRun.Reiniciar = $true; return '' }
    return ((TextoSaida $saida) + ' | ' + $erro)
}
function EstadoHibernacao {
    if (HibernacaoLigada) { return 'ligado' }
    return 'desligado'
}
function AplicarHibernacao {
    $extras = Guardado 'extras'
    if (-not $extras.ContainsKey('hibernacao')) { $extras['hibernacao'] = (HibernacaoLigada) }
    if (-not (HibernacaoLigada)) { return (Resposta 'ja' '') }
    $gb = 0
    try { $gb = [Math]::Round((Get-Item -LiteralPath 'C:\hiberfil.sys' -Force -ErrorAction Stop).Length / 1GB, 1) } catch { }
    $erro = MudarHibernacao $false
    if ($erro) { return (Resposta 'falha' $erro) }
    if ($gb -gt 0) { Detalhe ('arquivo hiberfil.sys apagado: ' + $gb + ' GB livres no SSD') } else { Detalhe 'hibernação desligada' }
    return (Resposta 'ok' '')
}
function VoltarHibernacao([bool]$exato) {
    $extras = Guardado 'extras'
    if ($exato -and -not ($extras.ContainsKey('hibernacao') -and [bool]$extras['hibernacao'])) { return (Resposta 'ja' '') }
    if (HibernacaoLigada) { return (Resposta 'ja' '') }
    $erro = MudarHibernacao $true
    if ($erro) { return (Resposta 'falha' $erro) }
    Detalhe 'hibernação ligada de novo'
    return (Resposta 'ok' '')
}
function PreferenciasDefender {
    try { return (Get-MpPreference -ErrorAction Stop) } catch { return $null }
}
function SituacaoDefender {
    try { return (Get-MpComputerStatus -ErrorAction Stop) } catch { return $null }
}
function EstadoVacinas {
    $p = PreferenciasDefender
    if ($null -eq $p) { return 'naoexiste' }
    if ([string]$p.SignatureFallbackOrder -like 'MMPC*' -and [int]$p.SignatureUpdateInterval -gt 0) { return 'desligado' }
    return 'ligado'
}
function CaminhoMpCmdRun {
    try {
        $novo = Get-ChildItem -LiteralPath (Join-Path $env:ProgramData 'Microsoft\Windows Defender\Platform') -Directory -ErrorAction Stop | Sort-Object LastWriteTime | Select-Object -Last 1
        $exe = Join-Path $novo.FullName 'MpCmdRun.exe'
        if (Test-Path -LiteralPath $exe) { return $exe }
    } catch { }
    return (Join-Path $env:ProgramFiles 'Windows Defender\MpCmdRun.exe')
}
function BuscarVacina {
    $antes = SituacaoDefender
    $r = RodarEspera (CaminhoMpCmdRun) '-SignatureUpdate -MMPC' 420
    $depois = SituacaoDefender
    if ($null -eq $depois) { return 'não consegui ler o antivírus' }
    if ($r.Erro -or $r.Codigo -ne 0) { return ('a busca não terminou agora (' + $r.Erro + ' ' + $r.Codigo + '). O antivírus tenta de novo sozinho') }
    if ($null -ne $antes -and [string]$antes.AntivirusSignatureVersion -eq [string]$depois.AntivirusSignatureVersion) { return ('a vacina já era a mais nova: ' + $depois.AntivirusSignatureVersion) }
    return ('vacina atualizada: ' + $antes.AntivirusSignatureVersion + ' -> ' + $depois.AntivirusSignatureVersion)
}
function AplicarVacinas {
    $p = PreferenciasDefender
    if ($null -eq $p) { return (Resposta 'pulou' 'o Defender não respondeu. Se você usa outro antivírus, ele cuida das próprias vacinas') }
    $extras = Guardado 'extras'
    if (-not $extras.ContainsKey('vacinas')) { $extras['vacinas'] = [pscustomobject]@{ Ordem = [string]$p.SignatureFallbackOrder; Intervalo = [int]$p.SignatureUpdateInterval } }
    $ja = ((EstadoVacinas) -eq 'desligado')
    if (-not $ja) {
        try { Set-MpPreference -SignatureFallbackOrder 'MMPC | MicrosoftUpdateServer' -SignatureUpdateInterval 4 -ErrorAction Stop } catch { return (Resposta 'falha' $_.Exception.Message) }
        if ((EstadoVacinas) -ne 'desligado') { return (Resposta 'falha' 'o Defender não aceitou a mudança') }
        Detalhe 'o Defender procura vacina a cada 4 horas, direto no site da Microsoft'
    }
    Detalhe (BuscarVacina)
    if ($ja) { return (Resposta 'ja' '') }
    return (Resposta 'ok' '')
}
function VoltarVacinas([bool]$exato) {
    $extras = Guardado 'extras'
    $ordem = 'MicrosoftUpdateServer | MMPC'
    $intervalo = 0
    if ($extras.ContainsKey('vacinas')) {
        if ([string]$extras['vacinas'].Ordem) { $ordem = [string]$extras['vacinas'].Ordem }
        $intervalo = [int]$extras['vacinas'].Intervalo
    } elseif ($exato) { return (Resposta 'ja' '') }
    if ((EstadoVacinas) -ne 'desligado') { return (Resposta 'ja' '') }
    try { Set-MpPreference -SignatureFallbackOrder $ordem -SignatureUpdateInterval $intervalo -ErrorAction Stop } catch { return (Resposta 'falha' $_.Exception.Message) }
    Detalhe 'o Defender volta a receber vacina pelo Windows Update'
    return (Resposta 'ok' '')
}
function EstadoClassico {
    if (Test-Path -LiteralPath ($chaveClassico + '\InprocServer32')) { return 'desligado' }
    return 'ligado'
}
function AplicarClassico {
    if ((EstadoClassico) -eq 'desligado') { return (Resposta 'ja' '') }
    try {
        New-Item -Path ($chaveClassico + '\InprocServer32') -Force -ErrorAction Stop | Out-Null
        Set-Item -LiteralPath ($chaveClassico + '\InprocServer32') -Value '' -ErrorAction Stop
    } catch { return (Resposta 'falha' $_.Exception.Message) }
    (Guardado 'extras')['classico'] = $true
    $estadoRun.Reiniciar = $true
    Detalhe 'menu antigo de volta, vale ao reiniciar'
    return (Resposta 'ok' '')
}
function VoltarClassico([bool]$exato) {
    if ($exato -and -not (Guardado 'extras').ContainsKey('classico')) { return (Resposta 'ja' '') }
    if ((EstadoClassico) -ne 'desligado') { return (Resposta 'ja' '') }
    try { Remove-Item -LiteralPath $chaveClassico -Recurse -Force -ErrorAction Stop } catch { return (Resposta 'falha' $_.Exception.Message) }
    $estadoRun.Reiniciar = $true
    Detalhe 'menu do Windows 11 de volta, vale ao reiniciar'
    return (Resposta 'ok' '')
}
function MemoriaFixa {
    $pf = Get-CimInstance Win32_PageFileSetting -ErrorAction Stop | Where-Object { $_.Name -like 'C:*' } | Select-Object -First 1
    return ($null -ne $pf -and [long]$pf.InitialSize -eq 16384 -and [long]$pf.MaximumSize -eq 32768)
}
function EstadoMemoria {
    $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction Stop
    if ([long]$cs.TotalPhysicalMemory -gt 18GB) { return 'naoexiste' }
    if (-not $cs.AutomaticManagedPagefile -and (MemoriaFixa)) { return 'desligado' }
    return 'ligado'
}
function AplicarMemoria {
    $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction Stop
    if ([long]$cs.TotalPhysicalMemory -gt 18GB) { return (Resposta 'naoexiste' 'este PC tem mais de 16 GB de memória, então não precisa') }
    if (-not $cs.AutomaticManagedPagefile -and (MemoriaFixa)) { return (Resposta 'ja' '') }
    $extras = Guardado 'extras'
    if (-not $extras.ContainsKey('memoria')) {
        $arquivos = @(Get-CimInstance Win32_PageFileSetting -ErrorAction Stop | ForEach-Object { [pscustomobject]@{ Nome = [string]$_.Name; Inicial = [long]$_.InitialSize; Maximo = [long]$_.MaximumSize } })
        $extras['memoria'] = [pscustomobject]@{ Automatica = [bool]$cs.AutomaticManagedPagefile; Arquivos = $arquivos }
        [void](SalvarGuardado)
    }
    $livre = [long]0
    try { $livre = [long](New-Object System.IO.DriveInfo('C')).AvailableFreeSpace } catch { }
    if ($livre -lt 34GB) { return (Resposta 'pulou' ('o C: tem ' + [Math]::Floor($livre / 1GB) + ' GB livres, e eu preciso de 34 GB. Libere espaço e rode de novo')) }
    if ($cs.AutomaticManagedPagefile) { Set-CimInstance -InputObject $cs -Property @{ AutomaticManagedPagefile = $false } -ErrorAction Stop }
    $pf = Get-CimInstance Win32_PageFileSetting -ErrorAction Stop | Where-Object { $_.Name -like 'C:*' } | Select-Object -First 1
    if ($null -eq $pf) { $pf = New-CimInstance -ClassName Win32_PageFileSetting -Property @{ Name = 'C:\pagefile.sys' } -ErrorAction Stop }
    Set-CimInstance -InputObject $pf -Property @{ InitialSize = [uint32]16384; MaximumSize = [uint32]32768 } -ErrorAction Stop
    if (-not (MemoriaFixa)) { return (Resposta 'falha' 'o Windows não guardou o tamanho novo') }
    $estadoRun.Reiniciar = $true
    Detalhe 'arquivo de paginação: de 16 a 32 GB no C:, vale depois de reiniciar'
    return (Resposta 'ok' '')
}
function VoltarMemoria([bool]$exato) {
    $extras = Guardado 'extras'
    if ($exato -and -not $extras.ContainsKey('memoria')) { return (Resposta 'ja' '') }
    $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction Stop
    $fixos = @()
    if ($extras.ContainsKey('memoria') -and -not [bool]$extras['memoria'].Automatica) { $fixos = @(@($extras['memoria'].Arquivos) | Where-Object { $null -ne $_ -and ($exato -or -not ([long]$_.Inicial -eq 16384 -and [long]$_.Maximo -eq 32768)) }) }
    if ($fixos.Count -eq 0) {
        if ($cs.AutomaticManagedPagefile) { return (Resposta 'ja' '') }
        Set-CimInstance -InputObject $cs -Property @{ AutomaticManagedPagefile = $true } -ErrorAction Stop
        $estadoRun.Reiniciar = $true
        Detalhe 'arquivo de paginação: o Windows volta a cuidar do tamanho. Se um jogo fechar por falta de memória, aplique este item de novo'
        return (Resposta 'ok' '')
    }
    $mudou = $false
    if ($cs.AutomaticManagedPagefile) { Set-CimInstance -InputObject $cs -Property @{ AutomaticManagedPagefile = $false } -ErrorAction Stop; $mudou = $true }
    foreach ($f in $fixos) {
        $pf = Get-CimInstance Win32_PageFileSetting -ErrorAction Stop | Where-Object { [string]$_.Name -eq [string]$f.Nome } | Select-Object -First 1
        if ($null -ne $pf -and [long]$pf.InitialSize -eq [long]$f.Inicial -and [long]$pf.MaximumSize -eq [long]$f.Maximo) { continue }
        if ($null -eq $pf) { $pf = New-CimInstance -ClassName Win32_PageFileSetting -Property @{ Name = [string]$f.Nome } -ErrorAction Stop }
        Set-CimInstance -InputObject $pf -Property @{ InitialSize = [uint32]$f.Inicial; MaximumSize = [uint32]$f.Maximo } -ErrorAction Stop
        $mudou = $true
    }
    if (-not $mudou) { return (Resposta 'ja' '') }
    $estadoRun.Reiniciar = $true
    Detalhe 'arquivo de paginação: tamanho de antes'
    return (Resposta 'ok' '')
}
function TrimDesligado {
    $v = LerValorReg $chaveArquivos 'DisableDeleteNotification'
    return ($v.Existia -and [int]$v.Valor -eq 1)
}
function EstadoTrim {
    $s = SituacaoTarefa '\Microsoft\Windows\Defrag\' 'ScheduledDefrag'
    if ($s -eq '') { return 'naoexiste' }
    if ($s -eq 'Disabled' -or (TrimDesligado)) { return 'ligado' }
    return 'desligado'
}
function AplicarTrim {
    $s = EstadoTrim
    if ($s -eq 'naoexiste') { return (Resposta 'naoexiste' 'este Windows não tem a tarefa de otimização') }
    $tarefa = SituacaoTarefa '\Microsoft\Windows\Defrag\' 'ScheduledDefrag'
    $extras = Guardado 'extras'
    if (-not $extras.ContainsKey('trim')) { $extras['trim'] = ($tarefa -ne 'Disabled') }
    if ($s -eq 'desligado') { return (Resposta 'ja' '') }
    if (TrimDesligado) {
        $r = DefinirValor $chaveArquivos 'DisableDeleteNotification' 'DWord' 0
        if ($r.Codigo -eq 'falha') { return $r }
        $estadoRun.Reiniciar = $true
        if ($tarefa -ne 'Disabled') { return (Resposta 'ok' '') }
    }
    $erro = MudarTarefa '\Microsoft\Windows\Defrag\' 'ScheduledDefrag' $true
    if ($erro) { return (Resposta 'falha' $erro) }
    Detalhe 'estava desligada: liguei a otimização semanal'
    return (Resposta 'ok' '')
}
function VoltarTrim([bool]$exato) {
    $extras = Guardado 'extras'
    if (-not $exato -or -not $extras.ContainsKey('trim') -or [bool]$extras['trim'] -or (EstadoTrim) -ne 'desligado') { return (Resposta 'ja' 'ligada já é o padrão do Windows') }
    $erro = MudarTarefa '\Microsoft\Windows\Defrag\' 'ScheduledDefrag' $false
    if ($erro) { return (Resposta 'falha' $erro) }
    Detalhe 'otimização semanal: desligada, como estava antes'
    return (Resposta 'ok' '')
}
$chavePrioridade = 'HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl'
function EstadoPrioridade {
    $v = LerValorReg $chavePrioridade 'Win32PrioritySeparation'
    if ($v.Existia -and [int]$v.Valor -eq 24) { return 'ligado' }
    return 'desligado'
}
function AplicarPrioridade {
    if ((EstadoPrioridade) -eq 'desligado') { return (Resposta 'ja' '') }
    return (DefinirValor $chavePrioridade 'Win32PrioritySeparation' 'DWord' 2)
}
function VoltarPrioridade([bool]$exato) {
    if (-not $exato) { return (Resposta 'ja' 'este já é o padrão do Windows') }
    return (VoltarValor $chavePrioridade 'Win32PrioritySeparation' 'DWord' 2 $null $true)
}
function CaminhosAtalhosEdge {
    $lista = New-Object System.Collections.ArrayList
    foreach ($base in @((Join-Path $env:Public 'Desktop'), (Join-Path $env:USERPROFILE 'Desktop'), [Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('CommonDesktopDirectory'), (Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs'), (Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs'), (Join-Path $env:APPDATA 'Microsoft\Internet Explorer\Quick Launch'))) {
        if (-not $base) { continue }
        $caminho = Join-Path $base 'Microsoft Edge.lnk'
        if (@($lista | ForEach-Object { ([string]$_).ToLowerInvariant() }) -notcontains $caminho.ToLowerInvariant()) { [void]$lista.Add($caminho) }
    }
    return @(@($lista) | Where-Object { Test-Path -LiteralPath $_ })
}
function AtalhosGuardados {
    return @(@((Guardado 'extras')['atalhos']) | Where-Object { $null -ne $_ -and (Test-Path -LiteralPath ([string]$_.Bak)) })
}
function EstadoEdgeAtalhos {
    if (@(CaminhosAtalhosEdge).Count -gt 0) { return 'ligado' }
    return 'desligado'
}
function AplicarEdgeAtalhos {
    $achados = @(CaminhosAtalhosEdge)
    if ($achados.Count -eq 0) { return (Resposta 'ja' '') }
    $destino = Join-Path $pasta 'atalhos-edge'
    $extras = Guardado 'extras'
    $lista = New-Object System.Collections.ArrayList
    foreach ($a in @(AtalhosGuardados)) { [void]$lista.Add($a) }
    try {
        New-Item -ItemType Directory -Force -Path $destino -ErrorAction Stop | Out-Null
        foreach ($original in $achados) {
            $n = 1
            while (Test-Path -LiteralPath (Join-Path $destino ([string]$n + '_Microsoft Edge.lnk'))) { $n++ }
            $copia = Join-Path $destino ([string]$n + '_Microsoft Edge.lnk')
            Move-Item -LiteralPath $original -Destination $copia -Force -ErrorAction Stop
            [void]$lista.Add([pscustomobject]@{ Orig = [string]$original; Bak = $copia })
            $extras['atalhos'] = @($lista)
            Detalhe ('atalho guardado: ' + $original)
        }
    } catch { return (Resposta 'falha' $_.Exception.Message) }
    return (Resposta 'ok' '')
}
function CriarAtalhoEdge {
    $exe = ''
    foreach ($raiz in @([string]${env:ProgramFiles(x86)}, [string]$env:ProgramFiles)) {
        if ($raiz -and -not $exe -and (Test-Path -LiteralPath (Join-Path $raiz 'Microsoft\Edge\Application\msedge.exe'))) { $exe = Join-Path $raiz 'Microsoft\Edge\Application\msedge.exe' }
    }
    if (-not $exe) { return (Resposta 'naoexiste' 'o Edge não está instalado') }
    try {
        $casca = New-Object -ComObject WScript.Shell -ErrorAction Stop
        $atalho = $casca.CreateShortcut((Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs\Microsoft Edge.lnk'))
        $atalho.TargetPath = $exe
        $atalho.Save()
    } catch { return (Resposta 'falha' $_.Exception.Message) }
    Detalhe 'atalho criado de novo no menu Iniciar'
    return (Resposta 'ok' '')
}
function VoltarEdgeAtalhos([bool]$exato) {
    $guardados = @(AtalhosGuardados)
    if ($guardados.Count -eq 0) {
        if ($exato -or (EstadoEdgeAtalhos) -ne 'desligado') { return (Resposta 'ja' '') }
        return (CriarAtalhoEdge)
    }
    $restam = New-Object System.Collections.ArrayList
    $erros = New-Object System.Collections.ArrayList
    foreach ($a in $guardados) {
        try {
            if (Test-Path -LiteralPath ([string]$a.Orig)) { Remove-Item -LiteralPath ([string]$a.Bak) -Force -ErrorAction Stop }
            else { Move-Item -LiteralPath ([string]$a.Bak) -Destination ([string]$a.Orig) -Force -ErrorAction Stop; Detalhe ('atalho de volta: ' + $a.Orig) }
        } catch { [void]$restam.Add($a); [void]$erros.Add($_.Exception.Message) }
    }
    (Guardado 'extras')['atalhos'] = @($restam)
    if ($erros.Count -gt 0) { return (Resposta 'falha' (@($erros) -join ' | ')) }
    return (Resposta 'ok' '')
}
function EstadoAssinaturas {
    if (-not (ServicoExiste 'CryptSvc')) { return 'naoexiste' }
    if ((ModoAtual 'CryptSvc') -in @('auto', 'delayed-auto')) { return 'desligado' }
    return 'ligado'
}
function AplicarAssinaturas {
    if (-not (ServicoExiste 'CryptSvc')) { return (Resposta 'naoexiste' '') }
    if ((EstadoAssinaturas) -eq 'desligado') { [void](IniciarServico 'CryptSvc'); return (Resposta 'ja' '') }
    $antes = ModoAtual 'CryptSvc'
    $r = DefinirModo 'CryptSvc' 'auto'
    if (-not $r.Ok) { return (Resposta 'falha' $r.Detalhe) }
    $nota = ', vale ao reiniciar'
    if ($r.Metodo -eq 'registro') { $estadoRun.Reiniciar = $true } else { $nota = IniciarServico 'CryptSvc' }
    Detalhe ('serviço CryptSvc: ' + (NomeModo $antes) + ' -> Automático' + $nota)
    return (Resposta 'ok' '')
}
function EstadoSemSysmain {
    if (-not (ServicoExiste 'SysMain')) { return 'naoexiste' }
    if ((ModoAtual 'SysMain') -ne 'disabled') { return 'ligado' }
    $info = LerSeguranca 'SysMain'
    if ($null -ne $info -and (EstaTravada $info.Seguranca)) { return 'desligado' }
    return 'solto'
}
function AplicarSemSysmain {
    $r = BloquearServico 'SysMain'
    if ($r.Codigo -notin @('ok', 'ja')) { return $r }
    (Guardado 'extras').Remove('compressao')
    MarcarAplicado $porUid['desempenho:sysmain'] $false
    if ($r.Codigo -eq 'ok') { $estadoRun.Reiniciar = $true }
    return $r
}
function VoltarSemSysmain {
    if ((EstadoSemSysmain) -notin @('desligado', 'solto')) { return (Resposta 'ja' '') }
    $r = AplicarSysmain
    if ($r.Codigo -in @('ok', 'ja')) { MarcarAplicado $porUid['desempenho:sysmain'] $true }
    return $r
}
function ListaPlanos {
    return (& powercfg.exe /list 2>&1 | Out-String)
}
function ApagarPlanoCriado {
    $extras = Guardado 'extras'
    if (-not $extras.ContainsKey('planocriado') -or -not [bool]$extras['planocriado']) { return }
    if ((PlanoAtivo) -eq $planoCriadoAntigo) { return }
    if ((ListaPlanos) -match $planoCriadoAntigo) { & powercfg.exe /delete $planoCriadoAntigo 2>&1 | Out-Null; Detalhe 'plano Desempenho Máximo: apagado' }
    $extras.Remove('planocriado')
}
function EstadoPlanoMaximo {
    $ativo = PlanoAtivo
    if ($ativo -eq '') { return 'naoexiste' }
    if ($planosMaximos -contains $ativo) { return 'desligado' }
    return 'ligado'
}
function AplicarPlanoMaximo {
    $extras = Guardado 'extras'
    if (-not $extras.ContainsKey('energia')) { $extras['energia'] = [pscustomobject]@{ Plano = (PlanoAtivo); Overlay = (OverlayAtivo) } }
    if ((EstadoPlanoMaximo) -eq 'desligado') { return (Resposta 'ja' '') }
    if ((ListaPlanos) -notmatch $planoCriadoAntigo) {
        & powercfg.exe /duplicatescheme $planosMaximos[0] $planoCriadoAntigo 2>&1 | Out-Null
        if ((ListaPlanos) -match $planoCriadoAntigo) { $extras['planocriado'] = $true }
    }
    & powercfg.exe /setactive $planoCriadoAntigo 2>&1 | Out-Null
    if ((PlanoAtivo) -eq $planoCriadoAntigo) {
        MarcarAplicado $porUid['desempenho:energia'] $false
        Detalhe 'plano de energia: Desempenho Máximo'
        return (Resposta 'ok' '')
    }
    ApagarPlanoCriado
    return (Resposta 'pulou' 'este notebook não aceita trocar de plano. O modo Melhor desempenho, do item de cima, continua valendo')
}
function VoltarPlanoMaximo([bool]$exato) {
    if ($exato -or (EstadoPlanoMaximo) -ne 'desligado') { return (Resposta 'ja' '') }
    $r = AplicarEnergia
    if ($r.Codigo -in @('ok', 'ja')) { MarcarAplicado $porUid['desempenho:energia'] $true }
    return $r
}
function PlacasDeRede {
    $lista = New-Object System.Collections.ArrayList
    $placas = @()
    try { $placas = @(Get-NetAdapter -Physical -ErrorAction Stop) } catch { $placas = @() }
    foreach ($a in $placas) {
        $pm = $null
        try { $pm = Get-NetAdapterPowerManagement -Name ([string]$a.Name) -ErrorAction Stop | Select-Object -First 1 } catch { $pm = $null }
        if ($null -eq $pm) { continue }
        $modo = [string]$pm.AllowComputerToTurnOffDevice
        if ($modo -notin @('Enabled', 'Disabled')) { continue }
        [void]$lista.Add([pscustomobject]@{ Nome = [string]$a.Name; Id = [string]$a.InterfaceGuid; Modelo = [string]$a.InterfaceDescription; Economiza = ($modo -eq 'Enabled') })
    }
    return ,$lista
}
function EstadoPlacaRede {
    $placas = PlacasDeRede
    if ($placas.Count -eq 0) { return 'naoexiste' }
    $economizam = @($placas | Where-Object { $_.Economiza }).Count
    if ($economizam -eq 0) { return 'desligado' }
    if ($economizam -eq $placas.Count) { return 'ligado' }
    return 'parcial'
}
function MudarPlacaRede($placa, [bool]$economizar) {
    $modo = 'Disabled'
    if ($economizar) { $modo = 'Enabled' }
    try {
        $pm = Get-NetAdapterPowerManagement -Name ([string]$placa.Nome) -ErrorAction Stop | Select-Object -First 1
        $pm.AllowComputerToTurnOffDevice = $modo
        $pm | Set-NetAdapterPowerManagement -NoRestart -ErrorAction Stop
    } catch { return $_.Exception.Message }
    foreach ($p in (PlacasDeRede)) { if ([string]$p.Id -eq [string]$placa.Id -and [bool]$p.Economiza -ne $economizar) { return 'o Windows não guardou a mudança' } }
    $estadoRun.Reiniciar = $true
    return ''
}
function AplicarPlacaRede {
    $placas = PlacasDeRede
    if ($placas.Count -eq 0) { return (Resposta 'naoexiste' 'a placa de rede deste PC não tem essa opção') }
    $extras = Guardado 'extras'
    if (-not $extras.ContainsKey('placas')) { $extras['placas'] = @{} }
    $respostas = New-Object System.Collections.ArrayList
    foreach ($placa in $placas) {
        if (-not $extras['placas'].ContainsKey($placa.Id)) { $extras['placas'][$placa.Id] = [bool]$placa.Economiza }
        if (-not $placa.Economiza) { [void]$respostas.Add((Resposta 'ja' '')); continue }
        $erro = MudarPlacaRede $placa $false
        if ($erro) { [void]$respostas.Add((Resposta 'falha' ($placa.Modelo + ': ' + $erro))); continue }
        Detalhe ($placa.Modelo + ': o Windows não desliga mais a placa para economizar energia')
        [void]$respostas.Add((Resposta 'ok' ''))
    }
    return (FecharRespostas $respostas)
}
function VoltarPlacaRede([bool]$exato) {
    $extras = Guardado 'extras'
    $antes = @{}
    if ($extras.ContainsKey('placas')) { $antes = $extras['placas'] }
    $respostas = New-Object System.Collections.ArrayList
    foreach ($placa in (PlacasDeRede)) {
        $economizava = $true
        if ($antes.ContainsKey($placa.Id)) { $economizava = [bool]$antes[$placa.Id] } elseif ($exato) { continue }
        if (-not $economizava -or $placa.Economiza) { [void]$respostas.Add((Resposta 'ja' '')); continue }
        $erro = MudarPlacaRede $placa $true
        if ($erro) { [void]$respostas.Add((Resposta 'falha' ($placa.Modelo + ': ' + $erro))); continue }
        Detalhe ($placa.Modelo + ': economia de energia de volta')
        [void]$respostas.Add((Resposta 'ok' ''))
    }
    if ($respostas.Count -eq 0) { return (Resposta 'ja' '') }
    return (FecharRespostas $respostas)
}
function TestarServicosDesligados($lista) {
    $total = 0
    $ligaram = New-Object System.Collections.ArrayList
    foreach ($item in $lista) {
        foreach ($s in @($item.Servicos | Where-Object { $null -ne $_ })) {
            $nome = [string]$s.Nome
            if (-not (ServicoExiste $nome) -or (ModoAtual $nome) -ne 'disabled') { continue }
            $total++
            try { & sc.exe start $nome 2>&1 | Out-Null } catch { }
            Start-Sleep -Milliseconds 120
            $svc = ObterServico $nome
            if ($null -eq $svc -or [string]$svc.Status -eq 'Stopped') { continue }
            [void](PararServico $nome)
            [void]$ligaram.Add($nome)
        }
    }
    if ($total -eq 0) { return }
    if ($ligaram.Count -eq 0) { Aviso ('[PRONTO] Tentei ligar ' + (Flexao $total 'o serviço desativado e ele não ligou.' ('os ' + $total + ' serviços desativados e nenhum ligou.'))) 'Green'; return }
    $estadoRun.Reiniciar = $true
    Aviso ('Estes serviços só param de vez depois de reiniciar: ' + (@($ligaram) -join ', ')) 'Yellow'
}
function SituacaoDaCriptografia {
    $v = $null
    try { $v = Get-CimInstance -Namespace 'root\CIMV2\Security\MicrosoftVolumeEncryption' -ClassName 'Win32_EncryptableVolume' -Filter "DriveLetter='C:'" -ErrorAction Stop | Select-Object -First 1 } catch { $v = $null }
    if ($null -eq $v) { return -1 }
    try {
        $r = Invoke-CimMethod -InputObject $v -MethodName GetConversionStatus -ErrorAction Stop
        if ([int]$r.ReturnValue -eq 0) { return [int]$r.ConversionStatus }
    } catch { }
    return -1
}
function MostrarCriptografia {
    $situacao = SituacaoDaCriptografia
    if ($situacao -lt 0) { return }
    switch ($situacao) {
        0 { Aviso 'Disco C: sem criptografia, e o Windows não liga sozinho' 'Gray' }
        3 { Aviso 'Disco C: a criptografia está sendo tirada. Deixe o notebook ligado até acabar' 'Yellow' }
        5 { Aviso 'Disco C: a criptografia está sendo tirada. Deixe o notebook ligado até acabar' 'Yellow' }
        default { Aviso 'Disco C: criptografado. Eu não tiro a criptografia: só impeço que ela seja ligada sozinha. Para tirar, use Configurações > Privacidade e segurança > Criptografia do dispositivo' 'Gray' }
    }
}
function FazerCopias {
    Titulo 'Antes de mudar: cópias de segurança'
    $recente = $null
    try { $recente = Get-ChildItem -LiteralPath $pasta -Directory -Filter 'copias-*' -ErrorAction Stop | Where-Object { $_.CreationTime -gt (Get-Date).AddHours(-24) } | Select-Object -Last 1 } catch { $recente = $null }
    if ($null -ne $recente) { Aviso ('[PRONTO] Já há uma cópia de hoje em ' + $recente.FullName + '.') 'Green'; return }
    Aviso 'O que faço: copio as partes do registro, os serviços e as tarefas que vou mudar.' 'DarkCyan'
    $destino = Join-Path $pasta ('copias-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
    $chaves = 0
    $quantosServicos = 0
    $quantasTarefas = 0
    try {
        foreach ($parte in @('registro', 'servicos', 'tarefas')) { New-Item -ItemType Directory -Force -Path (Join-Path $destino $parte) -ErrorAction Stop | Out-Null }
        foreach ($chave in $chavesCopia) {
            & reg.exe export $chave (Join-Path $destino ('registro\' + ($chave -replace '[\\ :{}]', '_') + '.reg')) /y 2>&1 | Out-Null
            if ($LASTEXITCODE -eq 0) { $chaves++ }
        }
        foreach ($nome in @($itens | ForEach-Object { $_.Servicos } | Where-Object { $null -ne $_ } | ForEach-Object { [string]$_.Nome } | Select-Object -Unique)) {
            if (-not (ServicoExiste $nome)) { continue }
            & reg.exe export ('HKLM\SYSTEM\CurrentControlSet\Services\' + $nome) (Join-Path $destino ('servicos\' + $nome + '.reg')) /y 2>&1 | Out-Null
            if ($LASTEXITCODE -eq 0) { $quantosServicos++ }
        }
        foreach ($t in @($itens | ForEach-Object { $_.Tarefas } | Where-Object { $null -ne $_ })) {
            try {
                $texto = Export-ScheduledTask -TaskPath ([string]$t.Pasta) -TaskName ([string]$t.Nome) -ErrorAction Stop
                if ($texto) { [System.IO.File]::WriteAllText((Join-Path $destino ('tarefas\' + (([string]$t.Pasta + [string]$t.Nome) -replace '[\\/:*?"<>|{} ]', '_') + '.xml')), [string]$texto, [System.Text.Encoding]::Unicode); $quantasTarefas++ }
            } catch { }
        }
    } catch { Aviso ('[ATENÇÃO] A cópia não terminou (' + $_.Exception.Message + '). Sigo assim mesmo: cada valor antigo também fica em ' + $arquivoGuardado + '.') 'Yellow'; return }
    Aviso ('[PRONTO] Copiei ' + $chaves + ' partes do registro, ' + $quantosServicos + ' serviços e ' + $quantasTarefas + ' tarefas para ' + $destino + '.') 'Green'
}
function RegiaoDoEdge([string]$texto) {
    try { $j = $texto | ConvertFrom-Json -ErrorAction Stop } catch { return '' }
    foreach ($p in @($j.policies)) { if ($null -ne $p -and [string]$p.'$comment' -eq 'Edge is uninstallable.') { return [string]$p.defaultState } }
    return ''
}
function DevolverArquivoDoEdge {
    $copia = 'C:\backup-edge\IntegratedServicesRegionPolicySet.json.bak'
    $arquivo = Join-Path $env:SystemRoot 'System32\IntegratedServicesRegionPolicySet.json'
    if (-not (Test-Path -LiteralPath $copia) -or -not (Test-Path -LiteralPath $arquivo)) { return }
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    $original = ''
    $atual = ''
    try {
        $original = [System.IO.File]::ReadAllText($copia, $utf8)
        $atual = [System.IO.File]::ReadAllText($arquivo, $utf8)
    } catch { return }
    if ((RegiaoDoEdge $original) -ne 'disabled' -or (RegiaoDoEdge $atual) -ne 'enabled') { return }
    $padrao = '(?s)("\$comment":\s*"' + [regex]::Escape('Edge is uninstallable.') + '"(?:(?!"\$comment").)*?"defaultState":\s*")enabled(")'
    $novo = (New-Object System.Text.RegularExpressions.Regex($padrao)).Replace($atual, '${1}disabled${2}', 1)
    if ((RegiaoDoEdge $novo) -ne 'disabled') { return }
    try {
        & takeown.exe /f $arquivo /a 2>&1 | Out-Null
        & icacls.exe $arquivo /grant '*S-1-5-32-544:F' 2>&1 | Out-Null
        if ($novo -eq $original) { [System.IO.File]::WriteAllBytes($arquivo, [System.IO.File]::ReadAllBytes($copia)) }
        else { [System.IO.File]::WriteAllText($arquivo, $novo, $utf8) }
        & icacls.exe $arquivo /grant:r '*S-1-5-32-544:RX' 2>&1 | Out-Null
        & icacls.exe $arquivo /setowner '*S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464' 2>&1 | Out-Null
    } catch { }
    $lido = ''
    try { $lido = [System.IO.File]::ReadAllText($arquivo, $utf8) } catch { }
    if ($lido -eq $novo) { Aviso 'O arquivo do Windows que o antigo remover-edge.bat tinha alterado voltou ao original.' 'Green' }
    else { Aviso 'O arquivo do Windows que o antigo remover-edge.bat alterou não voltou. A cópia está em C:\backup-edge.' 'Yellow' }
}
function AppProtegido([string]$nome) {
    if ($appsLiberados -contains $nome) { return $false }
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
    $memoria.Instalados = $null
    try { $memoria.Instalados = @(Get-AppxPackage -AllUsers -ErrorAction Stop | Where-Object { InstaladoParaAlguem $_ }) } catch { }
}
function PacotesInstalados([string]$nome) {
    try { return @(Get-AppxPackage -AllUsers -Name $nome -ErrorAction Stop | Where-Object { InstaladoParaAlguem $_ }) } catch { return @() }
}
function PacotesParados([string]$nome) {
    try { return @(Get-AppxPackage -AllUsers -Name $nome -ErrorAction Stop | Where-Object { -not (InstaladoParaAlguem $_) -and $_.InstallLocation -and (Test-Path -LiteralPath (Join-Path $_.InstallLocation 'AppxManifest.xml')) } | Sort-Object -Property @{ Expression = { try { [version]$_.Version } catch { [version]'0.0' } } } -Descending) } catch { return @() }
}
function ChaveDeprovision([string]$familia) {
    return ('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Appx\AppxAllUserStore\Deprovisioned\' + $familia)
}
function TirarPacote($p) {
    $completo = [string]$p.PackageFullName
    $nome = [string]$p.Name
    $ultimo = ''
    try { Remove-AppxPackage -Package $completo -ErrorAction Stop } catch { $ultimo = $_.Exception.Message }
    foreach ($r in @(PacotesInstalados $nome)) {
        foreach ($u in @($r.PackageUserInformation | Where-Object { $null -ne $_ -and [string]$_.InstallState -eq 'Installed' })) {
            $sid = [string]$u.UserSecurityId
            if ($sid -notmatch '^S-1-') { try { $sid = [string]$u.UserSecurityId.Sid } catch { $sid = '' } }
            if ($sid -match 'S-1-[0-9-]+') { $sid = $matches[0] } else { continue }
            try { Remove-AppxPackage -Package ([string]$r.PackageFullName) -User $sid -ErrorAction Stop } catch { $ultimo = $_.Exception.Message }
        }
    }
    foreach ($r in @(PacotesInstalados $nome)) { try { Remove-AppxPackage -Package ([string]$r.PackageFullName) -AllUsers -ErrorAction Stop } catch { $ultimo = $_.Exception.Message } }
    if (@(PacotesInstalados $nome).Count -eq 0) { return '' }
    if (-not $ultimo) { $ultimo = 'continua instalado' }
    return $ultimo
}
function MudarGuarda([string]$familia, [bool]$guardar) {
    try {
        Add-Type -AssemblyName System.Runtime.WindowsRuntime -ErrorAction Stop
        [void][Windows.Management.Deployment.PackageManager, Windows.Management.Deployment, ContentType = WindowsRuntime]
        $gerente = New-Object Windows.Management.Deployment.PackageManager
        $pedido = $null
        if ($guardar) { $pedido = $gerente.ProvisionPackageForAllUsersAsync($familia) } else { $pedido = $gerente.DeprovisionPackageForAllUsersAsync($familia) }
        $molde = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperationWithProgress`2' } | Select-Object -First 1
        $tarefa = $molde.MakeGenericMethod([Windows.Management.Deployment.DeploymentResult], [Windows.Management.Deployment.DeploymentProgress]).Invoke($null, @($pedido))
        if (-not $tarefa.Wait(120000)) { return 'o Windows demorou demais' }
        return ''
    } catch { return $_.Exception.Message }
}
function PedirCopia([string]$pac, $familias) {
    if ($guardarAntes -notcontains $pac) { return }
    foreach ($familia in $familias) {
        $erro = MudarGuarda $familia $true
        if ($erro) { Detalhe ('o Windows não guardou uma cópia de ' + $pac + ': ' + $erro); continue }
        $extras = Guardado 'extras'
        if (-not $extras.ContainsKey('guardas')) { $extras['guardas'] = @{} }
        $extras['guardas'][$familia] = $true
    }
}
function DispensarCopia([string]$pac) {
    $extras = Guardado 'extras'
    if (-not $extras.ContainsKey('guardas')) { return }
    foreach ($familia in @($extras['guardas'].Keys)) {
        if ([string]$familia -notlike ($pac + '_*')) { continue }
        if (-not (MudarGuarda ([string]$familia) $false)) { $extras['guardas'].Remove($familia) }
    }
}
function AtualizaSozinho($p) {
    if ([string]$p.Name -eq 'MSTeams') { return $true }
    try { return ([System.IO.File]::ReadAllText((Join-Path ([string]$p.InstallLocation) 'AppxManifest.xml')) -match '<\w+:AutoUpdate\b') } catch { return $false }
}
function TirarDeVez([string]$nome) {
    $erro = ''
    try {
        foreach ($p in @(Get-AppxProvisionedPackage -Online -ErrorAction Stop | Where-Object { [string]$_.DisplayName -eq $nome })) { Remove-AppxProvisionedPackage -Online -PackageName ([string]$p.PackageName) -ErrorAction Stop | Out-Null }
    } catch { $erro = $_.Exception.Message }
    try {
        foreach ($p in @(Get-AppxPackage -AllUsers -Name $nome -ErrorAction Stop)) { Remove-AppxPackage -Package ([string]$p.PackageFullName) -AllUsers -ErrorAction Stop }
        $erro = ''
    } catch { $erro = $_.Exception.Message }
    if (@(PacotesInstalados $nome).Count -eq 0) { return '' }
    if (-not $erro) { $erro = 'continua instalado' }
    return $erro
}
function ImpedirVolta([string]$familia) {
    $chave = ChaveDeprovision $familia
    if (Test-Path -LiteralPath $chave) { return }
    try { New-Item -Path $chave -Force -ErrorAction Stop | Out-Null } catch { }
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
function ProgramaCopilot {
    foreach ($raiz in @('HKLM:\SOFTWARE\WOW6432Node', 'HKLM:\SOFTWARE', 'HKCU:\Software')) {
        $texto = [string](LerValorReg ($raiz + '\Microsoft\Windows\CurrentVersion\Uninstall\Microsoft Copilot') 'UninstallString').Valor
        $achado = [regex]::Match($texto, '^\s*"?(?<exe>.+?\.exe)"?\s*(?<arg>.*)$', 'IgnoreCase')
        if (-not $achado.Success) { continue }
        $exe = $achado.Groups['exe'].Value
        if ($exe -match '\\Microsoft\\Copilot\\Application\\' -and (Test-Path -LiteralPath $exe)) { return [pscustomobject]@{ Exe = $exe; Arg = $achado.Groups['arg'].Value.Trim() } }
    }
    return $null
}
function TirarProgramaCopilot {
    $codigo = 0
    foreach ($vez in 1, 2) {
        $programa = ProgramaCopilot
        if ($null -eq $programa) { return '' }
        (Guardado 'extras')['programacopilot'] = $true
        [void](SalvarGuardado)
        Get-Process -Name 'copilotapp' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
        $r = RodarEspera ([string]$programa.Exe) ([string]$programa.Arg + ' --force-uninstall') 180
        if ($r.Erro) { $codigo = $r.Erro } else { $codigo = 'código ' + $r.Codigo }
        $limite = (Get-Date).AddSeconds(30)
        while ((Get-Date) -lt $limite) {
            if ($null -eq (ProgramaCopilot)) {
                Detalhe 'programa Copilot: desinstalado pelo próprio desinstalador da Microsoft'
                if (@(PacotesInstalados $pacoteDoCopilot).Count -gt 0) { [void](TirarDeVez $pacoteDoCopilot) }
                foreach ($uid in 'apps:copilot', 'apps:office') { MarcarAplicado $porUid[$uid] $true }
                return ''
            }
            Start-Sleep -Milliseconds 700
        }
    }
    return ('programa Copilot: o desinstalador da Microsoft não tirou (' + $codigo + ')')
}
function FecharCopilotDoInstalador {
    $limite = (Get-Date).AddSeconds(25)
    while ((Get-Date) -lt $limite) {
        $abertos = @(Get-CimInstance -ClassName 'Win32_Process' -Filter "Name='copilotapp.exe'" -ErrorAction SilentlyContinue | Where-Object { [string]$_.CommandLine -like '*--from-installer*' })
        if ($abertos.Count -gt 0) {
            Start-Sleep -Seconds 3
            Get-Process -Name 'copilotapp', 'copilotapphost' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
            return
        }
        Start-Sleep -Seconds 1
    }
}
function VoltarProgramaCopilot {
    $extras = Guardado 'extras'
    if (-not $extras.ContainsKey('programacopilot')) { return '' }
    $erro = ''
    if ($null -eq (ProgramaCopilot)) {
        LiberarLoja
        Detalhe 'baixando o Copilot da Loja, pode demorar...'
        $erro = InstalarPelaLoja 'XP9CXNGPPJ97XX'
        $limite = (Get-Date).AddSeconds(90)
        while (-not $erro -and $null -eq (ProgramaCopilot) -and (Get-Date) -lt $limite) { Start-Sleep -Seconds 3 }
    }
    if ($null -eq (ProgramaCopilot)) {
        if (-not $erro) { $erro = 'a Loja terminou, mas o programa não apareceu' }
        return ('Copilot: ' + $erro)
    }
    $extras.Remove('programacopilot')
    foreach ($uid in 'apps:copilot', 'apps:office') { MarcarAplicado $porUid[$uid] $false }
    Detalhe 'programa Copilot: instalado'
    EsperarPacote $pacoteDoCopilot 40
    FecharCopilotDoInstalador
    return ''
}
function EstadoApp($item) {
    if ($null -eq $memoria.Instalados) { LerApps }
    if ($null -eq $memoria.Instalados) { return 'erro' }
    if ($item.Id -eq 'copilot' -and $null -ne (ProgramaCopilot)) { return 'ligado' }
    foreach ($pac in $item.Pacotes) {
        if (@($memoria.Instalados | Where-Object { [string]$_.Name -eq $pac }).Count -gt 0) { return 'ligado' }
    }
    if ((Guardado 'apps').ContainsKey($item.Id)) { return 'desligado' }
    if ($item.Id -eq 'copilot' -and (Guardado 'extras').ContainsKey('programacopilot')) { return 'desligado' }
    return 'ausente'
}
function CalarLinksDaGameBar {
    foreach ($nome in $linksDaGameBar) {
        $chave = 'HKCU:\Software\Classes\' + $nome
        if (Test-Path -LiteralPath ($chave + '\shell\open\command')) { continue }
        try {
            New-Item -Path ($chave + '\shell\open\command') -Force -ErrorAction Stop | Out-Null
            Set-Item -LiteralPath $chave -Value ('URL:' + $nome) -ErrorAction Stop
            foreach ($vazio in @('URL Protocol', 'NoOpenWith')) { New-ItemProperty -LiteralPath $chave -Name $vazio -PropertyType String -Value '' -Force -ErrorAction Stop | Out-Null }
            Set-Item -LiteralPath ($chave + '\shell\open\command') -Value ('"' + $env:SystemRoot + '\System32\systray.exe"') -ErrorAction Stop
        } catch { Detalhe ('Win+G pode mostrar uma janela pedindo outro aplicativo: ' + $_.Exception.Message) }
    }
}
function DevolverLinksDaGameBar {
    foreach ($nome in $linksDaGameBar) {
        $chave = 'HKCU:\Software\Classes\' + $nome
        $comando = ''
        try { $comando = [string](Get-Item -LiteralPath ($chave + '\shell\open\command') -ErrorAction Stop).GetValue('') } catch { continue }
        if ($comando -notlike '*systray.exe*') { continue }
        try { Remove-Item -LiteralPath $chave -Recurse -Force -ErrorAction Stop } catch { Detalhe ('o atalho Win+G não voltou: ' + $_.Exception.Message) }
    }
}
function GuardarFamilias([string]$id, $familias) {
    $guardados = Guardado 'apps'
    $lista = New-Object System.Collections.ArrayList
    if ($guardados.ContainsKey($id)) { foreach ($f in @($guardados[$id])) { [void]$lista.Add([string]$f) } }
    foreach ($f in @($familias)) { if ($f -and @($lista) -notcontains [string]$f) { [void]$lista.Add([string]$f) } }
    if ($lista.Count -eq 0) { return }
    $guardados[$id] = $lista
    [void](SalvarGuardado)
}
function AplicarApp($item) {
    $existia = $false
    $falhas = New-Object System.Collections.ArrayList
    foreach ($processo in @($item.Processos)) { if ($processo) { Get-Process -Name $processo -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue } }
    if ($item.Id -in @('office', 'copilot') -and $null -ne (ProgramaCopilot)) {
        $existia = $true
        GuardarFamilias 'office' @(PacotesInstalados $pacoteDoCopilot | ForEach-Object { [string]$_.PackageFamilyName })
        $erro = TirarProgramaCopilot
        if ($erro) { [void]$falhas.Add($erro) }
    }
    foreach ($pac in $item.Pacotes) {
        if (AppProtegido $pac) { Detalhe ($pac + ' é protegido, nunca removo'); continue }
        $instalados = @(PacotesInstalados $pac)
        if ($instalados.Count -eq 0) { continue }
        $existia = $true
        $familias = @($instalados | Where-Object { $_.PackageFamilyName } | ForEach-Object { [string]$_.PackageFamilyName } | Select-Object -Unique)
        GuardarFamilias ([string]$item.Id) $familias
        if (@($instalados | Where-Object { AtualizaSozinho $_ }).Count -gt 0) {
            $erro = TirarDeVez $pac
            if ($erro) { [void]$falhas.Add($pac + ': ' + $erro); continue }
            foreach ($f in $familias) { ImpedirVolta $f }
            Detalhe ('pacote ' + $pac + ': desinstalado sem deixar cópia, porque ele se atualiza sozinho e voltaria. Se você quiser de volta, baixo da Loja')
            continue
        }
        PedirCopia $pac $familias
        foreach ($p in $instalados) {
            if (@(PacotesInstalados $pac).Count -eq 0) { break }
            if ($p.NonRemovable -eq $true) { [void]$falhas.Add($pac + ': faz parte do Windows e não sai'); continue }
            $erro = TirarPacote $p
            if ($erro) { [void]$falhas.Add($pac + ': ' + $erro) }
        }
        if (@(PacotesInstalados $pac).Count -gt 0) { continue }
        if (@(PacotesParados $pac).Count -gt 0) { Detalhe ('pacote ' + $pac + ': desinstalado. O Windows guarda uma cópia para ele poder voltar') }
        else {
            foreach ($f in $familias) { ImpedirVolta $f }
            Detalhe ('pacote ' + $pac + ': desinstalado')
        }
    }
    if ($item.Id -eq 'xbox') { CalarLinksDaGameBar }
    AtualizarCacheApp $item
    if (-not $existia) { return (Resposta 'ja' 'não está instalado') }
    if ($falhas.Count -gt 0) { return (Resposta 'falha' (@($falhas) -join ' | ')) }
    return (Resposta 'ok' '')
}
function AtualizarCacheApp($item) {
    if ($null -eq $memoria.Instalados) { return }
    $nomes = @($item.Pacotes)
    $outros = @($memoria.Instalados | Where-Object { $nomes -notcontains [string]$_.Name })
    $agora = New-Object System.Collections.ArrayList
    foreach ($pac in $nomes) { foreach ($p in @(PacotesInstalados $pac)) { [void]$agora.Add($p) } }
    $memoria.Instalados = @($outros) + @($agora)
}
function VersaoWinget {
    $winget = CaminhoWinget
    if (-not $winget) { return '' }
    $texto = ''
    try { $texto = (& $winget --version 2>&1 | Out-String) } catch { return '' }
    if ($texto -match 'v?(\d+(?:\.\d+)+)') { return ('v' + $matches[1]) }
    return ''
}
function Baixar([string]$endereco, [string]$destino) {
    try { [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.ServicePointManager]::SecurityProtocol -bor [System.Net.SecurityProtocolType]::Tls12 } catch { }
    $cliente = New-Object System.Net.WebClient
    try { $cliente.DownloadFile($endereco, $destino) } finally { $cliente.Dispose() }
}
function BaixarWinget {
    if ($loja.WingetBaixado) { return $false }
    $loja.WingetBaixado = $true
    $antes = VersaoWinget
    $pasta = Join-Path $env:TEMP ('winget-' + [guid]::NewGuid().ToString('N'))
    $partes = 'DesktopAppInstaller_Dependencies.zip'
    $pacote = 'Microsoft.DesktopAppInstaller_8wekyb3d8bbwe.msixbundle'
    Detalhe 'baixando o winget da página oficial da Microsoft (uns 320 MB), pode demorar...'
    try {
        New-Item -ItemType Directory -Path $pasta -Force -ErrorAction Stop | Out-Null
        foreach ($arquivo in $partes, $pacote) { Baixar ($siteDoWinget + $arquivo) (Join-Path $pasta $arquivo) }
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        [System.IO.Compression.ZipFile]::ExtractToDirectory((Join-Path $pasta $partes), (Join-Path $pasta 'partes'))
        $tipo = 'x64'
        if ($env:PROCESSOR_ARCHITECTURE -in @('ARM64', 'x86')) { $tipo = $env:PROCESSOR_ARCHITECTURE.ToLowerInvariant() }
        $lista = @(Get-ChildItem -LiteralPath (Join-Path $pasta ('partes\' + $tipo)) -Filter '*.appx' -ErrorAction Stop | ForEach-Object { $_.FullName })
        Add-AppxPackage -Path (Join-Path $pasta $pacote) -DependencyPath $lista -ForceApplicationShutdown -ErrorAction Stop
    } catch { Detalhe ('o winget não entrou: ' + ([string]$_.Exception.Message -replace '\s+', ' ')) }
    try { Remove-Item -LiteralPath $pasta -Recurse -Force -ErrorAction Stop } catch { }
    $limite = (Get-Date).AddSeconds(40)
    while ((Get-Date) -lt $limite) {
        $agora = VersaoWinget
        if ($agora -and $agora -ne $antes) { Detalhe ('winget pronto: ' + $agora); return $true }
        Start-Sleep -Seconds 3
    }
    return $false
}
function PedirWinget {
    if ($loja.WingetPedido) { return [bool](VersaoWinget) }
    $loja.WingetPedido = $true
    Detalhe 'falta o winget, o instalador da Microsoft que eu uso'
    try { Add-AppxPackage -RegisterByFamilyName -MainPackage 'Microsoft.DesktopAppInstaller_8wekyb3d8bbwe' -ErrorAction Stop } catch { }
    $versao = VersaoWinget
    if ($versao) { Detalhe ('winget pronto: ' + $versao); return $true }
    if (BaixarWinget) { return $true }
    Detalhe 'peço o winget à Loja e espero até 6 minutos...'
    try {
        Get-CimInstance -Namespace 'root\cimv2\mdm\dmmap' -ClassName 'MDM_EnterpriseModernAppManagement_AppManagement01' -ErrorAction Stop | Invoke-CimMethod -MethodName 'UpdateScanMethod' -ErrorAction Stop | Out-Null
    } catch {
        Detalhe ('a Loja não aceitou o pedido: ' + $_.Exception.Message)
        return $false
    }
    $limite = (Get-Date).AddSeconds(360)
    while ((Get-Date) -lt $limite) {
        $versao = VersaoWinget
        if ($versao) { Detalhe ('winget pronto: ' + $versao); return $true }
        Start-Sleep -Seconds 5
    }
    return $false
}
function AtualizarWinget {
    if ($loja.WingetTentado) { return $false }
    $loja.WingetTentado = $true
    $antes = VersaoWinget
    Detalhe ('a Loja recusou este winget, que é antigo (' + $antes + '). Atualizo o winget e tento de novo')
    [void](RodarEspera (CaminhoWinget) 'upgrade --id Microsoft.AppInstaller --source winget --accept-package-agreements --accept-source-agreements --silent' 600)
    $limite = (Get-Date).AddSeconds(60)
    while ((Get-Date) -lt $limite) {
        $agora = VersaoWinget
        if ($agora -and $agora -ne $antes) { Detalhe ('winget atualizado: ' + $antes + ' -> ' + $agora); return $true }
        Start-Sleep -Seconds 3
    }
    return (BaixarWinget)
}
function InstalarDoSite([string]$endereco) {
    try { Add-AppxPackage -Path $endereco -ErrorAction Stop; return '' } catch { return ([string]$_.Exception.Message -replace '\s+', ' ') }
}
function InstalarPelaLoja([string]$codigoLoja) {
    foreach ($vez in 1, 2) {
        $winget = CaminhoWinget
        if (-not $winget) {
            if (-not (PedirWinget)) { return 'sem winget' }
            $winget = CaminhoWinget
        }
        $r = RodarEspera $winget ('install --id ' + $codigoLoja + ' --source msstore --accept-package-agreements --accept-source-agreements --silent') 900
        if ($r.Erro) { return ('winget: ' + $r.Erro) }
        if ($r.Codigo -eq 0) { return '' }
        if ($r.Codigo -eq $wingetNaoAchou) { return 'a Loja não achou este aplicativo pelo código dele' }
        if ($r.Codigo -ne $wingetRecusado -or -not (AtualizarWinget)) { return ('winget código ' + $r.Codigo) }
    }
    return 'a Loja recusou o winget'
}
function LiberarLoja {
    if ($loja.Aberta) { return }
    $loja.Aberta = $true
    $loja.Situacao = ''
    if (-not (ServicoExiste 'wuauserv')) { return }
    if ((ModoAtual 'wuauserv') -ne 'disabled') { return }
    $loja.Situacao = 'travado'
    LerApps
    if ($null -ne $memoria.Instalados) { $loja.Antes = @($memoria.Instalados | ForEach-Object { [string]$_.Name } | Select-Object -Unique) }
    Detalhe 'a Loja precisa do Windows Update para instalar: libero agora e travo de novo no fim'
    [void](LiberarServico 'wuauserv' 'demand' $false)
}
function FecharLoja {
    if (-not $loja.Aberta) { return }
    $loja.Aberta = $false
    if (-not $loja.Situacao) { return }
    $loja.Situacao = ''
    [void](BloquearServico 'wuauserv')
}
function TirarOQueVeioJunto($lista) {
    if ($null -eq $loja.Antes) { return }
    $antes = @($loja.Antes)
    $loja.Antes = $null
    LerApps
    $novos = @($memoria.Instalados | ForEach-Object { [string]$_.Name } | Where-Object { $antes -notcontains $_ } | Select-Object -Unique)
    if ($novos.Count -eq 0) { return }
    $pedidos = @($lista | ForEach-Object { [string]$_.Uid })
    foreach ($item in $itens) {
        if ($item.Tipo -ne 'app' -or $pedidos -contains [string]$item.Uid -or -not (Guardado 'aplicados').ContainsKey([string]$item.Uid)) { continue }
        if (@($item.Pacotes | Where-Object { $novos -contains $_ }).Count -eq 0) { continue }
        Aviso ('O Windows aproveitou a Loja aberta e instalou sozinho: ' + $item.Nome + '. Tiro de novo.') 'Yellow'
        [void](AplicarItem $item)
        [void](AvisarEstado $item)
    }
}
function RegistrarCopia([string]$manifesto) {
    try { Add-AppxPackage -DisableDevelopmentMode -Register $manifesto -ErrorAction Stop; return '' } catch { return ([string]$_.Exception.Message -replace '\s+', ' ') }
}
function RegistrarComImpressao([string]$manifesto) {
    $info = LerSeguranca 'Spooler'
    $travado = ($null -ne $info -and (EstaTravada $info.Seguranca))
    Detalhe 'este aplicativo só entra com a impressão ligada: ligo por um instante e desativo de novo'
    [void](LiberarServico 'Spooler' 'auto' $true)
    $erro = RegistrarCopia $manifesto
    if ($travado) { [void](BloquearServico 'Spooler') } else { [void](DefinirModo 'Spooler' 'disabled'); [void](PararServico 'Spooler') }
    return $erro
}
function VoltarPacote([string]$pac) {
    if (@(PacotesInstalados $pac).Count -gt 0) { return $true }
    foreach ($p in @(PacotesParados $pac)) {
        $manifesto = Join-Path $p.InstallLocation 'AppxManifest.xml'
        $erro = RegistrarCopia $manifesto
        if ($erro -match 'appPrinter|800706D9' -and (ServicoExiste 'Spooler') -and (ModoAtual 'Spooler') -eq 'disabled') { $erro = RegistrarComImpressao $manifesto }
        if (@(PacotesInstalados $pac).Count -gt 0) { DispensarCopia $pac; return $true }
        if ($erro) { Detalhe ('a cópia de ' + $pac + ' não abriu: ' + $erro) }
    }
    return $false
}
function EsperarPacote([string]$pac, [int]$segundos) {
    $limite = (Get-Date).AddSeconds($segundos)
    while ((Get-Date) -lt $limite) {
        if (@(PacotesInstalados $pac).Count -gt 0) { return }
        Start-Sleep -Seconds 3
    }
}
function AppsSemVolta($item) {
    $nomes = @{ 'Microsoft.Getstarted' = 'Dicas'; 'microsoft.windowscommunicationsapps' = 'Email e Calendário'; 'MicrosoftTeams' = 'Teams antigo'; 'Microsoft.ZuneVideo' = 'Filmes e TV'; 'Microsoft.XboxApp' = 'Xbox antigo'; 'Microsoft.XboxGameOverlay' = 'parte antiga da Game Bar'; 'Microsoft.XboxSpeechToTextOverlay' = 'legendas da Game Bar'; 'MicrosoftWindows.CrossDevice' = 'parte do Vincular ao Celular' }
    $r = New-Object System.Collections.ArrayList
    $guardados = @((Guardado 'apps')[$item.Id])
    foreach ($pac in @($item.Pacotes)) {
        if (@(PacotesInstalados $pac).Count -gt 0 -or @($item.Loja | Where-Object { $null -ne $_ -and [string]$_.Pacote -eq $pac }).Count -gt 0) { continue }
        foreach ($f in $guardados) { if ([string]$f -like ($pac + '_*')) { if ($nomes.ContainsKey($pac)) { [void]$r.Add($nomes[$pac]) } else { [void]$r.Add($pac) }; break } }
    }
    return (@($r) -join ', ')
}
function VoltarApp($item, [bool]$exato) {
    $guardados = Guardado 'apps'
    $comPrograma = ($item.Id -in @('office', 'copilot') -and (Guardado 'extras').ContainsKey('programacopilot'))
    if ($exato -and -not $guardados.ContainsKey($item.Id) -and -not $comPrograma) { return (Resposta 'ja' '') }
    $familias = @()
    if ($guardados.ContainsKey($item.Id)) { $familias = @($guardados[$item.Id] | ForEach-Object { [string]$_ }) }
    foreach ($familia in @(@($familias) + @($item.Pacotes | ForEach-Object { $_ + '_8wekyb3d8bbwe' }) | Select-Object -Unique)) {
        $chave = ChaveDeprovision ([string]$familia)
        if (Test-Path -LiteralPath $chave) { try { Remove-Item -LiteralPath $chave -Recurse -Force -ErrorAction Stop } catch { } }
    }
    if ($item.Id -eq 'xbox') { DevolverLinksDaGameBar }
    $erros = New-Object System.Collections.ArrayList
    $mudou = $false
    if ($comPrograma) {
        $erro = VoltarProgramaCopilot
        if ($erro) { [void]$erros.Add($erro) } else { $mudou = $true }
    }
    foreach ($pac in $item.Pacotes) {
        if (@(PacotesInstalados $pac).Count -gt 0) { continue }
        $eraMeu = (@($familias | Where-Object { $_ -like ($pac + '_*') }).Count -gt 0)
        if (-not $eraMeu -and ($exato -or $familias.Count -gt 0 -or $comPrograma)) { continue }
        if (VoltarPacote $pac) { $mudou = $true; Detalhe ('pacote ' + $pac + ': de volta, da cópia guardada pelo Windows'); continue }
        $l = @($item.Loja | Where-Object { $null -ne $_ -and [string]$_.Pacote -eq $pac }) | Select-Object -First 1
        if ($null -eq $l) { continue }
        $erro = ''
        foreach ($codigo in @(([string]$l.Codigo) -split '\|')) {
            if ($codigo -like 'https://*') { Detalhe ('baixando ' + $pac + ' do site da Microsoft, pode demorar...'); $erro = InstalarDoSite $codigo }
            else { LiberarLoja; Detalhe ('baixando ' + $pac + ' da Loja, pode demorar...'); $erro = InstalarPelaLoja $codigo }
            if (-not $erro) { EsperarPacote $pac 120 }
            if (@(PacotesInstalados $pac).Count -gt 0) { break }
            if (-not $erro) { $erro = 'a Loja terminou, mas o aplicativo não apareceu' }
        }
        if (@(PacotesInstalados $pac).Count -gt 0) { $mudou = $true; Detalhe ('pacote ' + $pac + ': instalado'); continue }
        if (-not $l.Opcional) { [void]$erros.Add($pac + ': ' + $erro) }
    }
    AtualizarCacheApp $item
    if ($erros.Count -gt 0) {
        if (-not (CaminhoWinget)) { return (Resposta 'falha' 'este Windows não tem o winget, que eu uso para instalar. Abra a Microsoft Store, procure o aplicativo e clique em Instalar') }
        if ((@($erros) -join ' ') -match ([string]$wingetRecusado)) { return (Resposta 'falha' 'a Loja recusou o winget deste Windows, que é antigo. Abra a Microsoft Store, procure o aplicativo e clique em Instalar') }
        return (Resposta 'falha' ((@($erros) -join ' | ') + '. Confira a internet ou instale pela Microsoft Store'))
    }
    $perdidos = AppsSemVolta $item
    if ($mudou) {
        if ($perdidos) { Detalhe ('não volta por aqui: ' + $perdidos) }
        return (Resposta 'ok' '')
    }
    if (@($item.Pacotes | Where-Object { @(PacotesInstalados $_).Count -gt 0 }).Count -gt 0) { return (Resposta 'ja' '') }
    if ($perdidos -or $item.Id -in @('antigos', 'paciencia', '3d')) { return (Resposta 'pulou' 'não há mais cópia dele neste PC, e ele não volta por comando. Abra a Microsoft Store e procure por ele') }
    return (Resposta 'ja' '')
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
function EstadoOneDrive {
    if (@(ExecutaveisOneDrive).Count -gt 0) { return 'ligado' }
    if ((Guardado 'extras').ContainsKey('onedrive')) { return 'desligado' }
    return 'ausente'
}
function AplicarOneDrive {
    if (@(ExecutaveisOneDrive).Count -eq 0) { return (Resposta 'ja' 'não está instalado') }
    $nuvem = SoNaNuvem
    if ($nuvem -gt 0) { return (Resposta 'pulou' ('há ' + $nuvem + ' arquivos que existem só na nuvem. Baixe-os antes, ou eles somem deste PC')) }
    $extras = Guardado 'extras'
    $auto = LerValorReg $chaveRun 'OneDrive'
    if (-not $extras.ContainsKey('onedrive')) { $extras['onedrive'] = [string]$auto.Valor }
    [void](SalvarGuardado)
    $detalhes = New-Object System.Collections.ArrayList
    foreach ($d in @(DesinstaladoresOneDrive)) {
        if (@(ExecutaveisOneDrive).Count -eq 0) { break }
        Get-Process -Name OneDrive -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
        $r = RodarEspera ([string]$d.Exe) ([string]$d.Arg) 180
        if ($r.Erro) { [void]$detalhes.Add($r.Erro) } elseif ($r.Codigo -ne 0) { [void]$detalhes.Add('código ' + $r.Codigo) }
        if (EsperarOneDriveSair 25) { break }
    }
    if (@(ExecutaveisOneDrive).Count -gt 0) { return (Resposta 'falha' ('o desinstalador da Microsoft não tirou o programa ' + (@($detalhes | Select-Object -Unique) -join ', '))) }
    [void](RemoverRegistro $chaveRun 'OneDrive')
    Detalhe 'OneDrive desinstalado pelo próprio desinstalador da Microsoft'
    return (Resposta 'ok' '')
}
function DevolverInicioOneDrive {
    $antes = [string](Guardado 'extras')['onedrive']
    if (-not $antes -or (LerValorReg $chaveRun 'OneDrive').Existia) { return }
    $exe = @(ExecutaveisOneDrive | Where-Object { $antes.IndexOf([string]$_, [System.StringComparison]::OrdinalIgnoreCase) -ge 0 })
    if ($exe.Count -gt 0) { [void](GravarRegistro $chaveRun 'OneDrive' 'String' $antes) }
}
function VoltarOneDrive([bool]$exato) {
    if ($exato -and -not (Guardado 'extras').ContainsKey('onedrive')) { return (Resposta 'ja' '') }
    if (@(ExecutaveisOneDrive).Count -gt 0) { return (Resposta 'ja' '') }
    foreach ($exe in @(InstaladoresOneDrive)) {
        [void](RodarEspera $exe '' 300)
        $limite = (Get-Date).AddSeconds(60)
        while ((Get-Date) -lt $limite -and @(ExecutaveisOneDrive).Count -eq 0) { Start-Sleep -Milliseconds 700 }
        if (@(ExecutaveisOneDrive).Count -gt 0) { DevolverInicioOneDrive; Detalhe 'OneDrive instalado de novo'; return (Resposta 'ok' '') }
    }
    $winget = CaminhoWinget
    if ($winget) {
        [void](RodarEspera $winget 'install --id Microsoft.OneDrive --source winget --accept-package-agreements --accept-source-agreements --silent' 600)
        if (@(ExecutaveisOneDrive).Count -gt 0) { DevolverInicioOneDrive; Detalhe 'OneDrive instalado de novo'; return (Resposta 'ok' '') }
    }
    return (Resposta 'falha' 'não achei o instalador. Baixe em microsoft.com/onedrive')
}
$nomesInicio = @(
    @('OneDrive*', 'OneDrive', $true),
    @('MicrosoftEdgeAutoLaunch*', 'Microsoft Edge', $true),
    @('Teams*', 'Microsoft Teams', $true),
    @('com.squirrel.Teams*', 'Microsoft Teams', $true),
    @('MSTeams*', 'Microsoft Teams', $true),
    @('Skype*', 'Skype', $true),
    @('Steam', 'Steam', $true),
    @('EpicGamesLauncher', 'Epic Games', $true),
    @('EADM', 'EA App', $true),
    @('EALauncher*', 'EA App', $true),
    @('Ubisoft*', 'Ubisoft Connect', $true),
    @('GogGalaxy', 'GOG Galaxy', $true),
    @('Battle.net*', 'Battle.net', $true),
    @('RiotClient*', 'Riot Client', $true),
    @('Discord*', 'Discord', $true),
    @('Spotify*', 'Spotify', $true),
    @('BraveSoftware*', 'Brave', $true),
    @('GoogleChromeAutoLaunch*', 'Google Chrome', $true),
    @('Opera*', 'Opera', $true),
    @('Adobe*', 'Adobe', $true),
    @('CCXProcess', 'Adobe Creative Cloud', $true),
    @('iTunesHelper', 'iTunes', $true),
    @('uTorrent*', 'uTorrent', $true),
    @('CCleaner*', 'CCleaner', $true),
    @('WhatsApp*', 'WhatsApp', $true),
    @('Microsoft.YourPhone*', 'Vincular ao Celular', $true),
    @('MicrosoftWindows.CrossDevice*', 'Vincular ao Celular', $true),
    @('Microsoft.549981C3F5F10*', 'Cortana', $true),
    @('Microsoft.GamingApp*', 'Xbox', $true)
)
$inicioProtegido = @('SecurityHealth*', 'WindowsDefender*', 'Rtk*', 'RTHDV*', 'Realtek*', 'Nahimic*', 'Waves*', 'DTS*', 'Dolby*', 'igfx*', 'Intel*', 'Nv*', 'Lenovo*', 'Synaptics*', 'SynTP*', 'ETD*', 'AMD*')
function NomeDoInicio([string]$nome) {
    foreach ($n in $nomesInicio) { if ($nome -like $n[0]) { return $n } }
    return @($nome, $nome, $false)
}
function InicioProtegido([string]$nome) {
    foreach ($p in $inicioProtegido) { if ($nome -like $p) { return $true } }
    return $false
}
function NovoInicio([string]$modo, [string]$nome, [string]$aprovado, [string]$valor, [string]$comando) {
    if (InicioProtegido $nome) { return }
    $n = NomeDoInicio $nome
    $rotulo = [string]$n[1]
    if ($rotulo.Length -gt 52) { $rotulo = $rotulo.Substring(0, 52) }
    $uid = 'inicio:' + $modo + ':' + $aprovado + '|' + $valor
    foreach ($jaTem in $itens) { if ($jaTem.Uid -eq $uid) { return } }
    $dica = 'Não abre mais sozinho. Continua instalado e funciona normal quando você abrir.'
    if (-not $n[2]) { $dica = $dica + ' Não conheço este programa: se ele precisa ligar junto com o PC, desfaça este item.' }
    [void]$itens.Add([pscustomobject]@{ Uid = $uid; Id = $valor; Aba = 'inicio'; Tipo = 'inicio'; Estilo = 'desliga'; Nome = $rotulo; Faco = $dica; Porque = 'Programa que abre junto com o Windows atrasa a inicialização e ocupa memória durante o jogo.'; Cuidado = ('Comando: ' + $comando); Rec = $true; Win = 'Ambos'; Modo = $modo; Aprovado = $aprovado; Valor = $valor; RotuloSim = 'NÃO ABRE SOZINHO'; RotuloNao = 'ABRE SOZINHO' })
}
function ListarInicio {
    $cv = 'Software\Microsoft\Windows\CurrentVersion'
    $fontes = @(
        @(('HKCU:\' + $cv + '\Run'), ('HKCU:\' + $cv + '\Explorer\StartupApproved\Run')),
        @(('HKLM:\' + $cv + '\Run'), ('HKLM:\' + $cv + '\Explorer\StartupApproved\Run')),
        @('HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run', ('HKLM:\' + $cv + '\Explorer\StartupApproved\Run32'))
    )
    foreach ($f in $fontes) {
        try {
            if (-not (Test-Path -LiteralPath $f[0])) { continue }
            $k = Get-Item -LiteralPath $f[0] -ErrorAction Stop
            foreach ($nome in @($k.GetValueNames())) { if ($nome) { NovoInicio 'aprovado' $nome $f[1] $nome ([string]$k.GetValue($nome)) } }
        } catch { }
    }
    foreach ($f in @(@('Startup', ('HKCU:\' + $cv + '\Explorer\StartupApproved\StartupFolder')), @('CommonStartup', ('HKLM:\' + $cv + '\Explorer\StartupApproved\StartupFolder')))) {
        try {
            $local = [Environment]::GetFolderPath($f[0])
            if (-not $local -or -not (Test-Path -LiteralPath $local)) { continue }
            foreach ($arquivo in @(Get-ChildItem -LiteralPath $local -File -ErrorAction Stop)) {
                if ($arquivo.Extension -notin @('.lnk', '.exe', '.bat', '.cmd', '.vbs')) { continue }
                NovoInicio 'aprovado' $arquivo.BaseName $f[1] $arquivo.Name $arquivo.FullName
            }
        } catch { }
    }
    $raizLoja = 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\SystemAppData'
    try {
        if (Test-Path -LiteralPath $raizLoja) {
            foreach ($pacote in @(Get-ChildItem -LiteralPath $raizLoja -ErrorAction Stop)) {
                foreach ($tarefa in @(Get-ChildItem -LiteralPath $pacote.PSPath -ErrorAction SilentlyContinue)) {
                    if ($tarefa.GetValueNames() -notcontains 'State') { continue }
                    if ([int]$tarefa.GetValue('State') -notin @(1, 2)) { continue }
                    if (@($tarefa.GetValueNames()) -notcontains 'UserEnabledStartupOnce' -and [int]$tarefa.GetValue('State') -eq 1) { continue }
                    NovoInicio 'loja' $pacote.PSChildName ($raizLoja + '\' + $pacote.PSChildName + '\' + $tarefa.PSChildName) 'State' ('aplicativo da Loja ' + $pacote.PSChildName)
                }
            }
        }
    } catch { }
}
function EstadoInicio($item) {
    $v = LerValorReg $item.Aprovado $item.Valor
    if ($item.Modo -eq 'loja') {
        if (-not $v.Existia) { return 'naoexiste' }
        if ([int]$v.Valor -eq 1) { return 'desligado' }
        return 'ligado'
    }
    if (-not $v.Existia) { return 'ligado' }
    $bytes = @($v.Valor)
    if ($bytes.Count -gt 0 -and ([int]$bytes[0] -band 1) -eq 1) { return 'desligado' }
    return 'ligado'
}
function AplicarInicio($item) {
    if ((EstadoInicio $item) -eq 'desligado') { return (Resposta 'ja' '') }
    $lido = LerValorReg $item.Aprovado $item.Valor
    GuardarReg $item.Aprovado $item.Valor $lido
    $erro = ''
    if ($item.Modo -eq 'loja') { $erro = GravarRegistro $item.Aprovado $item.Valor 'DWord' 1 }
    else { $erro = GravarRegistro $item.Aprovado $item.Valor 'Binary' (@(3, 0, 0, 0) + @([BitConverter]::GetBytes((Get-Date).ToFileTime()))) }
    if ($erro) { return (Resposta 'falha' $erro) }
    Detalhe 'marcado como desativado na mesma lista que o Gerenciador de Tarefas usa'
    return (Resposta 'ok' '')
}
function VoltarInicio($item, [bool]$exato) {
    $original = OriginalReg $item.Aprovado $item.Valor
    if ($exato -and $null -eq $original) { return (Resposta 'ja' '') }
    if (-not $exato -and (EstadoInicio $item) -ne 'desligado') { return (Resposta 'ja' '') }
    $erro = ''
    if ($item.Modo -eq 'loja') { $erro = GravarRegistro $item.Aprovado $item.Valor 'DWord' 2 }
    elseif ($exato -and $original.Existia) { $erro = GravarRegistro $item.Aprovado $item.Valor 'Binary' @($original.Valor) }
    elseif ($null -ne $original -and -not $original.Existia) { $erro = RemoverRegistro $item.Aprovado $item.Valor }
    else { $erro = GravarRegistro $item.Aprovado $item.Valor 'Binary' @(2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0) }
    if ($erro) { return (Resposta 'falha' $erro) }
    Detalhe 'volta a abrir junto com o Windows'
    return (Resposta 'ok' '')
}
ListarInicio
$porUid = @{}
foreach ($itemIndice in $itens) { $porUid[$itemIndice.Uid] = $itemIndice }
function ServeAqui($item) {
    if ($item.Win -eq 'Win11' -and -not $ehWin11) { return $false }
    if ($item.Win -eq 'Win10' -and $ehWin11) { return $false }
    if ($item.Uid -eq 'seguranca:versao' -and -not $versaoConhecida) { return $false }
    return $true
}
function MotivoNaoServe($item) {
    if ($item.Uid -eq 'seguranca:versao') { return 'não reconheci a versão deste Windows, então pulei' }
    if ($item.Win -eq 'Win11') { return 'só existe no Windows 11, então pulei' }
    return 'só existe no Windows 10, então pulei'
}
function EstadoDe($item) {
    if (-not (ServeAqui $item)) { return 'naoexiste' }
    try {
        switch ($item.Tipo) {
            'reg' { return (EstadoReg $item) }
            'tarefas' { return (EstadoTarefas $item) }
            'servicos' { return (EstadoServicos $item) }
            'update' { return (EstadoServicos $item) }
            'app' { return (EstadoApp $item) }
            'onedrive' { return (EstadoOneDrive) }
            'inicio' { return (EstadoInicio $item) }
            'sysmain' { return (EstadoSysmain) }
            'janela' { return (EstadoJanela) }
            'energia' { return (EstadoEnergia) }
            'hibernacao' { return (EstadoHibernacao) }
            'vacinas' { return (EstadoVacinas) }
            'classico' { return (EstadoClassico) }
            'memoria' { return (EstadoMemoria) }
            'trim' { return (EstadoTrim) }
            'prioridade' { return (EstadoPrioridade) }
            'edgeatalhos' { return (EstadoEdgeAtalhos) }
            'assinaturas' { return (EstadoAssinaturas) }
            'semsysmain' { return (EstadoSemSysmain) }
            'planomaximo' { return (EstadoPlanoMaximo) }
            'placarede' { return (EstadoPlacaRede) }
        }
    } catch { }
    return 'erro'
}
function AplicarItem($item) {
    if (-not (ServeAqui $item)) { return (Resposta 'naoexiste' (MotivoNaoServe $item)) }
    try {
        switch ($item.Tipo) {
            'reg' { return (AplicarReg $item) }
            'tarefas' { return (AplicarTarefas $item) }
            'servicos' { return (AplicarServicos $item) }
            'update' { return (AplicarServicos $item) }
            'app' { return (AplicarApp $item) }
            'onedrive' { return (AplicarOneDrive) }
            'inicio' { return (AplicarInicio $item) }
            'sysmain' { return (AplicarSysmain) }
            'janela' { return (AplicarJanela) }
            'energia' { return (AplicarEnergia) }
            'hibernacao' { return (AplicarHibernacao) }
            'vacinas' { return (AplicarVacinas) }
            'classico' { return (AplicarClassico) }
            'memoria' { return (AplicarMemoria) }
            'trim' { return (AplicarTrim) }
            'prioridade' { return (AplicarPrioridade) }
            'edgeatalhos' { return (AplicarEdgeAtalhos) }
            'assinaturas' { return (AplicarAssinaturas) }
            'semsysmain' { return (AplicarSemSysmain) }
            'planomaximo' { return (AplicarPlanoMaximo) }
            'placarede' { return (AplicarPlacaRede) }
        }
    } catch { return (Resposta 'falha' $_.Exception.Message) }
    return (Resposta 'falha' 'tipo desconhecido')
}
function VoltarItem($item, [bool]$exato) {
    if (-not (ServeAqui $item)) { return (Resposta 'naoexiste' (MotivoNaoServe $item)) }
    try {
        switch ($item.Tipo) {
            'reg' { return (VoltarReg $item $exato) }
            'tarefas' { return (VoltarTarefas $item $exato) }
            'servicos' { return (VoltarServicos $item $exato) }
            'update' { return (VoltarServicos $item $exato) }
            'app' { return (VoltarApp $item $exato) }
            'onedrive' { return (VoltarOneDrive $exato) }
            'inicio' { return (VoltarInicio $item $exato) }
            'sysmain' { return (Resposta 'ja' 'fica ligado, porque esse já é o padrão do Windows') }
            'janela' { return (VoltarJanela $exato) }
            'energia' { return (VoltarEnergia $exato) }
            'hibernacao' { return (VoltarHibernacao $exato) }
            'vacinas' { return (VoltarVacinas $exato) }
            'classico' { return (VoltarClassico $exato) }
            'memoria' { return (VoltarMemoria $exato) }
            'trim' { return (VoltarTrim $exato) }
            'prioridade' { return (VoltarPrioridade $exato) }
            'edgeatalhos' { return (VoltarEdgeAtalhos $exato) }
            'assinaturas' { return (Resposta 'ja' 'fica ligado, porque esse já é o padrão do Windows') }
            'semsysmain' { return (VoltarSemSysmain) }
            'planomaximo' { return (VoltarPlanoMaximo $exato) }
            'placarede' { return (VoltarPlacaRede $exato) }
        }
    } catch { return (Resposta 'falha' $_.Exception.Message) }
    return (Resposta 'falha' 'tipo desconhecido')
}
function DiasSemAtualizar {
    try {
        $ultima = Get-HotFix -ErrorAction Stop | Where-Object { $null -ne $_.InstalledOn } | Sort-Object InstalledOn | Select-Object -Last 1
        if ($null -eq $ultima) { return -1 }
        return [int][Math]::Max(0, [Math]::Floor(((Get-Date) - [datetime]$ultima.InstalledOn).TotalDays))
    } catch { return -1 }
}
function EstaMantido($item) {
    return (Escolhas).ContainsKey([string]$item.Uid)
}
function MarcarMantido($item, [bool]$manter) {
    $lista = Escolhas
    if ($manter) { $lista[[string]$item.Uid] = (Get-Date).ToString('dd/MM/yyyy HH:mm') }
    elseif ($lista.ContainsKey([string]$item.Uid)) { $lista.Remove([string]$item.Uid) }
}
function MarcarAplicado($item, [bool]$aplicado) {
    $lista = Guardado 'aplicados'
    if ($aplicado) { $lista[[string]$item.Uid] = (Get-Date).ToString('dd/MM/yyyy HH:mm') }
    elseif ($lista.ContainsKey([string]$item.Uid)) { $lista.Remove([string]$item.Uid) }
}
function AvisarEstado($item) {
    $estado = EstadoDe $item
    $dias = -1
    if ($item.Tipo -eq 'update') { $dias = DiasSemAtualizar }
    Enviar @{ T = 'item'; Uid = $item.Uid; Estado = $estado; Mantido = [bool](EstaMantido $item); Dias = $dias }
    return $estado
}
function ParaFazer([string]$estado) {
    return ($estado -in @('ligado', 'parcial', 'solto'))
}
function AbrirRelatorio([string]$nome) {
    $estadoRun.Reiniciar = $false
    $motivos.Clear()
    $pendentes.Clear()
    $memoria.Guardado = $null
    $memoria.Escolhas = $null
    $memoria.Tarefas = $null
    $memoria.Instalados = $null
    $estadoRun.Log = Join-Path $pasta ('relatorio-' + $nome + '-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.txt')
    Aviso ('Início: ' + (Get-Date).ToString('dd/MM/yyyy HH:mm') + ' | ' + $nomeWindows + ' ' + $versaoWindows + ' (build ' + $build + ')') 'Gray'
    if ($outraConta) { Aviso ('[ATENÇÃO] A conta aberta é ' + $outraConta + ', mas a permissão foi dada com a conta ' + $env:USERNAME + '. Avisos, menus e mouse mudam só nessa segunda conta. Entre no Windows com a conta de administrador e rode de novo.') 'Yellow' }
}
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
function GarantirPonto {
    Enviar @{ T = 'agora'; Texto = 'Criando um ponto de restauração. Pode levar um minuto.' }
    Titulo 'Antes de mudar: ponto de restauração'
    Aviso 'O que faço: peço ao Windows uma cópia do sistema, para você poder voltar por Win+R, rstrui.' 'DarkCyan'
    $d = PontoRecente
    if ($null -ne $d) { Aviso ('[PRONTO] Já existe um de ' + $d.ToString('dd/MM/yyyy HH:mm') + '. O Windows só cria um por dia.') 'Green'; return }
    $erro = ''
    try { Enable-ComputerRestore -Drive 'C:\' -ErrorAction Stop } catch { $erro = $_.Exception.Message }
    try { Checkpoint-Computer -Description 'Antes do 1-aplicar.bat' -RestorePointType MODIFY_SETTINGS -ErrorAction Stop -WarningAction SilentlyContinue } catch { $erro = $_.Exception.Message }
    $d = PontoRecente
    if ($null -eq $d) {
        try { [void](Invoke-CimMethod -Namespace 'root/default' -ClassName 'SystemRestore' -MethodName 'CreateRestorePoint' -Arguments @{ Description = 'Antes do 1-aplicar.bat'; RestorePointType = [uint32]12; EventType = [uint32]100 } -ErrorAction Stop) } catch { if (-not $erro) { $erro = $_.Exception.Message } }
        $d = PontoRecente
    }
    if ($null -ne $d) { Aviso '[PRONTO] Ponto criado.' 'Green'; return }
    Aviso ('[ATENÇÃO] O Windows não criou o ponto (' + $erro + '). Sigo assim mesmo: cada valor antigo fica guardado em ' + $pasta + '.') 'Yellow'
}
function AvisarPasso([string]$id, [string]$estado) {
    Enviar @{ T = 'passo'; Id = $id; Estado = $estado }
}
function NumeroDaAba([string]$id) {
    for ($i = 0; $i -lt $abas.Count; $i++) { if ([string]$abas[$i].Id -eq $id) { return ($i + 1) } }
    return 0
}
function SituacaoDoPasso($lista, $resultados) {
    foreach ($item in $lista) { if ([string]$resultados[$item.Uid] -in @('falha', 'pulou')) { return 'atencao' } }
    return 'feito'
}
function ValoresDe($lista, $resultados) {
    $r = New-Object System.Collections.ArrayList
    foreach ($item in $lista) {
        if ($item.Tipo -ne 'reg' -or [string]$resultados[$item.Uid] -notin @('ok', 'ja', 'falha')) { continue }
        foreach ($v in (ValoresDoItem $item)) { [void]$r.Add($v) }
    }
    return ,$r
}
function ExplicarItem([int]$n, [int]$total, $item, [string]$verbo) {
    Gravar ''
    Tela '' 'Gray'
    Aviso (([string]$n + ' de ' + $total + ' - ' + $item.Nome)) 'White'
    Enviar @{ T = 'agora'; Texto = ([string]$n + ' de ' + $total + ': ' + $item.Nome) }
    if ($verbo -eq 'voltar') { Aviso '      O que faço: devolvo ao que era.' 'DarkCyan'; return }
    Aviso ('      O que faço: ' + $item.Faco) 'DarkCyan'
    if ($item.Porque) { Aviso ('      Por quê: ' + $item.Porque) 'Gray' }
    if ($item.Cuidado) { Aviso ('      Atenção: ' + $item.Cuidado) 'DarkYellow' }
}
function MostrarResultado($item, $r, [string]$verbo) {
    $texto = ''
    if ($r.Texto) { $texto = ' ' + $r.Texto.Substring(0, 1).ToUpper() + $r.Texto.Substring(1) + '.' }
    switch ([string]$r.Codigo) {
        'ok' { Aviso ('      [PRONTO]' + $texto) 'Green' }
        'ja' { Aviso ('      [JÁ ESTAVA ASSIM]' + $texto) 'DarkGreen' }
        'naoexiste' { Aviso ('      [NÃO EXISTE AQUI]' + $texto) 'DarkGray' }
        'pulou' { Aviso ('      [PULEI]' + $texto) 'Yellow'; $motivos[$item.Uid] = $r.Texto }
        default { Aviso ('      [NÃO CONSEGUI]' + $texto) 'Red'; $motivos[$item.Uid] = $r.Texto }
    }
}
function MostrarSeguranca {
    Titulo 'Segurança do Windows agora'
    Aviso 'O que faço: só confiro. Este programa não desliga nenhuma proteção.' 'DarkCyan'
    $mp = SituacaoDefender
    if ($null -eq $mp) { Aviso 'Antivírus: não consegui ler o Defender. Se você usa outro, confira se ele está ativo.' 'Yellow' }
    else {
        $data = ''
        try { $data = ', vacina de ' + ([datetime]$mp.AntivirusSignatureLastUpdated).ToString('dd/MM/yyyy') } catch { }
        if ($mp.RealTimeProtectionEnabled) { Aviso ('Antivírus: ligado' + $data) 'Green' } else { Aviso ('Antivírus: DESLIGADO' + $data + '. Ligue em Segurança do Windows.') 'Red' }
    }
    $ligados = 0
    foreach ($perfil in @('DomainProfile', 'StandardProfile', 'PublicProfile')) {
        $v = LerValorReg ('HKLM:\SYSTEM\CurrentControlSet\Services\SharedAccess\Parameters\FirewallPolicy\' + $perfil) 'EnableFirewall'
        if ($v.Existia -and [int]$v.Valor -eq 1) { $ligados++ }
    }
    if ($ligados -eq 3) { Aviso 'Firewall: ligado' 'Green' } else { Aviso 'Firewall: DESLIGADO em parte. Ligue em Segurança do Windows.' 'Red' }
    $uac = LerValorReg 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'EnableLUA'
    $pergunta = LerValorReg 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'ConsentPromptBehaviorAdmin'
    if ($uac.Existia -and [int]$uac.Valor -eq 0) { Aviso 'Pergunta de administrador (UAC): DESLIGADA' 'Red' }
    elseif ($pergunta.Existia -and [int]$pergunta.Valor -eq 0) { Aviso 'Pergunta de administrador (UAC): ligada, mas sem perguntar' 'Yellow' }
    else { Aviso 'Pergunta de administrador (UAC): ligada' 'Green' }
    $tela = LerValorReg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' 'EnableSmartScreen'
    $tela2 = LerValorReg 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer' 'SmartScreenEnabled'
    if (($tela.Existia -and [int]$tela.Valor -eq 0) -or ($tela2.Existia -and [string]$tela2.Valor -eq 'Off')) { Aviso 'SmartScreen: DESLIGADO' 'Red' } else { Aviso 'SmartScreen: ligado' 'Green' }
    MostrarCriptografia
}
function Conferir($lista, $resultados) {
    Titulo 'Conferência'
    Enviar @{ T = 'agora'; Texto = 'Conferindo se cada mudança ficou' }
    Aviso 'O que faço: leio de novo cada item direto do Windows e tento outra vez o que não ficou.' 'DarkCyan'
    $memoria.Tarefas = MapaTarefas
    LerApps
    $n = 0
    foreach ($item in $lista) {
        if ([string]$resultados[$item.Uid] -in @('naoexiste', 'pulou')) { continue }
        $agora = EstadoDe $item
        if ($agora -in @('desligado', 'ausente', 'naoexiste')) {
            if ([string]$resultados[$item.Uid] -eq 'falha') { $resultados[$item.Uid] = 'ok'; $motivos.Remove($item.Uid) }
            continue
        }
        if (-not (ParaFazer $agora)) {
            $resultados[$item.Uid] = 'falha'
            if (-not $motivos[$item.Uid]) { $motivos[$item.Uid] = 'não consegui ler como ficou' }
            continue
        }
        if (SoFaltaReiniciar $item) {
            $estadoRun.Reiniciar = $true
            $resultados[$item.Uid] = 'ok'
            Aviso ($item.Nome + ': gravado na Política de Grupo, vale depois de reiniciar') 'Green'
            continue
        }
        $n++
        Aviso ($item.Nome + ': ainda não ficou, tentando de novo') 'Yellow'
        $r = AplicarItem $item
        $memoria.Tarefas = $null
        $estado = AvisarEstado $item
        if (ParaFazer $estado) {
            $resultados[$item.Uid] = 'falha'
            if ($r.Texto) { $motivos[$item.Uid] = $r.Texto } elseif (-not $motivos[$item.Uid]) { $motivos[$item.Uid] = 'o Windows colocou de volta' }
            Aviso ('      [NÃO CONSEGUI] ' + [string]$motivos[$item.Uid]) 'Red'
        } else { $resultados[$item.Uid] = 'ok'; $motivos.Remove($item.Uid); Aviso '      [PRONTO]' 'Green' }
    }
    if ($n -eq 0) { Aviso '[PRONTO] Tudo o que eu mudei continua no lugar.' 'Green' }
    TestarServicosDesligados $lista
}
function Resumir($resultados, [string]$feito) {
    $conta = @{ ok = 0; ja = 0; naoexiste = 0; pulou = 0; falha = 0 }
    foreach ($k in @($resultados.Keys)) { $conta[[string]$resultados[$k]] = [int]$conta[[string]$resultados[$k]] + 1 }
    Titulo 'Resumo'
    Aviso ($feito + ': ' + $conta.ok) 'Green'
    if ($conta.ja -gt 0) { Aviso ('Já estava assim: ' + $conta.ja) 'DarkGreen' }
    if ($conta.naoexiste -gt 0) { Aviso ('Não existe neste Windows: ' + $conta.naoexiste) 'DarkGray' }
    if ($conta.pulou -gt 0) { Aviso ('Pulei, com o motivo abaixo: ' + $conta.pulou) 'Yellow' }
    if ($conta.falha -gt 0) { Aviso ('Não consegui: ' + $conta.falha) 'Red' }
    foreach ($uid in @($resultados.Keys)) {
        if ([string]$resultados[$uid] -notin @('falha', 'pulou')) { continue }
        Aviso ('  - ' + $porUid[$uid].Nome + ': ' + [string]$motivos[$uid]) 'Yellow'
    }
    Aviso ('Relatório: ' + $estadoRun.Log) 'Gray'
    $texto = $feito + ': ' + $conta.ok + '.'
    if ($conta.falha -gt 0) { $texto = $texto + ' Não consegui: ' + $conta.falha + '. Veja a lista abaixo.' }
    Enviar @{ T = 'agora'; Texto = $texto; Fim = $true; Problema = [bool]($conta.falha -gt 0) }
}
function ItensDe($uids) {
    $r = New-Object System.Collections.ArrayList
    foreach ($a in $abas) { foreach ($item in $itens) { if ($item.Aba -eq $a.Id -and @($uids) -contains $item.Uid) { [void]$r.Add($item) } } }
    return ,$r
}
function AvisarPares($lista) {
    foreach ($par in @(@('desempenho:sysmain', 'servicos:sysmain'), @('desempenho:energia', 'desempenho:plano_maximo'), @('apps:office', 'apps:copilot'))) {
        $mudaram = @($lista | Where-Object { $par -contains [string]$_.Uid })
        if ($mudaram.Count -gt 0) { foreach ($uid in $par) { [void](AvisarEstado $porUid[$uid]) } }
    }
}
function FluxoAplicar($uids, [bool]$tudo) {
    AbrirRelatorio 'aplicar'
    AvisarPasso 'antes' 'fazendo'
    if ($tudo -or @($uids).Count -gt 1) { GarantirPonto }
    if (-not $tudo) { $uids = ComLigados $uids $true }
    $lista = ItensDe $uids
    if ($tudo) { FazerCopias }
    ImportarAntigo
    AvisarPasso 'antes' 'feito'
    $resultados = [ordered]@{}
    $n = 0
    foreach ($a in $abas) {
        $daAba = @($lista | Where-Object { $_.Aba -eq $a.Id })
        if ($daAba.Count -eq 0 -and -not $tudo) { continue }
        $numero = NumeroDaAba $a.Id
        AvisarPasso $a.Id 'fazendo'
        Titulo ('Passo ' + $numero + ' de ' + $abas.Count + ': ' + $a.Nome)
        Aviso $a.Descricao 'Gray'
        if ($daAba.Count -eq 0) { Aviso '[PRONTO] Nenhum programa conhecido abre sozinho neste PC.' 'Green' }
        foreach ($item in $daAba) {
            $n++
            ExplicarItem $n $lista.Count $item 'aplicar'
            $r = AplicarItem $item
            MarcarMantido $item $false
            MostrarResultado $item $r 'aplicar'
            $resultados[$item.Uid] = [string]$r.Codigo
            [void](SalvarGuardado)
            [void](AvisarEstado $item)
            Enviar @{ T = 'avanco' }
        }
        if ($tudo -and $a.Id -eq 'edge') { DevolverArquivoDoEdge }
        AvisarPasso $a.Id (SituacaoDoPasso $daAba $resultados)
    }
    [void](SalvarXml (Escolhas) $arquivoEscolhas)
    AvisarPasso 'conferencia' 'fazendo'
    AcertarGrupoLocal (ValoresDe $lista $resultados) $true $false
    $pendentes.Clear()
    Conferir $lista $resultados
    foreach ($item in $lista) { MarcarAplicado $item ([string]$resultados[$item.Uid] -in @('ok', 'ja')) }
    [void](SalvarGuardado)
    AvisarPares $lista
    foreach ($a in $abas) {
        $daAba = @($lista | Where-Object { $_.Aba -eq $a.Id })
        if ($daAba.Count -gt 0) { AvisarPasso $a.Id (SituacaoDoPasso $daAba $resultados) }
    }
    MostrarSeguranca
    AvisarPasso 'conferencia' 'feito'
    Resumir $resultados 'Mudei agora'
    Enviar @{ T = 'fim'; Reiniciar = [bool]$estadoRun.Reiniciar }
}
function ComLigados($uids, [bool]$aplicar) {
    $r = New-Object System.Collections.ArrayList
    foreach ($uid in @($uids)) {
        if (@($r) -notcontains $uid) { [void]$r.Add($uid) }
        foreach ($outro in @(@($porUid[$uid].Libera) | Where-Object { $_ })) {
            if (@($r) -contains $outro -or @($uids) -contains $outro) { continue }
            $estado = EstadoDe $porUid[$outro]
            if ($aplicar) { $entra = ParaFazer $estado } else { $entra = ($estado -in @('desligado', 'parcial')) }
            if ($entra) { [void]$r.Add($outro) }
        }
    }
    return @($r)
}
function FluxoVoltar($uids) {
    AbrirRelatorio 'desfazer-marcados'
    ImportarAntigo
    $lista = ItensDe (ComLigados $uids $false)
    $resultados = [ordered]@{}
    $n = 0
    foreach ($item in $lista) {
        $n++
        ExplicarItem $n $lista.Count $item 'voltar'
        $r = VoltarItem $item $false
        MostrarResultado $item $r 'voltar'
        $resultados[$item.Uid] = [string]$r.Codigo
        if ($r.Codigo -ne 'naoexiste') { MarcarAplicado $item $false }
        if (ParaFazer (EstadoDe $item)) { MarcarMantido $item $true }
        [void](SalvarGuardado)
        [void](AvisarEstado $item)
        Enviar @{ T = 'avanco' }
    }
    FecharLoja
    TirarOQueVeioJunto $lista
    AcertarGrupoLocal (ValoresDe $lista $resultados) $false $false
    FecharPendentes $lista $resultados
    foreach ($item in $lista) { [void](AvisarEstado $item) }
    AvisarPares $lista
    [void](SalvarGuardado)
    [void](SalvarXml (Escolhas) $arquivoEscolhas)
    Resumir $resultados 'Voltei ao normal'
    Aviso 'Isto fica ligado até você abrir o 1-aplicar.bat de novo: ele desativa tudo outra vez.' 'Gray'
    Enviar @{ T = 'fim'; Reiniciar = [bool]$estadoRun.Reiniciar }
}
function VarrerRegistro {
    $parte = Guardado 'registro'
    foreach ($id in @($parte.Keys)) {
        $o = $parte[$id]
        if ([string]$o.Nome -eq $valorJanela) { continue }
        if ([string]$o.Caminho -like '*\AppModel\SystemAppData\*' -and -not (Test-Path -LiteralPath ([string]$o.Caminho))) { continue }
        $agora = LerValorReg ([string]$o.Caminho) ([string]$o.Nome)
        $erro = ''
        if ($o.Existia) {
            if (MesmoValor $agora $o.Valor) { continue }
            $erro = GravarRegistro ([string]$o.Caminho) ([string]$o.Nome) ([string]$o.Tipo) $o.Valor
        } else {
            if (-not $agora.Existia) { continue }
            $erro = RemoverRegistro ([string]$o.Caminho) ([string]$o.Nome)
        }
        if ($erro) { Aviso ('Não consegui devolver ' + $o.Nome + ': ' + $erro) 'Red' } else { Detalhe ('devolvido também: ' + $o.Nome + '   (' + (CaminhoCurto ([string]$o.Caminho)) + ')') }
    }
}
function FluxoDesfazer([bool]$comApps) {
    AbrirRelatorio 'desfazer-tudo'
    ImportarAntigo
    $lista = New-Object System.Collections.ArrayList
    foreach ($item in $itens) { if ($comApps -or ($item.Tipo -ne 'app' -and $item.Tipo -ne 'onedrive')) { [void]$lista.Add($item) } }
    $lista.Reverse()
    $resultados = [ordered]@{}
    $n = 0
    foreach ($item in $lista) {
        $n++
        Enviar @{ T = 'agora'; Texto = ([string]$n + ' de ' + $lista.Count + ': ' + $item.Nome) }
        $r = VoltarItem $item $true
        MarcarAplicado $item $false
        if ($r.Codigo -ne 'ja' -and $r.Codigo -ne 'naoexiste') { Aviso ($item.Nome) 'White'; MostrarResultado $item $r 'voltar' }
        $resultados[$item.Uid] = [string]$r.Codigo
        [void](SalvarGuardado)
        [void](AvisarEstado $item)
        Enviar @{ T = 'avanco' }
    }
    FecharLoja
    DesfazerGrupoLocal
    VarrerRegistro
    FecharPendentes $lista $resultados
    if (@($resultados.Values) -notcontains 'falha') {
        try { if (Test-Path -LiteralPath $arquivoEscolhas) { Remove-Item -LiteralPath $arquivoEscolhas -Force -ErrorAction Stop } } catch { }
        $memoria.Escolhas = $null
        if ($comApps) { try { Rename-Item -LiteralPath $arquivoGuardado -NewName ('estado-original-usado-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.xml') -ErrorAction Stop } catch { } }
    }
    foreach ($item in $lista) { [void](AvisarEstado $item) }
    Resumir $resultados 'Voltou ao que era antes'
    Enviar @{ T = 'fim'; Reiniciar = [bool]$estadoRun.Reiniciar }
}
function FluxoLer {
    $estadoRun.Log = $null
    $memoria.Guardado = $null
    $memoria.Escolhas = $null
    ImportarAntigo
    $memoria.Tarefas = MapaTarefas
    LerApps
    foreach ($item in $itens) { [void](AvisarEstado $item); Enviar @{ T = 'avanco' } }
    $memoria.Tarefas = $null
    Enviar @{ T = 'agora'; Texto = 'Marque o que você quer de volta e clique em DESFAZER MARCADOS.'; Fim = $true; Problema = $false }
    Enviar @{ T = 'fim'; Reiniciar = $false }
}
function OQueVoltou {
    $r = New-Object System.Collections.ArrayList
    $lista = Guardado 'aplicados'
    if ($lista.Count -eq 0) { return ,$r }
    Enviar @{ T = 'agora'; Texto = 'Conferindo se a atualização trouxe algo de volta' }
    Titulo 'O que voltou com a atualização'
    Aviso 'O que faço: leio de novo cada item que você já tinha aplicado. Aqui eu só confiro.' 'DarkCyan'
    $memoria.Tarefas = MapaTarefas
    LerApps
    foreach ($item in $itens) {
        if ($item.Tipo -eq 'update' -or -not $lista.ContainsKey([string]$item.Uid)) { continue }
        if (ParaFazer (AvisarEstado $item)) { [void]$r.Add($item) }
    }
    $memoria.Tarefas = $null
    return ,$r
}
function FluxoManter($uids) {
    AbrirRelatorio 'manter'
    foreach ($item in (ItensDe $uids)) {
        MarcarMantido $item $true
        MarcarAplicado $item $false
        [void](AvisarEstado $item)
        Aviso ('Deixei como está: ' + $item.Nome) 'Green'
    }
    [void](SalvarGuardado)
    [void](SalvarXml (Escolhas) $arquivoEscolhas)
    Enviar @{ T = 'agora'; Texto = 'Atualizações travadas. O que voltou ficou como está.'; Fim = $true; Problema = $false }
    Enviar @{ T = 'fim'; Reiniciar = $false }
}
function FluxoUpdate([bool]$ligar) {
    AbrirRelatorio 'atualizacoes'
    $item = $porUid['seguranca:update']
    if ($ligar) {
        Titulo 'Ligando as atualizações'
        Aviso 'O que faço: tiro a trava do Windows Update e ligo o serviço.' 'DarkCyan'
        $r = VoltarServicos $item $false
        MostrarResultado $item $r 'voltar'
        foreach ($trava in @(@('HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate', 'DisableWindowsUpdateAccess'), @('HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate', 'SetDisableUXWUAccess'), @('HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate', 'DoNotConnectToWindowsUpdateInternetLocations'), @('HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU', 'UseWUServer'))) {
            $v = LerValorReg $trava[0] $trava[1]
            if ($v.Existia -and [int]$v.Valor -eq 1) { Aviso ('Outro programa bloqueou as atualizações por uma política: ' + $trava[1] + '. Ela pode impedir a busca.') 'Yellow' }
        }
        Aviso 'Agora clique em "Verificar se há atualizações" na janela que abri. Quando terminar e reiniciar, volte aqui e clique em TRAVAR.' 'Yellow'
        Aviso 'Para atualizar o Minecraft e os outros aplicativos, abra a Microsoft Store e procure por atualizações dentro dela.' 'Yellow'
        Enviar @{ T = 'agora'; Texto = 'Atualizações ligadas. Atualize tudo e depois trave de novo.'; Fim = $true; Problema = [bool]($r.Codigo -eq 'falha') }
        if ($r.Codigo -ne 'falha') { MarcarMantido $item $true; Enviar @{ T = 'abrir'; Alvo = 'ms-settings:windowsupdate' } }
    } else {
        Titulo 'Travando as atualizações'
        Aviso ('O que faço: ' + $item.Faco) 'DarkCyan'
        $r = AplicarServicos $item
        MostrarResultado $item $r 'aplicar'
        MarcarMantido $item $false
        $voltaram = OQueVoltou
        if ($voltaram.Count -gt 0) {
            Aviso ('Voltaram: ' + (@($voltaram | ForEach-Object { $_.Nome }) -join '; ') + '. É só aplicar estes itens de novo.') 'Yellow'
            Enviar @{ T = 'voltaram'; Uids = @($voltaram | ForEach-Object { [string]$_.Uid }) }
        } elseif ((Guardado 'aplicados').Count -gt 0) { Aviso '[PRONTO] Nada do que você tinha aplicado voltou.' 'Green' }
        $fecho = 'Atualizações travadas. Nada baixa nem reinicia sozinho.'
        if ($r.Codigo -eq 'falha') { $fecho = 'Não consegui travar as atualizações. Veja o motivo abaixo.' }
        Enviar @{ T = 'agora'; Texto = $fecho; Fim = $true; Problema = [bool]($r.Codigo -eq 'falha') }
    }
    [void](SalvarGuardado)
    [void](SalvarXml (Escolhas) $arquivoEscolhas)
    [void](AvisarEstado $item)
    Enviar @{ T = 'fim'; Reiniciar = $false }
}
function Recomendados {
    return @($itens | Where-Object { $_.Rec } | ForEach-Object { [string]$_.Uid })
}
function ExecutarPedido {
    $pedido = $ponte.Pedido
    try {
        switch ([string]$pedido.Acao) {
            'ler' { FluxoLer }
            'aplicar' { FluxoAplicar @($pedido.Itens) $false }
            'tudo' { FluxoAplicar @(Recomendados) $true }
            'voltar' { FluxoVoltar @($pedido.Itens) }
            'desfazer' { FluxoDesfazer ([bool]$pedido.Apps) }
            'update' { FluxoUpdate ([bool]$pedido.Ligar) }
            'manter' { FluxoManter @($pedido.Itens) }
        }
    } catch {
        Aviso ('Erro inesperado: ' + $_.Exception.Message) 'Red'
        Enviar @{ T = 'fim'; Reiniciar = $false }
    }
}
function ExecutarDireto([string]$acao) {
    switch ($acao) {
        'aplicar' { FluxoAplicar @(Recomendados) $true }
        'importar' { AbrirRelatorio 'importar'; ImportarAntigo }
        'desfazer' { FluxoDesfazer $false }
        'desfazer-tudo' { FluxoDesfazer $true }
        'ligar-atualizacoes' { FluxoUpdate $true }
        'travar-atualizacoes' { FluxoUpdate $false }
        'aplicar-itens' { FluxoAplicar @(([string]$env:OTIM_ITENS) -split ';;') $false }
        'desfazer-itens' { FluxoVoltar @(([string]$env:OTIM_ITENS) -split ';;') }
        'ler' {
            $memoria.Tarefas = MapaTarefas
            LerApps
            foreach ($item in $itens) { Write-Host ($item.Uid + ' | ' + (EstadoDe $item) + ' | ' + $item.Rec) }
        }
        default { Write-Host ('Ação desconhecida: ' + $acao) }
    }
}
$trabalho = @{ Espaco = $null; Motor = $null; Andamento = $null; Pronto = $false; Carregando = $false }
$gui = @{ Form = $null; Caixa = $null; Ocupado = $false; Botoes = @(); Relogio = $null; Feitos = 0; Total = 1; Reiniciar = $false; Trava = $null }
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
        'faixa' { return [System.Drawing.Color]::FromArgb(44, 46, 51) }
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
    $gui.Trava = New-Object System.Threading.Mutex($true, 'Global\OtimizacaoJogos', [ref]$novo)
    return $novo
}
$painel = @{ Dias = -1; Aba = ''; Listas = @{}; BotoesAba = @{}; Linhas = @{}; Estados = @{}; Mantidos = @{}; Acao = ''; Montando = $false; Marcar = @(); Voltaram = @() }
function RotuloDoEstado($item, [string]$estado, [bool]$mantido) {
    $sim = 'DESATIVADO'
    $nao = 'ATIVO'
    if ($item.Estilo -eq 'ajuste') { $sim = 'OTIMIZADO'; $nao = 'PADRÃO' }
    if ($item.Estilo -eq 'app') { $sim = 'REMOVIDO'; $nao = 'INSTALADO' }
    if ($item.RotuloSim) { $sim = [string]$item.RotuloSim }
    if ($item.RotuloNao) { $nao = [string]$item.RotuloNao }
    switch ($estado) {
        'desligado' { return [pscustomobject]@{ Texto = $sim; Cor = [System.Drawing.Color]::LightGreen } }
        'solto' { return [pscustomobject]@{ Texto = $sim + ' (sem trava)'; Cor = [System.Drawing.Color]::Goldenrod } }
        'ligado' {
            if ($mantido) { return [pscustomobject]@{ Texto = $nao + ' (religado)'; Cor = [System.Drawing.Color]::MediumTurquoise } }
            return [pscustomobject]@{ Texto = $nao; Cor = [System.Drawing.Color]::Gold }
        }
        'parcial' { return [pscustomobject]@{ Texto = 'EM PARTE'; Cor = [System.Drawing.Color]::Violet } }
        'naoexiste' { return [pscustomobject]@{ Texto = 'NÃO EXISTE AQUI'; Cor = [System.Drawing.Color]::Gray } }
        'ausente' { return [pscustomobject]@{ Texto = 'NÃO INSTALADO'; Cor = [System.Drawing.Color]::Gray } }
        'erro' { return [pscustomobject]@{ Texto = 'NÃO LIDO'; Cor = [System.Drawing.Color]::Tomato } }
        default { return [pscustomobject]@{ Texto = 'lendo...'; Cor = [System.Drawing.Color]::Gray } }
    }
}
function AbaPorId([string]$id) {
    foreach ($a in $abas) { if ($a.Id -eq $id) { return $a } }
    return $null
}
function MarcadosDaAba([string]$id) {
    $r = New-Object System.Collections.ArrayList
    if (-not $painel.Listas.ContainsKey($id)) { return @() }
    foreach ($linha in $painel.Listas[$id].CheckedItems) { [void]$r.Add([string]$linha.Tag) }
    return @($r)
}
function MarcadosDeTudo {
    $r = New-Object System.Collections.ArrayList
    foreach ($a in $abas) { foreach ($uid in @(MarcadosDaAba $a.Id)) { [void]$r.Add($uid) } }
    return @($r)
}
function PodeMarcar([string]$uid) {
    return ([string]$painel.Estados[$uid] -notin @('naoexiste', 'ausente', ''))
}
function MarcarAba {
    $painel.Montando = $true
    foreach ($linha in $painel.Listas[$painel.Aba].Items) {
        $uid = [string]$linha.Tag
        if ((PodeMarcar $uid) -and ($porUid[$uid].Rec -or [string]$painel.Estados[$uid] -in @('desligado', 'solto'))) { $linha.Checked = $true }
    }
    $painel.Montando = $false
    AtualizarBotoes
}
function DesfeitosDaAba([string]$id) {
    $r = New-Object System.Collections.ArrayList
    foreach ($item in $itens) { if ($item.Aba -eq $id -and [string]$painel.Estados[$item.Uid] -in @('desligado', 'solto', 'parcial')) { [void]$r.Add([string]$item.Uid) } }
    return @($r)
}
function AtualizarBotoes {
    if (-not $painel.Aba -or $null -eq $gui.BtAplicar) { return }
    $n = @(MarcadosDeTudo).Count
    $gui.BtVoltar.Text = 'DESFAZER MARCADOS (' + $n + ')'
    $gui.BtAplicar.Text = 'APLICAR MARCADOS (' + $n + ')'
    $gui.BtAba.Text = 'DESFAZER A ABA ' + (NumeroDaAba $painel.Aba) + ' TODA'
    $feitos = 0
    $normais = 0
    foreach ($item in $itens) {
        if ($item.Aba -ne $painel.Aba) { continue }
        $e = [string]$painel.Estados[$item.Uid]
        if ($e -eq 'desligado') { $feitos++ } elseif ($e -in @('ligado', 'parcial', 'solto')) { $normais++ }
    }
    $gui.Contagem.Text = 'Nesta aba: ' + $feitos + (Flexao $feitos ' feita' ' feitas') + ', ' + $normais + (Flexao $normais ' normal' ' normais')
    foreach ($outra in $abas) {
        $m = @(MarcadosDaAba $outra.Id).Count
        $texto = [string](NumeroDaAba $outra.Id) + '. ' + $outra.Nome
        if ($m -gt 0) { $texto = $texto + ' (' + $m + ')' }
        if ($painel.BotoesAba[$outra.Id].Text -ne $texto) { $painel.BotoesAba[$outra.Id].Text = $texto }
    }
    AjustarAbas
}
function AjustarAbas {
    try {
        $fim = 0
        foreach ($b in $painel.BotoesAba.Values) { if ($b.Bottom -gt $fim) { $fim = $b.Bottom } }
        if ($fim -gt 20 -and [int]$gui.LinhaAbas.Height -ne ($fim + 9)) { $gui.LinhaAbas.Height = $fim + 9 }
    } catch { }
}
function TextoDoItem($item) {
    $quebra = [Environment]::NewLine
    $texto = $item.Nome.ToUpper() + $quebra + 'O que o passo faz: ' + $item.Faco
    if (-not $item.Rec -and $item.Tipo -ne 'inicio') { $texto = $item.Nome.ToUpper() + $quebra + 'Opcional, o 1-aplicar.bat não faz. Se você aplicar: ' + $item.Faco }
    if ($item.Porque) { $texto = $texto + $quebra + 'Por quê: ' + $item.Porque }
    if ($item.Cuidado) { $texto = $texto + $quebra + 'Atenção: ' + $item.Cuidado }
    return $texto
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
    $gui.Descricao.Text = 'Passo ' + (NumeroDaAba $id) + ' do 1-aplicar.bat. ' + $a.Descricao + [Environment]::NewLine + 'Marque o que quer de volta e clique em DESFAZER MARCADOS. Clique em uma linha para ver o que ela faz.'
    if ($painel.Listas[$id].Items.Count -eq 0) { $gui.Descricao.Text = 'Passo ' + (NumeroDaAba $id) + ' do 1-aplicar.bat. A lista está vazia porque nenhum programa abre sozinho neste PC.' }
    AtualizarBotoes
    AjustarColunas $painel.Listas[$id]
}
function MostrarDescricao($lista) {
    if ($lista.SelectedItems.Count -eq 0) { return }
    $gui.Descricao.Text = TextoDoItem $porUid[[string]$lista.SelectedItems[0].Tag]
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
    $r = RotuloDoEstado $porUid[$uid] ([string]$painel.Estados[$uid]) ([bool]$painel.Mantidos[$uid])
    $linha.SubItems[1].Text = $r.Texto
    $linha.SubItems[1].ForeColor = $r.Cor
}
function PintarAtualizacoes {
    $e = [string]$painel.Estados['seguranca:update']
    if ($e -eq 'desligado' -or $e -eq 'solto') {
        $quando = ''
        if ($painel.Dias -ge 0) { $quando = ' Última atualização: ' + $(if ($painel.Dias -eq 0) { 'hoje' } else { 'há ' + $painel.Dias + (Flexao $painel.Dias ' dia' ' dias') }) + '.' }
        $gui.TextoUpdate.Text = 'Windows Update: TRAVADO. Nada baixa nem reinicia sozinho.' + $quando
        $gui.TextoUpdate.ForeColor = [System.Drawing.Color]::Gold
        if ($painel.Dias -ge 45) {
            $gui.TextoUpdate.Text = 'Windows Update: TRAVADO.' + $quando + ' Já há correções de segurança novas: ligue, atualize e trave de novo.'
            $gui.TextoUpdate.ForeColor = [System.Drawing.Color]::Tomato
        }
        $gui.BtUpdate.Text = 'LIGAR ATUALIZAÇÕES'
        $gui.BtUpdate.BackColor = CorDaJanela 'verde'
    } elseif ($e -eq 'ligado' -or $e -eq 'parcial') {
        $gui.TextoUpdate.Text = 'Windows Update: LIGADO. Atualize tudo, reinicie e trave de novo aqui.'
        $gui.TextoUpdate.ForeColor = [System.Drawing.Color]::LightGreen
        $gui.BtUpdate.Text = 'TRAVAR ATUALIZAÇÕES'
        $gui.BtUpdate.BackColor = CorDaJanela 'azul'
    } else {
        $gui.TextoUpdate.Text = 'Windows Update: lendo...'
        $gui.TextoUpdate.ForeColor = [System.Drawing.Color]::Silver
    }
}
function Ocupar([bool]$sim) {
    $gui.Ocupado = $sim
    foreach ($b in $gui.Botoes) { $b.Enabled = -not $sim }
    if ($sim) { $gui.Feitos = 0; $gui.Barra.Value = 0; $gui.Barra.Visible = $true } else { $gui.Barra.Visible = $false }
}
function PedirAoMotor($pedido, [string]$texto, [int]$total) {
    $gui.Total = [Math]::Max(1, $total)
    $gui.Barra.Maximum = $gui.Total
    $painel.Acao = [string]$pedido.Acao
    $gui.Situacao.Text = $texto
    $gui.Situacao.ForeColor = [System.Drawing.Color]::White
    Ocupar $true
    IniciarPedido $pedido
    $gui.Relogio.Start()
}
function TerminarPedido([bool]$reiniciar) {
    $gui.Relogio.Stop()
    EncerrarPedido
    Ocupar $false
    PintarAtualizacoes
    if ($painel.Acao -eq 'ler') {
        AtualizarBotoes
        return
    }
    $painel.Montando = $true
    foreach ($a in $abas) { foreach ($linha in @($painel.Listas[$a.Id].CheckedItems)) { if ($painel.Marcar -contains [string]$linha.Tag) { $linha.Checked = $false } } }
    $painel.Montando = $false
    AtualizarBotoes
    if ($reiniciar) { $gui.Reiniciar = $true; $gui.Situacao.Text = $gui.Situacao.Text + ' Reinicie o PC quando terminar.' }
    $gui.BtReiniciar.Visible = [bool]$gui.Reiniciar
    try { $gui.Caixa.ScrollToCaret() } catch { }
    PerguntarVoltaram
}
function PerguntarVoltaram {
    $uids = @($painel.Voltaram | Where-Object { $_ })
    $painel.Voltaram = @()
    if ($uids.Count -eq 0) { return }
    $quebra = [Environment]::NewLine
    $nomes = @($uids | ForEach-Object { '- ' + $porUid[$_].Nome }) -join $quebra
    $texto = 'As atualizações estão travadas. Isto voltou a ser como era antes do 1-aplicar.bat:' + $quebra + $quebra + $nomes + $quebra + $quebra + 'Aplicar de novo?' + $quebra + $quebra + 'Sim = aplico de novo agora' + $quebra + 'Não = deixo como está e não pergunto mais'
    $painel.Marcar = $uids
    if ((Perguntar $texto 'Voltou com a atualização' 'YesNo' 'Question') -eq 'Yes') { PedirAoMotor @{ Acao = 'aplicar'; Itens = $uids } 'Aplicando de novo...' $uids.Count }
    else { PedirAoMotor @{ Acao = 'manter'; Itens = $uids } 'Deixando como está...' $uids.Count }
}
function AtenderFila {
    if (EsperandoCarga) { return }
    $mensagem = $null
    $n = 0
    while ($n -lt 80 -and $ponteJanela.Fila.TryDequeue([ref]$mensagem)) {
        $n++
        switch ([string]$mensagem.T) {
            'log' { EscreverCaixa ([string]$mensagem.Texto) ([string]$mensagem.Cor) }
            'item' { $painel.Estados[[string]$mensagem.Uid] = [string]$mensagem.Estado; $painel.Mantidos[[string]$mensagem.Uid] = [bool]$mensagem.Mantido; if ([string]$mensagem.Uid -eq 'seguranca:update') { $painel.Dias = [int]$mensagem.Dias }; PintarLinha ([string]$mensagem.Uid) }
            'avanco' { $gui.Feitos = [Math]::Min($gui.Total, $gui.Feitos + 1); try { $gui.Barra.Value = $gui.Feitos } catch { } }
            'agora' {
                $gui.Situacao.Text = [string]$mensagem.Texto
                if ($mensagem.Problema) { $gui.Situacao.ForeColor = [System.Drawing.Color]::Gold } elseif ($mensagem.Fim) { $gui.Situacao.ForeColor = [System.Drawing.Color]::LightGreen } else { $gui.Situacao.ForeColor = [System.Drawing.Color]::White }
            }
            'abrir' { try { Start-Process ([string]$mensagem.Alvo) } catch { } }
            'voltaram' { $painel.Voltaram = @($mensagem.Uids) }
            'fim' { TerminarPedido ([bool]$mensagem.Reiniciar); return }
        }
    }
    if ($n -eq 0 -and $null -ne $trabalho.Andamento -and $trabalho.Andamento.IsCompleted) {
        EscreverCaixa 'O trabalho parou antes da hora. Clique em Atualizar para ler tudo de novo.' 'Red'
        TerminarPedido $false
    }
}
function Perguntar([string]$texto, [string]$titulo, [string]$botoes, [string]$icone) {
    return [string][System.Windows.Forms.MessageBox]::Show($texto, $titulo, $botoes, $icone)
}
function ListaDeNomes($uids) {
    $quebra = [Environment]::NewLine
    $uids = @($uids)
    $nomes = @($uids | Select-Object -First 12 | ForEach-Object { '- ' + $porUid[$_].Nome })
    if ($uids.Count -gt 12) { $nomes += ('- e mais ' + ($uids.Count - 12)) }
    return ($nomes -join $quebra)
}
function AvisarNadaMarcado {
    [void](Perguntar 'Não há nada marcado. Marque ao menos uma opção, clicando no quadradinho da linha.' 'Nada marcado' 'OK' 'Information')
}
function PedirAplicar {
    if ($gui.Ocupado) { return }
    $uids = @(MarcadosDeTudo)
    if ($uids.Count -eq 0) { AvisarNadaMarcado; return }
    $quebra = [Environment]::NewLine
    $texto = 'Vou aplicar ' + (Quantas $uids.Count) + ' e explicar cada uma na caixa de baixo:' + $quebra + $quebra + (ListaDeNomes $uids)
    $apps = @($uids | Where-Object { $porUid[$_].Estilo -eq 'app' }).Count
    if ($apps -gt 0) { $texto = $texto + $quebra + $quebra + 'Vou remover ' + $apps + (Flexao $apps ' aplicativo' ' aplicativos') + '. Para trazer de volta, uso a cópia que o Windows guarda ou baixo da Microsoft.' }
    if ($uids -contains 'seguranca:update') { $texto = $texto + $quebra + $quebra + 'O Windows Update fica travado até você clicar em LIGAR ATUALIZAÇÕES. Ligue uma vez por mês para receber as correções de segurança.' }
    if ((Perguntar ($texto + $quebra + $quebra + 'Começar?') 'Aplicar' 'YesNo' 'Question') -ne 'Yes') { return }
    $painel.Marcar = $uids
    PedirAoMotor @{ Acao = 'aplicar'; Itens = $uids } 'Começando...' $uids.Count
}
function PedirVoltar($uids, [string]$oque) {
    if ($gui.Ocupado) { return }
    $uids = @($uids)
    $quebra = [Environment]::NewLine
    $texto = 'Vou desfazer ' + $oque + ' e deixar como o Windows vem:' + $quebra + $quebra + (ListaDeNomes $uids)
    $apps = @($uids | Where-Object { $porUid[$_].Estilo -eq 'app' }).Count
    if ($apps -gt 0) { $texto = $texto + $quebra + $quebra + 'Os aplicativos voltam da cópia que o Windows guarda. Se um deles não tiver mais cópia, baixo da Microsoft Store: aí precisa de internet e pode demorar.' }
    if ((Perguntar ($texto + $quebra + $quebra + 'Fica assim até você abrir o 1-aplicar.bat de novo. Continuar?') 'Desfazer' 'YesNo' 'Question') -ne 'Yes') { return }
    $painel.Marcar = $uids
    PedirAoMotor @{ Acao = 'voltar'; Itens = $uids } 'Desfazendo...' $uids.Count
}
function PedirVoltarMarcados {
    $uids = @(MarcadosDeTudo)
    if ($uids.Count -eq 0) { AvisarNadaMarcado; return }
    PedirVoltar $uids (Quantas $uids.Count)
}
function PedirVoltarAba {
    $uids = @(DesfeitosDaAba $painel.Aba)
    if ($uids.Count -eq 0) { [void](Perguntar 'Nesta aba não há nada para desfazer: tudo já está como o Windows vem.' 'Nada para desfazer' 'OK' 'Information'); return }
    PedirVoltar $uids ('a aba ' + (NumeroDaAba $painel.Aba) + ' inteira')
}
function PedirDesfazer {
    if ($gui.Ocupado) { return }
    $quebra = [Environment]::NewLine
    $texto = 'Isto desfaz os ' + $abas.Count + ' passos e devolve cada valor ao que era antes do 1-aplicar.bat.'
    if (Test-Path -LiteralPath 'C:\backup-reg') { $texto = 'Isto desfaz os ' + $abas.Count + ' passos e também o que o antigo 1-otimizar-tudo.bat mudou. O Windows volta ao que era antes dos dois.' }
    $texto = $texto + $quebra + $quebra + 'Quer reinstalar também os aplicativos removidos?' + $quebra + $quebra + 'Sim = desfaz tudo e reinstala os aplicativos' + $quebra + 'Não = desfaz tudo, menos os aplicativos' + $quebra + 'Cancelar = não faz nada'
    $r = Perguntar $texto 'Desfazer tudo' 'YesNoCancel' 'Warning'
    if ($r -ne 'Yes' -and $r -ne 'No') { return }
    $painel.Marcar = @($itens | ForEach-Object { $_.Uid })
    PedirAoMotor @{ Acao = 'desfazer'; Apps = ($r -eq 'Yes') } 'Desfazendo...' $itens.Count
}
function PedirUpdate {
    if ($gui.Ocupado) { return }
    $quebra = [Environment]::NewLine
    $ligar = ([string]$painel.Estados['seguranca:update'] -in @('desligado', 'solto'))
    $texto = 'Vou travar o Windows Update. Nada baixa nem reinicia até você ligar de novo.' + $quebra + $quebra + 'Loja, Xbox e Minecraft não atualizam enquanto isso. O antivírus continua recebendo vacina por outro caminho, se o primeiro item da aba 14 estiver feito.' + $quebra + $quebra + 'Depois de travar, confiro se a atualização trouxe algo de volta.' + $quebra + $quebra + 'Travar?'
    if ($ligar) { $texto = 'Vou tirar a trava e abrir a tela do Windows Update.' + $quebra + $quebra + 'Atualize tudo, reinicie, abra o 2-desfazer.bat e clique em TRAVAR ATUALIZAÇÕES.' + $quebra + $quebra + 'Ligar?' }
    if ((Perguntar $texto 'Atualizações do Windows' 'YesNo' 'Question') -ne 'Yes') { return }
    $painel.Marcar = @('seguranca:update')
    PedirAoMotor @{ Acao = 'update'; Ligar = $ligar } 'Mudando o Windows Update...' 1
}
function NovaCelula([string]$tipo) {
    $c = New-Object System.Windows.Forms.Panel
    $c.Dock = 'Fill'
    $c.Margin = New-Object System.Windows.Forms.Padding(0)
    $c.BackColor = CorDaJanela $tipo
    return $c
}
function AbrirJanela {
    $form = New-Object System.Windows.Forms.Form
    $form.Text = '2 - Desfazer'
    $form.StartPosition = 'CenterScreen'
    $area = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    $form.ClientSize = New-Object System.Drawing.Size([Math]::Min(1200, $area.Width - 30), [Math]::Min(800, $area.Height - 60))
    $form.MinimumSize = New-Object System.Drawing.Size(940, 640)
    $form.BackColor = CorDaJanela 'fundo'
    $form.ForeColor = CorDaJanela 'claro'
    $form.Font = New-Object System.Drawing.Font('Segoe UI', 9.5)
    $raiz = NovaTabela 7
    $raiz.Padding = New-Object System.Windows.Forms.Padding(12, 8, 12, 10)
    NovaLinhaTabela $raiz 'Absolute' 62
    NovaLinhaTabela $raiz 'Absolute' 44
    NovaLinhaTabela $raiz 'Absolute' 82
    $gui.LinhaAbas = $raiz.RowStyles[2]
    NovaLinhaTabela $raiz 'Percent' 56
    NovaLinhaTabela $raiz 'Absolute' 88
    NovaLinhaTabela $raiz 'Absolute' 46
    NovaLinhaTabela $raiz 'Percent' 44
    [void]$form.Controls.Add($raiz)

    $topo = NovaCelula 'fundo'
    $titulo = NovoRotulo 'Desfazer ou escolher' 'claro' 15 $true
    $titulo.Location = New-Object System.Drawing.Point(0, 0)
    [void]$topo.Controls.Add($titulo)
    $sub = NovoRotulo ($nomeWindows + ' (build ' + $build + '). Cada aba é um passo do 1-aplicar.bat, com o mesmo número.') 'prata' 9.5 $false
    $sub.Location = New-Object System.Drawing.Point(2, 34)
    if ($outraConta) { $sub.Text = 'Atenção: a conta aberta é ' + $outraConta + ' e a permissão veio de ' + $env:USERNAME + '. Entre com a conta de administrador e rode de novo.'; $sub.ForeColor = CorDaJanela 'ouro' }
    [void]$topo.Controls.Add($sub)
    $btDesfazer = NovoBotao 'DESFAZER TUDO' 'vermelho' 190 38
    $btDesfazer.Font = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Bold)
    $btDesfazer.Anchor = 'Top, Right'
    $btDesfazer.Location = New-Object System.Drawing.Point(($topo.Width - 194), 6)
    [void]$topo.Controls.Add($btDesfazer)
    [void]$raiz.Controls.Add($topo, 0, 0)

    $faixaUpdate = NovaCelula 'faixa'
    $textoUpdate = NovoRotulo 'Windows Update: lendo...' 'prata' 9.5 $true
    $textoUpdate.Location = New-Object System.Drawing.Point(10, 10)
    [void]$faixaUpdate.Controls.Add($textoUpdate)
    $btUpdate = NovoBotao 'LIGAR ATUALIZAÇÕES' 'verde' 190 32
    $btUpdate.Anchor = 'Top, Right'
    $btUpdate.Location = New-Object System.Drawing.Point(($faixaUpdate.Width - 196), 5)
    [void]$faixaUpdate.Controls.Add($btUpdate)
    [void]$raiz.Controls.Add($faixaUpdate, 0, 1)

    $faixa = New-Object System.Windows.Forms.FlowLayoutPanel
    $faixa.Dock = 'Fill'
    $faixa.WrapContents = $true
    $faixa.Margin = New-Object System.Windows.Forms.Padding(0, 6, 0, 0)
    $meio = NovaCelula 'fundo'
    foreach ($a in $abas) {
        $bt = NovoBotao ([string](NumeroDaAba $a.Id) + '. ' + $a.Nome) 'apagado' 0 32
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
        [void]$lista.Columns.Add('Situação', 172)
        [void]$lista.Columns.Add('O que faço', 600)
        foreach ($item in $itens) {
            if ($item.Aba -ne $a.Id) { continue }
            $linha = New-Object System.Windows.Forms.ListViewItem([string]$item.Nome)
            [void]$linha.SubItems.Add('lendo...')
            $resumo = [string]$item.Faco
            if (-not $item.Rec -and $item.Tipo -ne 'inicio') { $resumo = 'Opcional, não vem feito. ' + $resumo }
            [void]$linha.SubItems.Add($resumo)
            $linha.UseItemStyleForSubItems = $false
            $linha.ForeColor = [System.Drawing.Color]::Gainsboro
            $linha.SubItems[1].ForeColor = [System.Drawing.Color]::Gray
            $linha.SubItems[2].ForeColor = [System.Drawing.Color]::Silver
            $linha.Tag = [string]$item.Uid
            [void]$lista.Items.Add($linha)
            $painel.Linhas[$item.Uid] = $linha
        }
        $lista.Add_ItemCheck({
            param($remetente, $evento)
            if ([string]$evento.NewValue -eq 'Checked' -and -not (PodeMarcar ([string]$remetente.Items[$evento.Index].Tag))) { $evento.NewValue = [System.Windows.Forms.CheckState]::Unchecked }
        })
        $lista.Add_ItemChecked({ if (-not $painel.Montando) { AtualizarBotoes } })
        $lista.Add_SelectedIndexChanged({ MostrarDescricao $this })
        $lista.Add_Resize({ AjustarColunas $this })
        [void]$meio.Controls.Add($lista)
        $painel.Listas[$a.Id] = $lista
    }
    $faixa.Add_Layout({ AjustarAbas })
    [void]$raiz.Controls.Add($faixa, 0, 2)
    [void]$raiz.Controls.Add($meio, 0, 3)

    $descricao = NovoRotulo '' 'claro' 9.5 $false
    $descricao.AutoSize = $false
    $descricao.Dock = 'Fill'
    $descricao.BackColor = CorDaJanela 'faixa'
    $descricao.Padding = New-Object System.Windows.Forms.Padding(8, 4, 8, 4)
    $descricao.Margin = New-Object System.Windows.Forms.Padding(0, 4, 0, 2)
    $descricao.TextAlign = 'MiddleLeft'
    [void]$raiz.Controls.Add($descricao, 0, 4)

    $barraBotoes = New-Object System.Windows.Forms.FlowLayoutPanel
    $barraBotoes.Dock = 'Fill'
    $barraBotoes.WrapContents = $false
    $barraBotoes.Margin = New-Object System.Windows.Forms.Padding(0)
    $btVoltar = NovoBotao 'DESFAZER MARCADOS' 'azul' 210 36
    $btAba = NovoBotao 'DESFAZER A ABA TODA' 'vermelho' 210 36
    $btAplicar = NovoBotao 'APLICAR MARCADOS' 'verde' 200 36
    $btMarcar = NovoBotao 'Marcar todos' 'cinza' 104 36
    $btLimpar = NovoBotao 'Limpar' 'cinza' 74 36
    $btAtualizar = NovoBotao 'Atualizar' 'cinza' 84 36
    $contagem = NovoRotulo '' 'prata' 9.5 $false
    $contagem.Margin = New-Object System.Windows.Forms.Padding(8, 12, 0, 0)
    foreach ($c in @($btVoltar, $btAba, $btAplicar, $btMarcar, $btLimpar, $btAtualizar, $contagem)) { [void]$barraBotoes.Controls.Add($c) }
    [void]$raiz.Controls.Add($barraBotoes, 0, 5)

    $fundoLog = NovaTabela 2
    NovaLinhaTabela $fundoLog 'Absolute' 30
    NovaLinhaTabela $fundoLog 'Percent' 100
    $fundoLog.Margin = New-Object System.Windows.Forms.Padding(0)
    $linhaSituacao = NovaCelula 'fundo'
    $situacao = NovoRotulo '' 'claro' 10.5 $true
    $situacao.Location = New-Object System.Drawing.Point(2, 4)
    $barra = New-Object System.Windows.Forms.ProgressBar
    $barra.Anchor = 'Top, Right'
    $barra.Size = New-Object System.Drawing.Size(260, 16)
    $barra.Location = New-Object System.Drawing.Point(($linhaSituacao.Width - 264), 7)
    $barra.Style = 'Continuous'
    $btReiniciar = NovoBotao 'Reiniciar agora' 'azul' 130 26
    $btReiniciar.Anchor = 'Top, Right'
    $btReiniciar.Location = New-Object System.Drawing.Point(($linhaSituacao.Width - 134), 1)
    $btReiniciar.Visible = $false
    [void]$linhaSituacao.Controls.Add($btReiniciar)
    [void]$linhaSituacao.Controls.Add($barra)
    [void]$linhaSituacao.Controls.Add($situacao)
    [void]$fundoLog.Controls.Add($linhaSituacao, 0, 0)
    $log = NovaCaixaTexto
    $log.WordWrap = $true
    $log.ScrollBars = 'Vertical'
    $log.Margin = New-Object System.Windows.Forms.Padding(2)
    [void]$fundoLog.Controls.Add($log, 0, 1)
    [void]$raiz.Controls.Add($fundoLog, 0, 6)

    $gui.Form = $form
    $gui.Caixa = $log
    $gui.Descricao = $descricao
    $gui.Contagem = $contagem
    $gui.Situacao = $situacao
    $gui.Barra = $barra
    $gui.BtAba = $btAba
    $gui.BtAplicar = $btAplicar
    $gui.BtVoltar = $btVoltar
    $gui.BtUpdate = $btUpdate
    $gui.BtReiniciar = $btReiniciar
    $gui.TextoUpdate = $textoUpdate
    $gui.Botoes = @($btDesfazer, $btUpdate, $btVoltar, $btAba, $btAplicar, $btMarcar, $btLimpar, $btAtualizar, $btReiniciar)
    $relogio = New-Object System.Windows.Forms.Timer
    $relogio.Interval = 60
    $relogio.Add_Tick({ AtenderFila })
    $gui.Relogio = $relogio
    $btAplicar.Add_Click({ PedirAplicar })
    $btVoltar.Add_Click({ PedirVoltarMarcados })
    $btAba.Add_Click({ PedirVoltarAba })
    $btDesfazer.Add_Click({ PedirDesfazer })
    $btUpdate.Add_Click({ PedirUpdate })
    $btReiniciar.Add_Click({ if ((Perguntar 'Reiniciar agora? Salve o que estiver aberto antes.' 'Reiniciar' 'YesNo' 'Question') -eq 'Yes') { $gui.Reiniciar = $false; ReiniciarPC } })
    $btMarcar.Add_Click({ MarcarAba })
    $btLimpar.Add_Click({
        $painel.Montando = $true
        foreach ($a in $abas) { foreach ($linha in @($painel.Listas[$a.Id].CheckedItems)) { $linha.Checked = $false } }
        $painel.Montando = $false
        AtualizarBotoes
    })
    $btAtualizar.Add_Click({ if (-not $gui.Ocupado) { PedirAoMotor @{ Acao = 'ler' } 'Lendo como o Windows está agora...' $itens.Count } })
    $form.Add_FormClosing({
        param($remetente, $evento)
        if ($gui.Ocupado -and $painel.Acao -ne 'ler') {
            [void](Perguntar 'Espere terminar antes de fechar. Parar no meio deixa parte das opções sem aplicar.' 'Aguarde' 'OK' 'Information')
            $evento.Cancel = $true
            return
        }
        if ($gui.Reiniciar) {
            $gui.Reiniciar = $false
            if ((Perguntar 'Parte das mudanças só vale depois de reiniciar. Reiniciar agora? Salve o que estiver aberto antes.' 'Reiniciar' 'YesNo' 'Question') -eq 'Yes') { ReiniciarPC }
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
if ([string]$env:OTIM_ACAO) { ExecutarDireto ([string]$env:OTIM_ACAO); return }
if (PrepararJanelas) {
    if (UnicoAberto) {
        $ponteJanela = CriarPonte
        AbrirJanela
    } else { [void][System.Windows.Forms.MessageBox]::Show('O 1-aplicar.bat ou o 2-desfazer.bat já está aberto. Feche a janela dele antes de abrir outra.', 'Já está aberto', 'OK', 'Information') }
} elseif ($esteArquivo -eq 'desfazer') {
    Write-Host '  Este Windows não abriu a janela. Por aqui eu só consigo desfazer tudo, sem reinstalar aplicativos.' -ForegroundColor Yellow
    $resposta = Read-Host '  Digite DESFAZER e Enter para começar, ou só Enter para sair'
    if ($resposta -eq 'DESFAZER') { ExecutarDireto 'desfazer'; [void](Read-Host '  Terminou. Reinicie o PC. Pressione Enter para fechar') }
} else {
    Write-Host '  Este Windows não abriu a janela. Vou aplicar só o que recomendo, explicando cada passo aqui.' -ForegroundColor Yellow
    $resposta = Read-Host '  Digite S e Enter para começar, ou só Enter para sair'
    if ($resposta -eq 'S') { ExecutarDireto 'aplicar'; [void](Read-Host '  Terminou. Reinicie o PC. Pressione Enter para fechar') }
}
