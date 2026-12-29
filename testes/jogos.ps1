param([string]$Saida, [switch]$Janela)
$ErrorActionPreference = 'SilentlyContinue'
$ProgressPreference = 'SilentlyContinue'
$o = [ordered]@{}
if (-not $Janela) {
    $s = [ordered]@{}
    foreach ($n in 'XblAuthManager', 'XblGameSave', 'XboxNetApiSvc', 'XboxGipSvc', 'GameInputSvc', 'GameInputRedistService', 'hidserv', 'Audiosrv') {
        $x = Get-CimInstance Win32_Service -Filter "Name='$n'"
        if (-not $x) { $s[$n] = 'nao existe'; continue }
        if ($x.State -ne 'Running') { sc.exe start $n | Out-Null; Start-Sleep 4 }
        $y = Get-CimInstance Win32_Service -Filter "Name='$n'"
        $s[$n] = "$($x.StartMode)/$($x.State) -> $($y.State) ($($y.ExitCode))"
        if ($x.State -ne 'Running') { sc.exe stop $n | Out-Null }
    }
    $o.servicos = $s
    $a = [ordered]@{}
    foreach ($n in 'Microsoft.XboxGamingOverlay', 'Microsoft.XboxGameOverlay', 'Microsoft.GamingApp', 'Microsoft.XboxApp', 'Microsoft.XboxIdentityProvider', 'Microsoft.Xbox.TCUI', 'Microsoft.XboxSpeechToTextOverlay', 'Microsoft.WindowsStore', 'Microsoft.VCLibs.140.00') {
        $a[$n] = [bool](Get-AppxPackage -AllUsers $n)
    }
    $o.aplicativos = $a
}
else {
    Get-Process msedge, WinStore.App | Stop-Process -Force
    $c = (& "$env:SystemRoot\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:exe /out:C:\lab\animacao.exe C:\trat\bin\quadros_d3d11.cs 2>&1 | Out-String).Trim()
    $p = Start-Process C:\lab\animacao.exe '1' -PassThru -RedirectStandardOutput C:\lab\animacao.txt
    $null = $p.Handle
    Start-Sleep 25
    $f = [IO.File]::Open('C:\lab\animacao.txt', 'Open', 'Read', 'ReadWrite'); $t = (New-Object IO.StreamReader($f)).ReadToEnd(); $f.Close()
    $o.direct3d11 = [ordered]@{ compilador = $c; vivo = -not $p.HasExited; saida = @($t -split "`r?`n" | Where-Object { $_ }) }
    $p | Stop-Process -Force
    Remove-Item C:\lab\dx.txt
    $d = Start-Process dxdiag.exe '/dontskip /whql:off /t C:\lab\dx.txt' -PassThru
    $k = 0; while (-not (Test-Path C:\lab\dx.txt) -and $k -lt 60) { Start-Sleep 2; $k++ }
    Start-Sleep 3; $d | Stop-Process -Force
    $o.dxdiag = @(Get-Content C:\lab\dx.txt | Where-Object { $_ -match 'DirectX Version|Feature Levels|DDI Version|DirectDraw Acceleration|Direct3D Acceleration|No problems found|Problem|DirectX Database' } | ForEach-Object { $_.Trim() } | Select-Object -Unique -First 20)
    Add-Type -Namespace L -Name X -MemberDefinition '[DllImport("xinput1_4.dll")] public static extern int XInputGetState(int i, byte[] b);'
    $o.xinput = try { $r = [L.X]::XInputGetState(0, (New-Object byte[] 16)); if ($r -eq 1167) { 'responde (nenhum controle ligado)' } else { "responde ($r)" } } catch { "falhou: $($_.Exception.Message)" }
    Get-Process GameBar, GameBarFTServer | Stop-Process -Force
    Start-Process explorer.exe 'ms-gamebar:'
    $k = 0; while (-not (Get-Process GameBar) -and $k -lt 25) { Start-Sleep 1; $k++ }
    $o.barra_de_jogos = if (Get-Process GameBar) { "abre em $k s" } else { 'nao abre em 25 s' }
    Get-Process GameBar, GameBarFTServer | Stop-Process -Force
    foreach ($u in 'gaming-gamemode', 'gaming-gamebar') {
        Get-Process SystemSettings | Stop-Process -Force; Start-Sleep 1
        Start-Process "ms-settings:$u"
        $k = 0; while (-not (Get-Process SystemSettings) -and $k -lt 25) { Start-Sleep 1; $k++ }
        $o["pagina_$u"] = if (Get-Process SystemSettings) { "abre em $k s" } else { 'nao abre em 25 s' }
    }
    Start-Sleep 5
    $g = [ordered]@{}
    foreach ($x in @('HKCU:\Software\Microsoft\GameBar', 'AutoGameModeEnabled'), @('HKCU:\Software\Microsoft\GameBar', 'AllowAutoGameMode'), @('HKCU:\System\GameConfigStore', 'GameDVR_Enabled'), @('HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR', 'AppCaptureEnabled'), @('HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR', 'AllowGameDVR'), @('HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers', 'HwSchMode'), @('HKCU:\Software\Microsoft\DirectX\UserGpuPreferences', 'DirectXUserGlobalSettings')) {
        $v = (Get-ItemProperty $x[0]).($x[1]); $g[$x[1]] = if ($null -eq $v) { 'ausente' } else { "$v" }
    }
    $o.valores = $g
}
[IO.File]::WriteAllText($Saida, ($o | ConvertTo-Json -Depth 5 -Compress), [Text.UTF8Encoding]::new($false))
