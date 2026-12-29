param([ValidateSet('E', 'D', 'X')][string]$Perfil = 'D', [switch]$Desfazer)
$tudo = Get-Content "$PSScriptRoot\perfis.json" -Raw -Encoding UTF8 | ConvertFrom-Json
$lista = @($tudo | Where-Object { $_.perf -like "*$Perfil*" -and -not $_.pular })
if ($lista.Count -lt 10) { throw "o perfil $Perfil veio com $($lista.Count) itens" }
"perfil ${Perfil}: $($lista.Count) itens"
$w10 = [Environment]::OSVersion.Version.Build -lt 22000
if ($Desfazer) { [array]::Reverse($lista) }
foreach ($x in $lista) {
    "== $($x.id) $($x.nome)"
    $c = @(if ($Desfazer) { $x.desfazer } else { $x.aplicar }) + @(if ($w10) { if ($Desfazer) { $x.w10_undo } else { $x.w10 } })
    $p = if ($w10 -and $x.w10_troca) { $null } elseif ($Desfazer) { $x.ps_undo } else { $x.ps }
    foreach ($l in $c) { if (-not $l) { continue }; "> $l"; cmd.exe /d /c $l 2>&1 | Out-String | ForEach-Object Trim; "  codigo $LASTEXITCODE" }
    if ($p -and -not ($Desfazer -and $x.apps)) { $b = $p -join "`n"; "PS> $b"; & ([scriptblock]::Create($b)) 2>&1 | Out-String }
}
"fim do perfil $Perfil"
