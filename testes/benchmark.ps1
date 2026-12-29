$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
$L = 'C:\lab\bench'
$R = [ordered]@{}
New-Item -ItemType Directory -Force $L | Out-Null
Start-Transcript "$L\registro.log" | Out-Null
function Salvar { [IO.File]::WriteAllText("$L\benchmark.json", ($R | ConvertTo-Json -Depth 12), (New-Object Text.UTF8Encoding($false))) }
function Passo($nome, [scriptblock]$b) {
    "==== $nome"
    $t = Get-Date
    try { $v = & $b; $R[$nome] = [ordered]@{ ok = $true; s = [math]::Round(((Get-Date) - $t).TotalSeconds, 1); resultado = $v } }
    catch { "FALHA: $_"; $R[$nome] = [ordered]@{ ok = $false; s = [math]::Round(((Get-Date) - $t).TotalSeconds, 1); resultado = "$_" } }
    Salvar
}
function Baixar($u, $d) {
    & curl.exe -sSfL --retry 4 -A 'Mozilla/5.0' -o $d $u
    if ($LASTEXITCODE) { throw "curl $LASTEXITCODE $u" }
    $a = Get-AuthenticodeSignature $d
    [ordered]@{ url = $u; bytes = (Get-Item $d).Length; sha256 = (Get-FileHash $d -Algorithm SHA256).Hash; assinatura = "$($a.Status)"; assinante = "$($a.SignerCertificate.Subject)" }
}
function Texto($f, $n = 0) {
    if (-not (Test-Path $f)) { return @() }
    $c = [IO.File]::Open($f, 'Open', 'Read', 'ReadWrite'); $sr = New-Object IO.StreamReader($c)
    $l = @($sr.ReadToEnd().TrimEnd() -split "`r?`n"); $sr.Close()
    if ($n -and $l.Count -gt $n) { $l = $l[($l.Count - $n)..($l.Count - 1)] }
    $l | Where-Object { $_ -ne '' }
}
function Rodar($exe, $arg, $limite) {
    $p = Start-Process $exe $arg -PassThru -RedirectStandardOutput "$L\sai.txt" -RedirectStandardError "$L\err.txt" -WindowStyle Hidden
    $null = $p.Handle
    if (-not $p.WaitForExit($limite * 1000)) { $p.Kill(); throw "passou de $limite s" }
    [ordered]@{ codigo = $p.ExitCode; saida = @(Texto "$L\sai.txt" 60); erro = @(Texto "$L\err.txt" 15) }
}

Passo 'phoronix_baixar' {
    @(
        Baixar 'https://github.com/phoronix-test-suite/phoronix-test-suite/archive/30d8c85fe95db91ac830f4cfebf80e1716983578.zip' "$L\pts.zip"
        Baixar 'https://cygwin.com/setup-x86_64.exe' "$L\cygwin.exe"
        try { Baixar 'https://windows.php.net/downloads/releases/archives/php-8.2.1-Win32-vs16-x64.zip' "$L\php.zip" } catch { Baixar 'https://www.phoronix-test-suite.com/benchmark-files/php-8.2.1-Win32-vs16-x64.zip' "$L\php.zip" }
        Baixar 'https://aka.ms/vc14/vc_redist.x64.exe' "$L\vc.exe"
    )
}
Passo 'phoronix_instalar' {
    $a = (Start-Process "$L\vc.exe" '/install /quiet /norestart' -Wait -PassThru).ExitCode
    Expand-Archive "$L\pts.zip" "$L\pts" -Force
    Expand-Archive "$L\php.zip" 'C:\PHP' -Force
    & curl.exe -sSfL -o C:\PHP\cacert.pem https://curl.se/ca/cacert.pem
    $ini = [IO.File]::ReadAllText('C:\PHP\php.ini-production') + "`r`nextension_dir = `"C:\PHP\ext`"`r`n" + (('openssl', 'curl', 'zip', 'gd', 'bz2', 'sqlite3', 'sockets', 'mbstring' | ForEach-Object { if (Test-Path "C:\PHP\ext\php_$_.dll") { "extension=$_" } }) -join "`r`n") + "`r`nopenssl.cafile = `"C:\PHP\cacert.pem`"`r`ncurl.cainfo = `"C:\PHP\cacert.pem`"`r`nmemory_limit = 1G`r`n"
    [IO.File]::WriteAllText('C:\PHP\php.ini', $ini, (New-Object Text.UTF8Encoding($false)))
    $p = Start-Process "$L\cygwin.exe" "-q -W -n -N -d -l $L\cyg -s https://cygwin.osuosl.org/ -P unzip,wget,psmisc,procps-ng,bc,which,p7zip" -PassThru
    $null = $p.Handle
    if (-not $p.WaitForExit(900000)) { throw 'Cygwin passou de 900 s' }
    [ordered]@{ vc = $a; cygwin = $p.ExitCode; tem = @('bash.exe', 'unzip.exe', 'which.exe', '7z' | ForEach-Object { "${_}: $(Test-Path "C:\cygwin64\bin\$_")" }); mb = [math]::Round(((Get-ChildItem C:\cygwin64, C:\PHP, "$L\pts" -Recurse -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum) / 1MB) }
}
$pasta = (Get-ChildItem "$L\pts" -Directory -ErrorAction SilentlyContinue | Select-Object -First 1).FullName
$env:PHP_BIN = 'C:\PHP\php.exe'; $env:PTS_DIR = "$pasta\"; $env:PTS_MODE = 'CLIENT'; $env:PTS_SILENT_MODE = '0'
$env:SKIP_EXTERNAL_DEPENDENCIES = '1'; $env:FORCE_TIMES_TO_RUN = '3'
$env:TEST_RESULTS_NAME = 'laboratorio'; $env:TEST_RESULTS_IDENTIFIER = 'windows-original'; $env:TEST_RESULTS_DESCRIPTION = 'laboratorio'
$env:PRESET_OPTIONS = 'pts/y-cruncher.pi-length=500m'
$casa = "$env:USERPROFILE\.phoronix-test-suite"
Passo 'phoronix_configurar' {
    New-Item -ItemType Directory -Force $casa | Out-Null
    $x = [IO.File]::ReadAllText("$pasta\pts-core\static\user-config-defaults.xml")
    foreach ($t in 'AnonymousUsageReporting', 'AllowResultUploadsToOpenBenchmarking', 'UploadResults', 'PromptForTestIdentifier', 'PromptForTestDescription', 'PromptSaveName', 'RunAllTestCombinations', 'DynamicRunCount') { $x = $x -replace "<$t>TRUE</$t>", "<$t>FALSE</$t>" }
    $x = $x -replace '<Configured>FALSE</Configured>', '<Configured>TRUE</Configured>' -replace 'toggle_screensaver, perf_tips, ob_auto_compare, load_dynamic_result_viewer', ''
    [IO.File]::WriteAllText("$casa\user-config.xml", $x, (New-Object Text.UTF8Encoding($false)))
    foreach ($d in 'openbenchmarking.org', 'test-profiles', 'test-suites') { New-Item -ItemType Directory -Force "$casa\$d" | Out-Null; Copy-Item "$pasta\ob-cache\$d\*" "$casa\$d" -Recurse -Force }
    New-Item -ItemType Directory -Force "$casa\download-cache" | Out-Null
    $r = Rodar 'C:\PHP\php.exe' "`"$pasta\pts-core\phoronix-test-suite.php`" system-info" 300
    $r.pasta = @(Get-ChildItem $casa | ForEach-Object Name)
    $r
}
Passo 'phoronix_rede' { Rodar 'C:\PHP\php.exe' '-r "foreach ([''https://openbenchmarking.org/PTS'', ''http://openbenchmarking.org/PTS'', ''https://www.7-zip.org/''] as $u) { $c = @file_get_contents($u); echo $u, '' '', $c === false ? ''FALHA '' . json_encode(error_get_last()) : strlen($c), PHP_EOL; }"' 120 }
Passo 'phoronix_pacotes' {
    @(
        Baixar 'https://github.com/ip7z/7zip/releases/download/25.00/7z2500-extra.7z' "$casa\download-cache\7z2500-extra.7z"
        Baixar 'https://github.com/Mysticial/y-cruncher/releases/download/v0.8.5.9543/y-cruncher.v0.8.5.9543.zip' "$casa\download-cache\y-cruncher-v0.8.5.9543.zip"
    )
}
foreach ($teste in 'pts/compress-7zip-1.12.0', 'pts/y-cruncher-1.5.0') {
    Passo ('phoronix_' + ($teste -replace '.*/|-[\d.]+$')) { Rodar 'C:\PHP\php.exe' "`"$pasta\pts-core\phoronix-test-suite.php`" batch-benchmark $teste" 1200 }
}
Passo 'phoronix_resultado' {
    $f = Get-ChildItem "$casa\test-results" -Recurse -Filter composite.xml | Select-Object -First 1
    if (-not $f) { throw 'nenhum resultado gravado' }
    Copy-Item $f.FullName "$L\composite.xml"
    $x = [xml][IO.File]::ReadAllText($f.FullName)
    @($x.PhoronixTestSuite.Result | ForEach-Object { [ordered]@{ teste = "$($_.Identifier)"; titulo = "$($_.Title)"; opcao = "$($_.Description)"; unidade = "$($_.Scale)"; valor = "$($_.Data.Entry.Value)"; bruto = "$($_.Data.Entry.RawString)" } })
}
Passo 'wpt_baixar' { Baixar 'https://go.microsoft.com/fwlink/?linkid=2337875' "$L\adksetup.exe" }
Passo 'wpt_instalar' {
    $p = Start-Process "$L\adksetup.exe" '/quiet /norestart /ceip off /features OptionId.WindowsPerformanceToolkit' -PassThru
    $null = $p.Handle
    if (-not $p.WaitForExit(900000)) { throw 'instalador do ADK passou de 900 s' }
    $d = "${env:ProgramFiles(x86)}\Windows Kits\10\Windows Performance Toolkit"
    [ordered]@{ codigo = $p.ExitCode; arquivos = @(Get-ChildItem $d -Filter *.exe -ErrorAction SilentlyContinue | ForEach-Object { "$($_.Name) $($_.VersionInfo.ProductVersion)" }); mb = [math]::Round((Get-ChildItem $d -Recurse -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum / 1MB, 1) }
}
Passo 'wpr_wpt' {
    $carga = Start-Process powershell.exe '-NoProfile -Command "$t=Get-Date; while(((Get-Date)-$t).TotalSeconds -lt 40){ $x=1..20000 | ForEach-Object { $_ * 2 } }"' -PassThru -WindowStyle Hidden
    $s = (& powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\trat\local\medicao\rastro.ps1 -Segundos 20 -Perfis 'GeneralProfile,CPU' -Saida "$L\rastro.etl" 2>&1 | Out-String -Width 200)
    $t = "$L\rastro.dpcisr.txt"
    [ordered]@{ mb = [math]::Round((Get-Item "$L\rastro.etl" -ErrorAction SilentlyContinue).Length / 1MB, 1); texto = $s; relatorio_linhas = @(Texto $t).Count; relatorio = @(Texto $t | Select-Object -First 90) }
}
'fim' | Set-Content "$L\fim.txt"
Salvar
Stop-Transcript | Out-Null
