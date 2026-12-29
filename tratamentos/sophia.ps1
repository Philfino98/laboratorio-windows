$p = (Get-ChildItem C:\trat\projetos\sophia -Recurse -Filter Sophia.ps1 | Select-Object -First 1).DirectoryName
Get-ChildItem $p -Recurse | Unblock-File
$bom = [Text.UTF8Encoding]::new($true)
$menu = @'
function Global:Show-Menu
{
	param([array]$Menu, [int]$Default, [switch]$AddSkip)
	if ($AddSkip) { return [WinAPI.GetStrings]::GetString(16956) }
	return $Menu[0]
}
'@
[IO.File]::WriteAllText("$p\Module\Private\Show-Menu.ps1", $menu, $bom)
$m = "$p\Module\Sophia.psm1"
$t = [IO.File]::ReadAllText($m)
$n = ([regex]::Matches($t, [regex]::Escape('$Form.ShowDialog() | Out-Null'))).Count
$t = $t.Replace('$Form.ShowDialog() | Out-Null', '$Form.Add_ContentRendered({$Form.DialogResult = $true}); $Form.ShowDialog() | Out-Null')
[IO.File]::WriteAllText($m, $t, $bom)
"janelas aceitas com a selecao padrao: $n"
Set-Location $p
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Sophia.ps1
"Sophia terminou com $LASTEXITCODE"
Get-ChildItem $p -Filter *.txt | ForEach-Object { $_.FullName; Get-Content $_.FullName -Tail 60 }
