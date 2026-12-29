$ErrorActionPreference = 'Continue'
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding $false
$w = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\winget.exe'
"antes: $(& $w --version 2>&1)"
& $w upgrade --id Microsoft.AppInstaller --source winget --accept-package-agreements --accept-source-agreements --silent 2>&1 | Out-String | ForEach-Object { ($_ -replace '\s+', ' ').Trim() }
$fim = (Get-Date).AddSeconds(90)
while ((Get-Date) -lt $fim) { Start-Sleep 5; $v = & $w --version 2>&1 | Out-String; if ($v -match 'v1\.(\d+)' -and [int]$Matches[1] -gt 10) { break } }
"depois: $v"
$lista = @(
    @('MicrosoftWindows.Client.WebExperience', '9MSSGKG348SP'),
    @('MSTeams', 'XP8BT8DW290MPQ'),
    @('Microsoft.OutlookForWindows', '9NRX63209R7B'),
    @('Microsoft.MicrosoftOfficeHub', '9WZDNCRD29V9'),
    @('Microsoft.Copilot', 'XP9CXNGPPJ97XX'),
    @('Microsoft.YourPhone', '9NMPJ99VJBWV'),
    @('Microsoft.BingNews', '9WZDNCRFHVFW'),
    @('Microsoft.BingWeather', '9WZDNCRFJ3Q2'),
    @('Microsoft.BingSearch', '9NZBF4GT040C'),
    @('Microsoft.MicrosoftSolitaireCollection', '9WZDNCRFHWD2'),
    @('Clipchamp.Clipchamp', '9P1J8S7CCWWT'),
    @('Microsoft.GetHelp', '9PKDZBMV1H3T'),
    @('Microsoft.WindowsFeedbackHub', '9NBLGGH4R32N'),
    @('Microsoft.Todos', '9NBLGGH5R558'),
    @('Microsoft.PowerAutomateDesktop', '9NFTCH6J7FHV'),
    @('Microsoft.Windows.DevHome', '9N8MHTPHNGVV'),
    @('MicrosoftCorporationII.QuickAssist', '9P7BP5VNWKX5'),
    @('MicrosoftCorporationII.MicrosoftFamily', '9PDJDJS743XF'),
    @('Microsoft.Microsoft3DViewer', '9NBLGGH42THS'),
    @('Microsoft.WindowsSoundRecorder', '9WZDNCRFHWKN'),
    @('Microsoft.MicrosoftStickyNotes', '9NBLGGH4QGHW'),
    @('Microsoft.WindowsAlarms', '9WZDNCRFJ3PR'),
    @('Microsoft.WindowsCamera', '9WZDNCRFJBBG'),
    @('Microsoft.ZuneMusic', '9WZDNCRFJ3PT')
)
foreach ($i in $lista) {
    $o = & $w show --id $i[1] --source msstore --accept-source-agreements 2>&1 | Out-String
    $c = $LASTEXITCODE
    $n = @($o -split "`n" | Where-Object { $_ -match '^\s*Found |^\s*Encontrado ' })
    "ID | $($i[0]) | $($i[1]) | codigo $c | $((@($n) -join ' ').Trim())"
}
foreach ($t in 'Solitaire', 'Microsoft Solitaire Collection', 'Microsoft Casual Games', 'Paciencia') {
    "BUSCA | $t"
    & $w search $t --source msstore --accept-source-agreements 2>&1 | Out-String | ForEach-Object { $_ -split "`n" | Where-Object { $_ -match 'olitaire|asual|aci' } | Select-Object -First 12 }
}
