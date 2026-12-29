BeforeDiscovery {
    Import-Module (Join-Path $PSScriptRoot 'Otimizacoes.psm1') -Force
    $todos = Get-Biblioteca
    $comComando = @($todos | Where-Object { (Get-Campo $_ 'aplicar').Count -and $_.cls -ne 'E' } | ForEach-Object { @{ Id = $_.id; Nome = $_.nome; Ajuste = $_ } })
    $naoRecomendadas = @($todos | Where-Object { $_.cls -eq 'E' } | ForEach-Object { @{ Id = $_.id; Ajuste = $_ } })
    $emPerfil = @($todos | Where-Object { $_.perf } | ForEach-Object { @{ Id = $_.id; Ajuste = $_ } })
    $ehWindows = $PSVersionTable.PSEdition -eq 'Desktop' -or $IsWindows
}

BeforeAll {
    Import-Module (Join-Path $PSScriptRoot 'Otimizacoes.psm1') -Force
    $todos = Get-Biblioteca
}

Describe 'Biblioteca' {
    It 'não repete identificadores' { ($todos.id | Group-Object | Where-Object Count -gt 1) | Should -BeNullOrEmpty }
    It 'só usa as cinco classes' { $todos.cls | Sort-Object -Unique | Should -BeIn 'A', 'B', 'C', 'D', 'E' }
    It 'tem objetivo, ganho e risco em tudo' { $todos | Where-Object { -not $_.obj -or -not $_.ganho -or -not $_.risco } | Should -BeNullOrEmpty }
    It 'monta perfis crescentes: Equilibrado dentro de Desempenho dentro de Extremo' {
        foreach ($x in $todos) {
            if ($x.perf -match 'E') { $x.perf | Should -Match 'D' }
            if ($x.perf -match 'D') { $x.perf | Should -Match 'X' }
        }
    }
    It 'não põe nada não recomendado em perfil' { $todos | Where-Object { $_.cls -eq 'E' -and $_.perf } | Should -BeNullOrEmpty }
}

Describe 'Entrada <Id>' -ForEach $comComando {
    It 'tem como desfazer' { ((Get-Campo $Ajuste 'desfazer').Count + (Get-Campo $Ajuste 'ps_undo').Count + (Get-Campo $Ajuste 'manual_undo').Count) | Should -BeGreaterThan 0 }
    It 'tem como verificar' { ((Get-Campo $Ajuste 'verificar').Count + (Get-Campo $Ajuste 'ps_ver').Count + (Get-Campo $Ajuste 'manual_ver').Count) | Should -BeGreaterThan 0 }
    It 'não mexe em proteção do Windows' {
        foreach ($c in (Get-Campo $Ajuste 'aplicar') + (Get-Campo $Ajuste 'ps')) { (Test-ComandoSeguro $c).Seguro | Should -BeTrue -Because $c }
    }
    It 'tem blocos de PowerShell que compilam' {
        foreach ($campo in 'ps', 'ps_ver') {
            $texto = (Get-Campo $Ajuste $campo) -join "`n"
            if ($texto) { $erros = $null; [Management.Automation.Language.Parser]::ParseInput($texto, [ref]$null, [ref]$erros) | Out-Null; $erros | Should -BeNullOrEmpty }
        }
    }
}

Describe 'Travas de segurança' {
    It 'recusa <Comando>' -ForEach @(
        @{ Comando = 'sc config "WinDefend" start= disabled' }
        @{ Comando = 'reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows Defender" /v "DisableAntiSpyware" /t REG_DWORD /d 1 /f' }
        @{ Comando = 'Set-MpPreference -DisableRealtimeMonitoring $true' }
        @{ Comando = 'netsh advfirewall set allprofiles state off' }
        @{ Comando = 'sc config "wuauserv" start= disabled' }
        @{ Comando = 'reg add "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" /v "EnableLUA" /t REG_DWORD /d 0 /f' }
        @{ Comando = 'bcdedit /set testsigning on' }
        @{ Comando = 'reg add "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management" /v "FeatureSettingsOverride" /t REG_DWORD /d 3 /f' }
        @{ Comando = 'sc config "RpcSs" start= disabled' }
    ) { (Test-ComandoSeguro $Comando).Seguro | Should -BeFalse }

    It 'aceita <Comando>' -ForEach @(
        @{ Comando = 'sc config "MapsBroker" start= demand' }
        @{ Comando = 'reg add "HKCU\System\GameConfigStore" /v "GameDVR_Enabled" /t REG_DWORD /d 0 /f' }
        @{ Comando = 'powercfg /hibernate off' }
    ) { (Test-ComandoSeguro $Comando).Seguro | Should -BeTrue }

    It 'recusa a não recomendada <Id>' -ForEach $naoRecomendadas {
        Mock -ModuleName Otimizacoes Invoke-Externo { throw 'não podia executar' }
        { Set-Ajuste -Ajuste $Ajuste -PastaEstado $TestDrive -Confirmar } | Should -Throw '*não recomendadas*'
        Should -Invoke -ModuleName Otimizacoes Invoke-Externo -Times 0 -Exactly
    }

    It 'recusa uma biblioteca adulterada' {
        Mock -ModuleName Otimizacoes Invoke-Externo { throw 'não podia executar' }
        $falso = [pscustomobject]@{ id = 'XXX-01'; cls = 'A'; aplicar = @('sc config "WinDefend" start= disabled') }
        { Set-Ajuste -Ajuste $falso -PastaEstado $TestDrive -Confirmar } | Should -Throw '*Defender*'
        Should -Invoke -ModuleName Otimizacoes Invoke-Externo -Times 0 -Exactly
    }
}

Describe 'Aplicar e desfazer com operações simuladas' {
    BeforeEach {
        $script:fita = New-Object System.Collections.Generic.List[string]
        $exemplo = [pscustomobject]@{
            id = 'TST-01'; cls = 'A'
            aplicar = @('reg add "HKCU\Software\Lab" /v "Um" /t REG_DWORD /d 1 /f', 'reg add "HKCU\Software\Lab" /v "Dois" /t REG_DWORD /d 5 /f', 'sc config "Spooler" start= demand')
            desfazer = @('reg delete "HKCU\Software\Lab" /v "Um" /f')
        }
        $pasta = Join-Path $TestDrive ([guid]::NewGuid())
        Mock -ModuleName Otimizacoes Get-EstadoItem {
            if ($Item.Valor -eq 'Um') { [pscustomobject]@{ Existe = $false; Dado = $null; TipoValor = $null } }
            elseif ($Item.Valor -eq 'Dois') { [pscustomobject]@{ Existe = $true; Dado = 20; TipoValor = 'DWord' } }
            else { [pscustomobject]@{ Existe = $true; Dado = 'auto'; TipoValor = '' } }
        }
    }

    It 'sem confirmar, só mostra o que faria' {
        Mock -ModuleName Otimizacoes Invoke-Externo { throw 'não podia executar' }
        $r = Set-Ajuste -Ajuste $exemplo -PastaEstado $pasta
        $r.Aplicado | Should -BeFalse
        $r.Comandos.Count | Should -Be 3
        Test-Path $pasta | Should -BeFalse
        Should -Invoke -ModuleName Otimizacoes Invoke-Externo -Times 0 -Exactly
    }

    It 'guarda o estado antes do primeiro comando' {
        Mock -ModuleName Otimizacoes Invoke-Externo { if (-not (Get-ChildItem $script:pastaVista -Filter '*.json' -ErrorAction SilentlyContinue)) { throw 'executou sem guardar o estado' }; [pscustomobject]@{ Codigo = 0; Saida = '' } }
        $script:pastaVista = $pasta
        (Set-Ajuste -Ajuste $exemplo -PastaEstado $pasta -Confirmar).Aplicado | Should -BeTrue
        Should -Invoke -ModuleName Otimizacoes Invoke-Externo -Times 3 -Exactly
    }

    It 'volta ao valor que existia, e não a um padrão' {
        Mock -ModuleName Otimizacoes Invoke-Externo { [pscustomobject]@{ Codigo = 0; Saida = '' } }
        Set-Ajuste -Ajuste $exemplo -PastaEstado $pasta -Confirmar | Out-Null
        $v = Restore-Ajuste -Ajuste $exemplo -PastaEstado $pasta -Confirmar
        $v.Comandos | Should -Contain 'reg delete "HKCU\Software\Lab" /v "Um" /f'
        $v.Comandos | Should -Contain 'reg add "HKCU\Software\Lab" /v "Dois" /t REG_DWORD /d 20 /f'
        $v.Comandos | Should -Contain 'sc config "Spooler" start= auto'
        Get-ChildItem $pasta | Should -BeNullOrEmpty
    }

    It 'se um comando falha, restaura tudo e avisa' {
        Mock -ModuleName Otimizacoes Invoke-Externo { [pscustomobject]@{ Codigo = 0; Saida = '' } }
        Mock -ModuleName Otimizacoes Invoke-Externo { [pscustomobject]@{ Codigo = 5; Saida = 'Acesso negado' } } -ParameterFilter { $Linha -like '*"Dois"*/d 5*' }
        { Set-Ajuste -Ajuste $exemplo -PastaEstado $pasta -Confirmar } | Should -Throw '*restaurado*'
        Should -Invoke -ModuleName Otimizacoes Invoke-Externo -ParameterFilter { $Linha -eq 'reg add "HKCU\Software\Lab" /v "Dois" /t REG_DWORD /d 20 /f' } -Times 1 -Exactly
    }

    It 'escreve DWORD sem sinal, mesmo quando o Windows devolve negativo: <Entrada>' -ForEach @(@{ Entrada = -1; Saida = '4294967295' }, @{ Entrada = [int64]-1; Saida = '4294967295' }, @{ Entrada = 38; Saida = '38' }) {
        $i = ConvertFrom-Comando 'reg add "HKCU\Software\Lab" /v "X" /t REG_DWORD /d 1 /f'
        Get-ComandoVolta -Item $i -Estado ([pscustomobject]@{ Existe = $true; Dado = $Entrada; TipoValor = 'DWord' }) | Should -Be "reg add `"HKCU\Software\Lab`" /v `"X`" /t REG_DWORD /d $Saida /f"
    }

    It 'aplicar duas vezes não perde o estado original' {
        Mock -ModuleName Otimizacoes Invoke-Externo { [pscustomobject]@{ Codigo = 0; Saida = '' } }
        Set-Ajuste -Ajuste $exemplo -PastaEstado $pasta -Confirmar | Out-Null
        Mock -ModuleName Otimizacoes Get-EstadoItem { [pscustomobject]@{ Existe = $true; Dado = 5; TipoValor = 'DWord' } }
        Set-Ajuste -Ajuste $exemplo -PastaEstado $pasta -Confirmar | Out-Null
        (Restore-Ajuste -Ajuste $exemplo -PastaEstado $pasta).Comandos | Should -Contain 'reg delete "HKCU\Software\Lab" /v "Um" /f'
    }
}

Describe 'Registro de verdade, em uma chave descartável' -Skip:(-not $ehWindows) {
    BeforeAll {
        New-Item 'HKCU:\Software\LabPester' -Force | Out-Null
        New-ItemProperty 'HKCU:\Software\LabPester' -Name Dois -Value 20 -PropertyType DWord -Force | Out-Null
        New-ItemProperty 'HKCU:\Software\LabPester' -Name Texto -Value '%TEMP%\x' -PropertyType ExpandString -Force | Out-Null
        New-ItemProperty 'HKCU:\Software\LabPester' -Name Grande -Value ([uint32]4294967295) -PropertyType DWord -Force | Out-Null
        $real = [pscustomobject]@{
            id = 'TST-02'; cls = 'A'
            aplicar = @('reg add "HKCU\Software\LabPester" /v "Um" /t REG_DWORD /d 1 /f', 'reg add "HKCU\Software\LabPester" /v "Dois" /t REG_DWORD /d 5 /f', 'reg add "HKCU\Software\LabPester" /v "Texto" /t REG_SZ /d "novo" /f', 'reg add "HKCU\Software\LabPester" /v "Grande" /t REG_DWORD /d 10 /f')
            desfazer = @()
        }
        $pasta = Join-Path $TestDrive 'real'
    }
    AfterAll { Remove-Item 'HKCU:\Software\LabPester' -Recurse -Force -ErrorAction SilentlyContinue }

    It 'aplica os valores' {
        Set-Ajuste -Ajuste $real -PastaEstado $pasta -Confirmar | Out-Null
        $k = Get-Item 'HKCU:\Software\LabPester'
        $k.GetValue('Um') | Should -Be 1
        $k.GetValue('Dois') | Should -Be 5
        $k.GetValue('Texto') | Should -Be 'novo'
    }

    It 'restaura valor, tipo e ausência' {
        Restore-Ajuste -Ajuste $real -PastaEstado $pasta -Confirmar | Out-Null
        $k = Get-Item 'HKCU:\Software\LabPester'
        $k.GetValueNames() | Should -Not -Contain 'Um'
        $k.GetValue('Dois') | Should -Be 20
        $k.GetValueKind('Texto') | Should -Be 'ExpandString'
        $k.GetValue('Texto', $null, 'DoNotExpandEnvironmentNames') | Should -Be '%TEMP%\x'
        $k.GetValue('Grande') | Should -Be -1
    }
}
