param([string]$Saida, [string[]]$Titulo = @('Só Jogos', '1 - Aplicar', '2 - Desfazer'))
$ErrorActionPreference = 'SilentlyContinue'
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
$raiz = [Windows.Automation.AutomationElement]::RootElement
$lista = New-Object System.Collections.ArrayList
function Anotar($e, $origem) {
    $r = $e.Current.BoundingRectangle
    $texto = ''
    if ($e.Current.ControlType.ProgrammaticName -match 'Document|Edit') { $p = $null; if ($e.TryGetCurrentPattern([Windows.Automation.TextPattern]::Pattern, [ref]$p)) { $texto = $p.DocumentRange.GetText(-1); if ($texto.Length -gt 1500) { $texto = $texto.Substring($texto.Length - 1500) } } }
    [void]$lista.Add([ordered]@{ origem = $origem; nome = $e.Current.Name; tipo = ($e.Current.ControlType.ProgrammaticName -replace 'ControlType\.', ''); x = [int]$r.X; y = [int]$r.Y; w = [int]$r.Width; h = [int]$r.Height; ativo = $e.Current.IsEnabled; fora = $e.Current.IsOffscreen; texto = $texto })
}
foreach ($j in $raiz.FindAll('Children', [Windows.Automation.Condition]::TrueCondition)) {
    if ($Titulo -notcontains $j.Current.Name -and $j.Current.ClassName -ne '#32770') { continue }
    Anotar $j 'janela'
    foreach ($e in $j.FindAll('Descendants', [Windows.Automation.Condition]::TrueCondition)) { Anotar $e $j.Current.Name }
}
[IO.File]::WriteAllText($Saida, (ConvertTo-Json @($lista.ToArray()) -Compress -Depth 4), (New-Object Text.UTF8Encoding $false))
