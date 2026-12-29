param(
    [Parameter(Mandatory)][string]$Antes,
    [Parameter(Mandatory)][string]$Depois,
    [string]$Volta,
    [string]$Pasta = (Join-Path (Get-Location) 'medidas'),
    [double]$MinimoPct = 1
)
$ErrorActionPreference = 'Stop'
$t995 = @(0, 63.657, 9.925, 5.841, 4.604, 4.032, 3.707, 3.499, 3.355, 3.250, 3.169, 3.106, 3.055, 3.012, 2.977, 2.947, 2.921, 2.898, 2.878, 2.861, 2.845, 2.831, 2.819, 2.807, 2.797, 2.787, 2.779, 2.771, 2.763, 2.756, 2.750)

function Get-Resumo([double[]]$v) {
    $m = ($v | Measure-Object -Average).Average
    $s = if ($v.Count -gt 1) { ($v | ForEach-Object { ($_ - $m) * ($_ - $m) } | Measure-Object -Sum).Sum / ($v.Count - 1) } else { 0 }
    [pscustomobject]@{ n = $v.Count; media = $m; var = $s; desvio = [math]::Sqrt($s) }
}

function Get-Diferenca($x, $y) {
    $ea = $x.var / $x.n; $ed = $y.var / $y.n; $ep = [math]::Sqrt($ea + $ed)
    $gl = if ($ep -gt 0) { [math]::Max(1, [math]::Floor([math]::Pow($ea + $ed, 2) / ([math]::Pow($ea, 2) / ($x.n - 1) + [math]::Pow($ed, 2) / ($y.n - 1)))) } else { 30 }
    $t = if ($gl -le 30) { $t995[$gl] } else { 2.576 }
    $dif = $y.media - $x.media
    [pscustomobject]@{ pct = 100 * $dif / $x.media; de = 100 * ($dif - $t * $ep) / $x.media; ate = 100 * ($dif + $t * $ep) / $x.media; sinal = $(if ([math]::Abs($dif) -gt $t * $ep -and [math]::Abs(100 * $dif / $x.media) -ge $MinimoPct) { [math]::Sign($dif) } else { 0 }) }
}

$tudo = Get-ChildItem $Pasta -Filter '*.json' | ForEach-Object { $j = [IO.File]::ReadAllText($_.FullName) | ConvertFrom-Json; $j }
$a = @($tudo | Where-Object etapa -eq $Antes); $d = @($tudo | Where-Object etapa -eq $Depois); $z = @(if ($Volta) { $tudo | Where-Object etapa -eq $Volta })
if ($a.Count -lt 2 -or $d.Count -lt 2 -or ($Volta -and $z.Count -lt 2)) { throw "Preciso de pelo menos 2 rodadas em cada etapa (antes: $($a.Count), depois: $($d.Count), volta: $($z.Count))." }
$poucas = $a.Count -lt 5 -or $d.Count -lt 5 -or ($Volta -and $z.Count -lt 5)
$sobe = 'fps_medio', 'fps_p1', 'fps_p01', 'fps_1pc_pior'
foreach ($c in 'fps_medio', 'fps_p1', 'fps_p01', 'fps_1pc_pior', 'quadro_ms_desvio', 'latencia_tela_ms') {
    $va = [double[]]@($a.$c | Where-Object { $null -ne $_ }); $vd = [double[]]@($d.$c | Where-Object { $null -ne $_ })
    if ($va.Count -lt 2 -or $vd.Count -lt 2) { continue }
    $x = Get-Resumo $va; $y = Get-Resumo $vd; $r = Get-Diferenca $x $y
    $sentido = if ($sobe -contains $c) { 1 } else { -1 }
    $nome = if ($r.sinal * $sentido -gt 0) { 'melhorou' } else { 'piorou' }
    $linha = [ordered]@{
        Medida = $c
        Antes = '{0:F2} ± {1:F2}' -f $x.media, $x.desvio
        Depois = '{0:F2} ± {1:F2}' -f $y.media, $y.desvio
        'Diferença %' = '{0:+0.0;-0.0;0.0}' -f $r.pct
        'Intervalo 99%' = '{0:+0.0;-0.0;0.0}% a {1:+0.0;-0.0;0.0}%' -f $r.de, $r.ate
    }
    $confirma = $false
    if ($Volta) {
        $w = Get-Resumo ([double[]]@($z.$c | Where-Object { $null -ne $_ })); $r2 = Get-Diferenca $w $y
        $linha['Volta'] = '{0:F2} ± {1:F2}' -f $w.media, $w.desvio
        $confirma = $r2.sinal -eq $r.sinal
    }
    $linha['Conclusao'] = if ($poucas) { 'poucas rodadas: não conclua nada' }
    elseif ($r.sinal -eq 0) { 'sem diferença comprovada' }
    elseif (-not $Volta) { "$nome, mas falta confirmar: desfaça, meça de novo e use -Volta" }
    elseif ($confirma) { "$nome, e voltou ao normal ao desfazer" }
    else { 'não confirmado: o valor não voltou ao desfazer' }
    [pscustomobject]$linha
}
if ($poucas) { Write-Warning 'Faça pelo menos 5 rodadas por etapa.' }
