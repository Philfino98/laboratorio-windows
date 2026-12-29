param([Parameter(Mandatory)][ValidateSet('destaques', 'icone', 'ambos', 'webview')][string]$Qual)
$ErrorActionPreference = 'Stop'
function Aplicar($k, $n, $v) {
    & reg.exe add $k /v $n /t REG_DWORD /d $v /f | Out-Null
    if ($LASTEXITCODE) { throw "reg add recusou $k $n" }
    $lido = (& reg.exe query $k /v $n | Out-String)
    if ($lido -notmatch "0x$('{0:x}' -f $v)\s*$") { throw "$k $n ficou diferente: $lido" }
    "$k : $n = $v"
}
if ($Qual -eq 'webview') { Aplicar 'HKLM\SYSTEM\CurrentControlSet\Control\FeatureManagement\Overrides\8\1694661260' EnabledState 1; return }
if ($Qual -ne 'icone') { Aplicar 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search' EnableDynamicContentInWSB 0 }
if ($Qual -ne 'destaques') { Aplicar 'HKCU\Software\Microsoft\Windows\CurrentVersion\Search' SearchboxTaskbarMode 1 }
