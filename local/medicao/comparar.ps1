param(
    [Parameter(Mandatory)][string]$Antes,
    [Parameter(Mandatory)][string]$Depois,
    [string]$Pasta = (Join-Path (Get-Location) 'medidas')
)
$ErrorActionPreference = 'Stop'
$t975 = @(0, 12.706, 4.303, 3.182, 2.776, 2.571, 2.447, 2.365, 2.306, 2.262, 2.228, 2.201, 2.179, 2.160, 2.145, 2.131, 2.120, 2.110, 2.101, 2.093, 2.086, 2.080, 2.074, 2.069, 2.064, 2.060, 2.056, 2.052, 2.048, 2.045, 2.042)

function Get-Resumo([double[]]$v) {
    $m = ($v | Measure-Object -Average).Average
    $s = if ($v.Count -gt 1) { ($v | ForEach-Object { ($_ - $m) * ($_ - $m) } | Measure-Object -Sum).Sum / ($v.Count - 1) } else { 0 }
    [pscustomobject]@{ n = $v.Count; media = $m; var = $s; desvio = [math]::Sqrt($s) }
}

$tudo = Get-ChildItem $Pasta -Filter '*.json' | ForEach-Object { [IO.File]::ReadAllText($_.FullName) | ConvertFrom-Json }
$a = @($tudo | Where-Object etapa -eq $Antes); $d = @($tudo | Where-Object etapa -eq $Depois)
if ($a.Count -lt 2 -or $d.Count -lt 2) { throw "Preciso de pelo menos 2 rodadas em cada etapa (antes: $($a.Count), depois: $($d.Count))." }
if ($a.Count -lt 5 -or $d.Count -lt 5) { Write-Warning 'Com menos de 5 rodadas, só diferenças grandes aparecem.' }
$sobe = 'fps_medio', 'fps_p1', 'fps_p01', 'fps_1pc_pior'
foreach ($c in 'fps_medio', 'fps_p1', 'fps_p01', 'fps_1pc_pior', 'quadro_ms_desvio', 'latencia_tela_ms') {
    $va = [double[]]@($a.$c | Where-Object { $null -ne $_ }); $vd = [double[]]@($d.$c | Where-Object { $null -ne $_ })
    if ($va.Count -lt 2 -or $vd.Count -lt 2) { continue }
    $x = Get-Resumo $va; $y = Get-Resumo $vd
    $ea = $x.var / $x.n; $ed = $y.var / $y.n; $ep = [math]::Sqrt($ea + $ed)
    $gl = if ($ep -gt 0) { [math]::Max(1, [math]::Floor([math]::Pow($ea + $ed, 2) / ([math]::Pow($ea, 2) / ($x.n - 1) + [math]::Pow($ed, 2) / ($y.n - 1)))) } else { 30 }
    $t = if ($gl -le 30) { $t975[$gl] } else { 1.96 }
    $dif = $y.media - $x.media; $marg = $t * $ep
    $melhor = if ($sobe -contains $c) { $dif -gt 0 } else { $dif -lt 0 }
    $v = if ([math]::Abs($dif) -le $marg) { 'sem diferença comprovada' } elseif ($melhor) { 'melhorou' } else { 'piorou' }
    [pscustomobject]@{
        Medida = $c
        Antes = '{0:F2} ± {1:F2}' -f $x.media, $x.desvio
        Depois = '{0:F2} ± {1:F2}' -f $y.media, $y.desvio
        'Diferença %' = '{0:+0.0;-0.0;0.0}' -f (100 * $dif / $x.media)
        'Intervalo 95%' = '{0:+0.0;-0.0;0.0}% a {1:+0.0;-0.0;0.0}%' -f (100 * ($dif - $marg) / $x.media), (100 * ($dif + $marg) / $x.media)
        Conclusao = $v
    }
}
