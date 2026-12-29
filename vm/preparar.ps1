$ErrorActionPreference = 'Continue'
New-Item -ItemType Directory -Force C:\lab | Out-Null
Start-Transcript C:\lab\preparar.log | Out-Null
$so = if ([Environment]::OSVersion.Version.Build -ge 22000) { 'w11' } else { 'w10' }
$v = Get-PSDrive -PSProvider FileSystem | Where-Object { Test-Path ($_.Root + 'guest-agent') } | Select-Object -First 1
$inf = Join-Path $v.Root "vioserial\$so\amd64\vioser.inf"
$cat = Join-Path $v.Root "vioserial\$so\amd64\vioser.cat"
$cert = (Get-AuthenticodeSignature $cat).SignerCertificate
if ($cert) { [IO.File]::WriteAllBytes('C:\lab\v.cer', $cert.Export('Cert')); certutil -f -addstore TrustedPublisher C:\lab\v.cer }
pnputil /add-driver $inf /install
$msi = Join-Path $v.Root 'guest-agent\qemu-ga-x86_64.msi'
$p = Start-Process msiexec.exe -ArgumentList "/i `"$msi`" /qn /norestart /l*v C:\lab\qga.log" -Wait -PassThru
"msi: $($p.ExitCode)"
$ate = (Get-Date).ToUniversalTime().AddDays(35).ToString('yyyy-MM-ddTHH:mm:ssZ'); $ini = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
$k = 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'
if (-not (Test-Path $k)) { New-Item $k -Force | Out-Null }
foreach ($n in 'PauseUpdatesExpiryTime', 'PauseFeatureUpdatesEndTime', 'PauseQualityUpdatesEndTime') { Set-ItemProperty $k $n $ate }
foreach ($n in 'PauseUpdatesStartTime', 'PauseFeatureUpdatesStartTime', 'PauseQualityUpdatesStartTime') { Set-ItemProperty $k $n $ini }
powercfg /change monitor-timeout-ac 0
powercfg /change standby-timeout-ac 0
Start-Service QEMU-GA -ErrorAction Continue
Get-Service QEMU-GA | Format-List | Out-String
'pronto' | Set-Content C:\lab\pronto.txt
Stop-Transcript | Out-Null
