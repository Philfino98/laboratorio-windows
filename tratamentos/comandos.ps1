$tudo = Get-Content "$PSScriptRoot\perfis.json" -Raw -Encoding UTF8 | ConvertFrom-Json
$lista = @($tudo | Where-Object { $_.cls -ne 'E' })
$w10 = [Environment]::OSVersion.Version.Build -lt 22000
$o = New-Object System.Collections.Generic.List[object]
function C($l) { $t = Get-Date; $r = (cmd.exe /d /c $l 2>&1 | Out-String).Trim(); [ordered]@{ c = $l; codigo = $LASTEXITCODE; saida = $r.Substring(0, [math]::Min(2500, $r.Length)); s = [math]::Round(((Get-Date) - $t).TotalSeconds, 1) } }
function P($l) { $t = Get-Date; $b = $l -join "`n"; $r = (& ([scriptblock]::Create($b)) 2>&1 | Tee-Object -Variable z | Out-String).Trim(); $f = @($z | Where-Object { $_ -is [Management.Automation.ErrorRecord] }).Count; [ordered]@{ c = $b; codigo = $f; saida = $r.Substring(0, [math]::Min(6000, $r.Length)); s = [math]::Round(((Get-Date) - $t).TotalSeconds, 1) } }
foreach ($x in $lista) {
    "== $($x.id)"
    if ($w10 -and $x.w10_troca) { $x.ps = $null; $x.ps_undo = $null; $x.ps_ver = $null }
    $h = [ordered]@{ id = $x.id }
    $h.antes = @(foreach ($l in $x.verificar) { C $l }); if ($x.ps_ver) { $h.antes += P $x.ps_ver }
    $h.aplicar = @(foreach ($l in $x.aplicar) { C $l }); if ($x.ps) { $h.aplicar += P $x.ps }
    if ($w10) { foreach ($l in $x.w10) { $h.aplicar += C $l } }
    $h.depois = @(foreach ($l in $x.verificar) { C $l }); if ($x.ps_ver) { $h.depois += P $x.ps_ver }
    if (-not $x.apps -and $x.id -notin 'SEG-01', 'SEG-02', 'DEB-06') {
        $h.desfazer = @(foreach ($l in $x.desfazer) { C $l }); if ($x.ps_undo) { $h.desfazer += P $x.ps_undo }
        if ($w10) { foreach ($l in $x.w10_undo) { $h.desfazer += C $l } }
        $h.voltou = @(foreach ($l in $x.verificar) { C $l }); if ($x.ps_ver) { $h.voltou += P $x.ps_ver }
    }
    $o.Add($h)
    [IO.File]::WriteAllText('C:\lab\comandos.json', ($o.ToArray() | ConvertTo-Json -Depth 6), [Text.UTF8Encoding]::new($false))
}
'JSON-INICIO'
Get-Content C:\lab\comandos.json -Raw -Encoding UTF8
'JSON-FIM'
