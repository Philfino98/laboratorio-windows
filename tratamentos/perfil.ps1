param([ValidateSet('E', 'D', 'X')][string]$Perfil = 'D', [switch]$Desfazer)
$lista = Get-Content "$PSScriptRoot\perfis.json" -Raw -Encoding UTF8 | ConvertFrom-Json | Where-Object { $_.perf -like "*$Perfil*" -and -not $_.pular }
if ($Desfazer) { [array]::Reverse($lista) }
foreach ($x in $lista) {
    "== $($x.id) $($x.nome)"
    $c = if ($Desfazer) { $x.desfazer } else { $x.aplicar }
    $p = if ($Desfazer) { $x.ps_undo } else { $x.ps }
    foreach ($l in $c) { "> $l"; cmd.exe /d /c $l 2>&1 | Out-String | ForEach-Object Trim; "  codigo $LASTEXITCODE" }
    if ($p -and -not ($Desfazer -and $x.apps)) { $b = $p -join "`n"; "PS> $b"; try { & ([scriptblock]::Create($b)) 2>&1 | Out-String } catch { "FALHA $_" } }
}
"fim do perfil $Perfil"
