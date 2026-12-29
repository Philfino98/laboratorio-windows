BeforeDiscovery {
    $raiz = Split-Path $PSScriptRoot
    $scripts = @(Get-ChildItem $raiz -Recurse -Include *.ps1, *.psm1 | Where-Object { $_.FullName -notmatch '[\\/]\.git[\\/]' } | ForEach-Object { @{ Nome = $_.FullName.Substring($raiz.Length + 1); Caminho = $_.FullName } })
}

Describe 'Script <Nome>' -ForEach $scripts {
    BeforeAll {
        $erros = $null
        $arvore = [Management.Automation.Language.Parser]::ParseFile($Caminho, [ref]$null, [ref]$erros)
        $funcoes = @($arvore.FindAll({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] }, $true))
    }
    It 'compila' { $erros | Should -BeNullOrEmpty }
    It 'não encadeia ConvertFrom-Json, que no PowerShell 5.1 passa a lista inteira de uma vez' { [IO.File]::ReadAllText($Caminho) | Should -Not -Match ('ConvertFrom-' + 'Json\s*\|') }
    It 'não tem função com nome de apelido do PowerShell' {
        $funcoes | Where-Object { Get-Alias $_.Name -ErrorAction SilentlyContinue } | ForEach-Object { $_.Name } | Should -BeNullOrEmpty
    }
}
