param([string]$Lista, [string]$Saida)
$w = New-Object System.IO.StreamWriter($Saida, $false, (New-Object System.Text.UTF8Encoding($false)))
foreach ($p in Get-Content -LiteralPath $Lista) {
    if (-not $p) { continue }
    try { $d = Import-PowerShellDataFile -LiteralPath $p; $w.WriteLine((@{ caminho = $p; dados = $d } | ConvertTo-Json -Depth 12 -Compress)) } catch { $w.WriteLine((@{ caminho = $p; erro = $_.Exception.Message } | ConvertTo-Json -Compress)) }
}
$w.Close()
