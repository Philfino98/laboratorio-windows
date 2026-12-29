param(
    [Parameter(Mandatory)][string]$PresentMon,
    [Parameter(Mandatory)][string]$Processo,
    [Parameter(Mandatory)][string]$Etapa,
    [int]$Segundos = 60,
    [int]$Rodadas = 5,
    [int]$Atraso = 5,
    [string]$Saida = (Join-Path (Get-Location) 'medidas'),
    [string]$Etl,
    [string[]]$Extra = @(),
    [switch]$SemPausa
)
$ErrorActionPreference = 'Stop'
$adm = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $adm -and -not $Etl) { throw 'Abra o PowerShell como administrador: o PresentMon lê eventos do sistema.' }
if (-not (Test-Path $PresentMon)) { throw "Não achei $PresentMon." }
New-Item -ItemType Directory -Force $Saida | Out-Null

function Get-Percentil([double[]]$v, [double]$p) {
    $i = ($v.Count - 1) * $p; $b = [math]::Floor($i); $a = [math]::Ceiling($i)
    $v[$b] + ($v[$a] - $v[$b]) * ($i - $b)
}

function Get-Resumo([string]$csv) {
    $linhas = @(Import-Csv $csv)
    if ($linhas.Count -lt 100) { throw "Só $($linhas.Count) quadros. O jogo estava aberto e em primeiro plano?" }
    $nomes = @($linhas[0].PSObject.Properties.Name)
    $col = @('MsBetweenPresents', 'FrameTime') | Where-Object { $nomes -contains $_ } | Select-Object -First 1
    $tela = @('MsUntilDisplayed', 'DisplayLatency') | Where-Object { $nomes -contains $_ } | Select-Object -First 1
    $cult = [Globalization.CultureInfo]::InvariantCulture
    $q = @($linhas | Group-Object SwapChainAddress | Sort-Object Count -Descending)[0].Group
    $t = [double[]]@($q | Where-Object { $_.$col -and $_.$col -ne 'NA' } | ForEach-Object { [double]::Parse($_.$col, $cult) } | Where-Object { $_ -gt 0 } | Sort-Object)
    $m = ($t | Measure-Object -Average).Average
    $pior = [math]::Max(1, [math]::Floor($t.Count * 0.01))
    $lat = if ($tela) { [double[]]@($q | Where-Object { $_.$tela -and $_.$tela -ne 'NA' } | ForEach-Object { [double]::Parse($_.$tela, $cult) } | Where-Object { $_ -gt 0 }) } else { @() }
    $dp = [math]::Sqrt((($t | ForEach-Object { ($_ - $m) * ($_ - $m) }) | Measure-Object -Sum).Sum / [math]::Max(1, $t.Count - 1))
    [ordered]@{
        quadros = $t.Count
        fps_medio = [math]::Round(1000 / $m, 2)
        fps_p1 = [math]::Round(1000 / (Get-Percentil $t 0.99), 2)
        fps_p01 = [math]::Round(1000 / (Get-Percentil $t 0.999), 2)
        fps_1pc_pior = [math]::Round(1000 / (($t[($t.Count - $pior)..($t.Count - 1)] | Measure-Object -Average).Average), 2)
        quadro_ms_desvio = [math]::Round($dp, 3)
        latencia_tela_ms = if ($lat.Count) { [math]::Round(($lat | Measure-Object -Average).Average, 2) } else { $null }
    }
}

if ($Etl) { $Rodadas = 1; $SemPausa = $true }
foreach ($r in 1..$Rodadas) {
    if (-not $SemPausa) { Read-Host "Rodada $r de ${Rodadas}: vá para a mesma cena do jogo, aperte Enter aqui e volte para o jogo em $Atraso s" | Out-Null }
    $csv = Join-Path $Saida ('{0}-{1:00}.csv' -f $Etapa, $r)
    if (Test-Path $csv) { Remove-Item $csv }
    $a = @('--process_name', "`"$Processo`"", '--output_file', "`"$csv`"", '--no_console_stats')
    if ($Etl) { $a += '--etl_file', "`"$((Resolve-Path $Etl).Path)`"" }
    else { $a += '--delay', $Atraso, '--timed', $Segundos, '--terminate_after_timed', '--stop_existing_session', '--session_name', 'Laboratorio' }
    $p = Start-Process -FilePath $PresentMon -ArgumentList ($a + $Extra) -Wait -PassThru -NoNewWindow
    if (-not (Test-Path $csv)) { throw "O PresentMon não gravou nada (código $($p.ExitCode)). Confira o nome do processo." }
    $res = [ordered]@{ etapa = $Etapa; rodada = $r; processo = $Processo; data = (Get-Date).ToString('s') } + (Get-Resumo $csv)
    [IO.File]::WriteAllText([IO.Path]::ChangeExtension($csv, '.json'), ($res | ConvertTo-Json), (New-Object Text.UTF8Encoding($false)))
    [pscustomobject]$res | Format-List | Out-String | Write-Host
}
