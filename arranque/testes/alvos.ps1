param([string]$Saida, [string]$Processos = 'Arranque')
$ErrorActionPreference = 'SilentlyContinue'
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
if ($Processos -match 'explorer') {
    try { [Windows.Automation.ClientSettings]::RegisterClientSideProviderAssembly([Reflection.AssemblyName]'UIAutomationClientSideProviders, Version=4.0.0.0, Culture=neutral, PublicKeyToken=31bf3856ad364e35') } catch { }
}
$raiz = [Windows.Automation.AutomationElement]::RootElement
$lista = New-Object System.Collections.ArrayList
$pids = @(Get-Process -Name ($Processos -split ',') | ForEach-Object Id)
function Anotar($e, $origem) {
    $c = $e.Current
    $r = $c.BoundingRectangle
    if ($r.IsEmpty -or [double]::IsInfinity($r.X)) { return }
    $marcado = ''
    $p = $null
    if ($e.TryGetCurrentPattern([Windows.Automation.SelectionItemPattern]::Pattern, [ref]$p)) { $marcado = $p.Current.IsSelected }
    elseif ($e.TryGetCurrentPattern([Windows.Automation.TogglePattern]::Pattern, [ref]$p)) { $marcado = "$($p.Current.ToggleState)" }
    [void]$lista.Add([ordered]@{ origem = $origem; nome = $c.Name; tipo = ($c.ControlType.ProgrammaticName -replace 'ControlType\.', ''); classe = $c.ClassName; x = [int]$r.X; y = [int]$r.Y; w = [int]$r.Width; h = [int]$r.Height; ativo = $c.IsEnabled; fora = $c.IsOffscreen; marcado = "$marcado" })
}
foreach ($j in $raiz.FindAll('Children', [Windows.Automation.Condition]::TrueCondition)) {
    if ($pids -notcontains $j.Current.ProcessId) { continue }
    Anotar $j 'janela'
    foreach ($e in $j.FindAll('Descendants', [Windows.Automation.Condition]::TrueCondition)) { Anotar $e $j.Current.Name }
}
[IO.File]::WriteAllText($Saida, (ConvertTo-Json @($lista.ToArray()) -Compress -Depth 4), (New-Object Text.UTF8Encoding $false))
