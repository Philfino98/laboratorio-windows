param([string]$Saida)
$ErrorActionPreference = 'SilentlyContinue'
$o = [ordered]@{}
foreach ($p in @(Get-AppxPackage | Where-Object { -not $_.IsFramework })) { $o[$p.Name] = "$($p.Version)" }
$v = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
$m = Get-MpComputerStatus
$r = [ordered]@{ apps = $o; versao = "$($v.DisplayVersion) $($v.CurrentBuild).$($v.UBR)"; vacina = "$($m.AntivirusSignatureVersion) $(([datetime]$m.AntivirusSignatureLastUpdated).ToString('s'))"; hotfix = @(Get-HotFix | ForEach-Object { "$($_.HotFixID)" }) }
[IO.File]::WriteAllText($Saida, ($r | ConvertTo-Json -Depth 4 -Compress), (New-Object Text.UTF8Encoding $false))
