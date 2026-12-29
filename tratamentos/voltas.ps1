$lista = Get-Content "$PSScriptRoot\voltas.json" -Raw -Encoding UTF8 | ConvertFrom-Json
$o = New-Object System.Collections.Generic.List[object]
function C($l) { $r = (cmd.exe /d /c $l 2>&1 | Out-String).Trim(); [ordered]@{ c = $l; codigo = $LASTEXITCODE; saida = $r.Substring(0, [math]::Min(400, $r.Length)) } }
function P($l) { $f = 0; try { $r = (& ([scriptblock]::Create($l)) 2>&1 | Tee-Object -Variable z | Out-String).Trim(); $f = @($z | Where-Object { $_ -is [Management.Automation.ErrorRecord] }).Count } catch { $r = "FALHA: $_"; $f = 1 }; [ordered]@{ c = $l; codigo = $f; saida = $r.Substring(0, [math]::Min(400, $r.Length)) } }
foreach ($x in $lista) {
    "== $($x.id)"
    $o.Add([ordered]@{ id = $x.id; ruim = @(foreach ($l in $x.ruim) { C $l }); volta = @(foreach ($l in $x.volta) { C $l }) + @(foreach ($l in $x.volta_ps) { P $l }) })
    [IO.File]::WriteAllText('C:\lab\voltas.json', ($o.ToArray() | ConvertTo-Json -Depth 6), [Text.UTF8Encoding]::new($false))
}
$o.Add([ordered]@{ id = 'energia'; saida = (powercfg /query scheme_current | Out-String) })
$o.Add([ordered]@{ id = 'suspensao'; saida = (powercfg /a | Out-String) })
[IO.File]::WriteAllText('C:\lab\voltas.json', ($o.ToArray() | ConvertTo-Json -Depth 6), [Text.UTF8Encoding]::new($false))
'JSON-INICIO'
Get-Content C:\lab\voltas.json -Raw -Encoding UTF8
'JSON-FIM'
