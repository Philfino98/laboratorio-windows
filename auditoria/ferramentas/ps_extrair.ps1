param([string]$Lista, [string]$Saida, [int]$MaxLaco = 3000)
$ErrorActionPreference = 'Continue'
$A = [System.Management.Automation.Language.Ast].Assembly
$script:escritor = New-Object System.IO.StreamWriter($Saida, $false, (New-Object System.Text.UTF8Encoding($false)))
$script:funcoes = @{}
$script:toca = @{}
$script:arquivo = ''
$script:pilhaCond = New-Object System.Collections.ArrayList
$script:pilhaFunc = New-Object System.Collections.ArrayList
$script:linhaFixa = 0
$script:arquivoFixo = ''
$script:contador = 0
$script:profundidade = 0

$apelidos = @{ 'sp' = 'set-itemproperty'; 'rp' = 'remove-itemproperty'; 'ni' = 'new-item'; 'ri' = 'remove-item'; 'rm' = 'remove-item'; 'del' = 'remove-item'; 'rd' = 'remove-item'; 'rmdir' = 'remove-item'; 'erase' = 'remove-item'; 'si' = 'set-item'; 'spsv' = 'stop-service'; 'sasv' = 'start-service'; 'spps' = 'stop-process'; 'kill' = 'stop-process'; 'iwr' = 'invoke-webrequest'; 'irm' = 'invoke-restmethod'; 'iex' = 'invoke-expression'; 'icm' = 'invoke-command'; 'saps' = 'start-process'; 'start' = 'start-process'; 'ipmo' = 'import-module'; 'mv' = 'move-item'; 'mi' = 'move-item'; 'ren' = 'rename-item'; 'rni' = 'rename-item'; 'cp' = 'copy-item'; 'copy' = 'copy-item'; 'cpi' = 'copy-item'; '%' = 'foreach-object'; 'foreach' = 'foreach-object'; '?' = 'where-object'; 'where' = 'where-object'; 'rnp' = 'rename-itemproperty'; 'mkdir' = 'mkdir'; 'md' = 'mkdir'; 'sleep' = 'start-sleep'; 'ac' = 'add-content'; 'sc.exe' = 'sc.exe' }
$posicoes = @{
    'set-itemproperty' = @('Path', 'Name', 'Value'); 'new-itemproperty' = @('Path', 'Name'); 'remove-itemproperty' = @('Path', 'Name'); 'clear-itemproperty' = @('Path', 'Name'); 'rename-itemproperty' = @('Path', 'Name', 'NewName')
    'new-item' = @('Path'); 'remove-item' = @('Path'); 'set-item' = @('Path', 'Value'); 'rename-item' = @('Path', 'NewName'); 'move-item' = @('Path', 'Destination'); 'copy-item' = @('Path', 'Destination')
    'set-service' = @('Name'); 'stop-service' = @('Name'); 'start-service' = @('Name'); 'restart-service' = @('Name'); 'remove-service' = @('Name'); 'suspend-service' = @('Name'); 'new-service' = @('Name', 'BinaryPathName')
    'disable-scheduledtask' = @('TaskName', 'TaskPath'); 'enable-scheduledtask' = @('TaskName', 'TaskPath'); 'unregister-scheduledtask' = @('TaskName', 'TaskPath'); 'register-scheduledtask' = @('TaskName', 'TaskPath'); 'stop-scheduledtask' = @('TaskName', 'TaskPath'); 'start-scheduledtask' = @('TaskName', 'TaskPath')
    'remove-appxpackage' = @('Package'); 'get-appxpackage' = @('Name', 'Publisher'); 'get-service' = @('Name'); 'get-scheduledtask' = @('TaskName', 'TaskPath'); 'remove-appxprovisionedpackage' = @(); 'add-appxpackage' = @('Path')
    'stop-process' = @('Id'); 'invoke-webrequest' = @('Uri'); 'invoke-restmethod' = @('Uri'); 'start-bitstransfer' = @('Source', 'Destination'); 'invoke-expression' = @('Command'); 'start-process' = @('FilePath', 'ArgumentList'); 'invoke-command' = @('ScriptBlock')
    'set-content' = @('Path', 'Value'); 'add-content' = @('Path', 'Value'); 'out-file' = @('FilePath'); 'disable-pnpdevice' = @('InstanceId'); 'enable-pnpdevice' = @('InstanceId'); 'set-executionpolicy' = @('ExecutionPolicy', 'Scope'); 'set-timezone' = @('Id'); 'set-mmagent' = @(); 'disable-computerrestore' = @('Drive'); 'enable-computerrestore' = @('Drive')
    'foreach-object' = @('Process'); 'where-object' = @('FilterScript'); 'get-item' = @('Path'); 'get-childitem' = @('Path', 'Filter'); 'join-path' = @('Path', 'ChildPath'); 'install-module' = @('Name'); 'install-package' = @('Name'); 'start-job' = @('ScriptBlock'); 'get-netadapter' = @('Name')
}
$chaves = @('force', 'passthru', 'recurse', 'allusers', 'norestart', 'online', 'wait', 'nonewwindow', 'usebasicparsing', 'whatif', 'verbose', 'noprofile', 'all', 'remove', 'asjob', 'includehidden', 'removeprovisioned', 'nologo', 'enable', 'disable', 'forceapplicationshutdown', 'register', 'disabledevelopmentmode', 'nonewline', 'append', 'container', 'hidden', 'retrim', 'defrag', 'analyze', 'slabconsolidate', 'preserveexistingpackages', 'resetserveraddresses', 'memorycompression', 'pagecombining', 'applicationlaunchprefetching', 'applicationprelaunch', 'operationapi', 'packagetypefilter_', 'nowait', 'expandproperty_', 'quiet', 'noninteractive')
$interesse = @('set-itemproperty', 'new-itemproperty', 'remove-itemproperty', 'clear-itemproperty', 'rename-itemproperty', 'new-item', 'remove-item', 'set-item', 'rename-item', 'move-item', 'set-service', 'stop-service', 'start-service', 'restart-service', 'remove-service', 'suspend-service', 'new-service',
    'disable-scheduledtask', 'enable-scheduledtask', 'unregister-scheduledtask', 'register-scheduledtask', 'set-scheduledtask', 'stop-scheduledtask', 'start-scheduledtask', 'remove-appxpackage', 'remove-appxprovisionedpackage', 'add-appxpackage', 'disable-windowsoptionalfeature', 'enable-windowsoptionalfeature', 'remove-windowscapability', 'add-windowscapability', 'remove-windowspackage', 'uninstall-windowsfeature',
    'set-mppreference', 'add-mppreference', 'remove-mppreference', 'set-processmitigation', 'disable-mmagent', 'enable-mmagent', 'set-mmagent', 'set-ciminstance', 'set-wmiinstance', 'new-ciminstance', 'remove-ciminstance', 'invoke-cimmethod', 'invoke-wmimethod', 'remove-wmiobject', 'optimize-volume', 'set-volume', 'disable-bitlocker', 'suspend-bitlocker', 'set-windowsreservedstoragestate', 'disable-computerrestore', 'enable-computerrestore', 'checkpoint-computer', 'stop-process', 'set-executionpolicy', 'set-timezone', 'set-winuserlanguagelist', 'set-winsystemlocale', 'set-culture', 'disable-pnpdevice', 'enable-pnpdevice', 'clear-recyclebin', 'rename-computer', 'clear-eventlog', 'invoke-webrequest', 'invoke-restmethod', 'start-bitstransfer', 'install-module', 'install-package', 'install-script', 'install-packageprovider', 'set-content', 'add-content', 'out-file', 'export-startlayout', 'import-startlayout', 'set-acl', 'disable-localuser', 'enable-localuser', 'set-localuser', 'remove-localuser', 'new-localuser', 'set-uevstatus', 'disable-psremoting', 'enable-psremoting', 'set-psrepository', 'copy-item', 'disable-tlsciphersuite', 'enable-tlsciphersuite', 'disable-windowserrorreporting', 'enable-windowserrorreporting', 'set-windowssearchsetting', 'remove-printer', 'set-timezone')
$interesseSet = @{}; foreach ($x in $interesse) { $interesseSet[$x] = $true }
$nativos = @('reg', 'sc', 'net', 'net1', 'schtasks', 'bcdedit', 'powercfg', 'netsh', 'fsutil', 'dism', 'taskkill', 'takeown', 'icacls', 'cacls', 'wmic', 'regsvr32', 'defrag', 'compact', 'cipher', 'manage-bde', 'vssadmin', 'cleanmgr', 'ipconfig', 'w32tm', 'reagentc', 'setx', 'winmgmt', 'lodctr', 'auditpol', 'wevtutil', 'gpupdate', 'secedit', 'lgpo', 'wusa', 'pnputil', 'regedit', 'regini', 'curl', 'bitsadmin', 'certutil', 'winget', 'choco', 'scoop', 'cmd', 'powershell', 'pwsh', 'msiexec', 'rundll32', 'shutdown', 'tzutil', 'diskpart', 'mountvol', 'attrib', 'nvidia-smi', 'nvidiaprofileinspector', 'nvidiainspector', 'devmanview', 'sfc', 'chkdsk', 'explorer', 'logoff', 'usoclient', 'wsreset', 'dnscmd', 'nbtstat', 'route', 'arp', 'nsudo', 'nsudolc', 'minsudo', 'powerrun', 'psexec', 'psexec64', 'trustedinstaller', 'oscdimg', 'copy', 'xcopy', 'robocopy', 'mklink')
$nativoSet = @{}; foreach ($x in $nativos) { $nativoSet[$x] = $true }

$forteSet = @{}; foreach ($x in $interesse) { if ($x -notin 'remove-item', 'copy-item', 'set-content', 'add-content', 'out-file', 'stop-process', 'move-item', 'rename-item', 'new-item', 'invoke-webrequest', 'invoke-restmethod', 'start-bitstransfer', 'install-module', 'install-package', 'set-acl', 'set-item', 'set-culture') { $forteSet[$x] = $true } }
$forteNat = @{}; foreach ($x in 'reg', 'sc', 'net', 'schtasks', 'bcdedit', 'powercfg', 'netsh', 'fsutil', 'dism', 'takeown', 'icacls', 'wmic', 'auditpol', 'wevtutil', 'pnputil', 'winmgmt', 'manage-bde', 'reagentc') { $forteNat[$x] = $true }
function Emitir($k, $ast, $dados) {
    $script:contador++
    $o = [ordered]@{ k = $k; arquivo = $(if ($script:arquivoFixo) { $script:arquivoFixo } else { $script:arquivo }); linha = $(if ($script:linhaFixa) { $script:linhaFixa } else { $ast.Extent.StartLineNumber }); funcao = ''; cond = @($script:pilhaCond); definido_em = '' }
    if ($script:pilhaFunc.Count) { $o.funcao = [string]$script:pilhaFunc[0] }
    if ($script:linhaFixa) { $o.definido_em = $script:arquivo + ':' + $ast.Extent.StartLineNumber }
    foreach ($c in $dados.Keys) { $o[$c] = $dados[$c] }
    $script:escritor.WriteLine(($o | ConvertTo-Json -Compress -Depth 6))
}
function Texto($v) {
    if ($null -eq $v) { return '' }
    if ($v -is [System.Collections.IDictionary]) { return '⟨tabela⟩' }
    if ($v -is [array] -or $v -is [System.Collections.ArrayList]) { return (@($v | ForEach-Object { Texto $_ }) -join ' ') }
    return [string]$v
}
function Desc($ast) { $t = $ast.Extent.Text -replace '\s+', ' '; if ($t.Length -gt 90) { $t = $t.Substring(0, 90) + '…' }; return ('⟨' + $t + '⟩') }
function Conhecido($v) { if ($null -eq $v) { return $false }; if ($v -is [string]) { return -not $v.Contains('⟨') }; return $true }
function Buscar($nome, $esc) {
    $n = $nome.ToLowerInvariant() -replace '^(script|global|local|private|using):', ''
    $e = $esc
    while ($null -ne $e) { if ($e.v.ContainsKey($n)) { return @{ ok = $true; v = $e.v[$n] } }; $e = $e.pai }
    return @{ ok = $false; v = $null }
}
function Guardar($nome, $val, $esc) {
    $n = $nome.ToLowerInvariant()
    if ($n -match '^(script|global):') { $n = $n -replace '^(script|global):', ''; $e = $esc; while ($e.pai) { $e = $e.pai }; $e.v[$n] = $val; return }
    $esc.v[($n -replace '^(local|private):', '')] = $val
}
$ambiente = @{ 'systemroot' = '%SystemRoot%'; 'windir' = '%SystemRoot%'; 'temp' = '%TEMP%'; 'tmp' = '%TEMP%'; 'localappdata' = '%LOCALAPPDATA%'; 'appdata' = '%APPDATA%'; 'programdata' = '%ProgramData%'; 'programfiles' = '%ProgramFiles%'; 'programfiles(x86)' = '%ProgramFiles(x86)%'; 'userprofile' = '%USERPROFILE%'; 'systemdrive' = 'C:'; 'public' = '%PUBLIC%'; 'allusersprofile' = '%ProgramData%'; 'homedrive' = 'C:'; 'username' = '%USERNAME%'; 'computername' = '%COMPUTERNAME%'; 'commonprogramfiles' = '%CommonProgramFiles%' }

function Avaliar($ast, $esc) {
    if ($null -eq $ast) { return $null }
    switch ($ast.GetType().Name) {
        'StringConstantExpressionAst' { return [string]$ast.Value }
        'ConstantExpressionAst' { return $ast.Value }
        'ExpandableStringExpressionAst' {
            $s = [string]$ast.Value
            foreach ($n in $ast.NestedExpressions) {
                $v = Avaliar $n $esc
                $s = $s.Replace($n.Extent.Text, (Texto $v))
            }
            return $s
        }
        'VariableExpressionAst' {
            $nome = $ast.VariablePath.UserPath
            switch -Regex ($nome) { '^true$' { return $true } '^false$' { return $false } '^null$' { return $null } '^env:(.+)$' { $x = $ambiente[$Matches[1].ToLowerInvariant()]; if ($x) { return $x }; return ('%' + $Matches[1] + '%') } '^(PSScriptRoot|PSCommandPath)$' { return '%PASTA_DO_SCRIPT%' } }
            $r = Buscar $nome $esc
            if ($r.ok) { return $r.v }
            return ('⟨$' + $nome + '⟩')
        }
        'ArrayLiteralAst' { $l = New-Object System.Collections.ArrayList; foreach ($e in $ast.Elements) { [void]$l.Add((Avaliar $e $esc)) }; return , $l.ToArray() }
        'ArrayExpressionAst' {
            $l = New-Object System.Collections.ArrayList
            foreach ($st in $ast.SubExpression.Statements) { $v = AvaliarInstrucao $st $esc; if ($v -is [array]) { foreach ($i in $v) { [void]$l.Add($i) } } elseif ($null -ne $v) { [void]$l.Add($v) } }
            return , $l.ToArray()
        }
        'SubExpressionAst' { $u = $null; foreach ($st in $ast.SubExpression.Statements) { $u = AvaliarInstrucao $st $esc }; if ($u -is [array]) { return , $u }; return $u }
        'ParenExpressionAst' { $v = AvaliarInstrucao $ast.Pipeline $esc; if ($v -is [array]) { return , $v }; return $v }
        'HashtableAst' {
            $h = [ordered]@{}
            foreach ($p in $ast.KeyValuePairs) { $c = Texto (Avaliar $p.Item1 $esc); $v = AvaliarInstrucao $p.Item2 $esc; if (-not $h.Contains($c)) { if ($v -is [array]) { $h.Add($c, [object[]]$v) } else { $h.Add($c, $v) } } }
            return $h
        }
        'ConvertExpressionAst' {
            $v = Avaliar $ast.Child $esc
            if ($ast.Type.TypeName.Name -match '^(byte\[\]|byte)$' -and $v -is [array]) { return , $v }
            if ($v -is [array]) { return , $v }
            return $v
        }
        'UnaryExpressionAst' { $v = Avaliar $ast.Child $esc; if ("$($ast.TokenKind)" -eq 'Minus' -and $v -is [ValueType]) { return - $v }; if ("$($ast.TokenKind)" -eq 'Comma') { return , @($v) }; return (Desc $ast) }
        'BinaryExpressionAst' {
            $e = Avaliar $ast.Left $esc; $d = Avaliar $ast.Right $esc
            switch ("$($ast.Operator)") {
                'Plus' { if ($e -is [array]) { return , (@($e) + @($d)) }; if ($e -is [string] -or $d -is [string]) { return ((Texto $e) + (Texto $d)) }; if ($e -is [ValueType] -and $d -is [ValueType]) { return $e + $d }; return (Desc $ast) }
                'Format' { try { if (Conhecido $e) { return ([string]$e -f @($d | ForEach-Object { Texto $_ })) } } catch { }; return (Desc $ast) }
                'Join' { if ($e -is [array]) { return (@($e | ForEach-Object { Texto $_ }) -join (Texto $d)) }; return (Texto $e) }
                { $_ -in 'Isplit', 'Csplit' } { if ($e -is [string] -and (Conhecido $e)) { try { return , @($e -split (Texto (@($d)[0]))) } catch { } }; return (Desc $ast) }
                { $_ -in 'Ireplace', 'Creplace' } { if ($e -is [string] -and (Conhecido $e) -and $d -is [array]) { try { return ($e -replace (Texto $d[0]), (Texto $d[1])) } catch { } } elseif ($e -is [string] -and $d -is [string]) { try { return ($e -replace $d, '') } catch { } }; return (Desc $ast) }
                'Multiply' { if ($e -is [ValueType] -and $d -is [ValueType]) { return $e * $d }; return (Desc $ast) }
                'DotDot' { if ($e -is [ValueType] -and $d -is [ValueType] -and ([math]::Abs($d - $e) -lt 500)) { return , @($e..$d) }; return (Desc $ast) }
                default { return (Desc $ast) }
            }
        }
        'MemberExpressionAst' {
            if ($ast.Static) { $t = $ast.Expression.Extent.Text + '::' + $ast.Member.Extent.Text; if ($t -match 'RegistryValueKind\]::(\w+)') { return $Matches[1] }; if ($t -match '::Empty$') { return '' }; if ($t -match 'NewLine') { return "`n" }; return (Desc $ast) }
            $o = Avaliar $ast.Expression $esc; $m = Texto (Avaliar $ast.Member $esc)
            if ($o -is [System.Collections.IDictionary]) { foreach ($c in $o.Keys) { if ([string]$c -ieq $m) { $v = $o[$c]; if ($v -is [array]) { return , $v }; return $v } }; if ($m -ieq 'Keys') { return , @($o.Keys) }; if ($m -ieq 'Values') { return , @($o.Values) }; if ($m -ieq 'Count') { return $o.Count }; return $null }
            if ($o -is [array]) { if ($m -in 'Count', 'Length') { return $o.Count }; $l = @(foreach ($i in $o) { if ($i -is [System.Collections.IDictionary]) { foreach ($c in $i.Keys) { if ([string]$c -ieq $m) { $i[$c] } } } }); if ($l.Count) { return , $l } }
            return (Desc $ast)
        }
        'IndexExpressionAst' {
            $o = Avaliar $ast.Target $esc; $i = Avaliar $ast.Index $esc
            if ($o -is [System.Collections.IDictionary]) { foreach ($c in $o.Keys) { if ([string]$c -ieq (Texto $i)) { $v = $o[$c]; if ($v -is [array]) { return , $v }; return $v } }; return (Desc $ast) }
            if ($o -is [array] -and $i -is [ValueType]) { try { $v = $o[[int]$i]; if ($v -is [array]) { return , $v }; return $v } catch { } }
            return (Desc $ast)
        }
        'InvokeMemberExpressionAst' {
            $m = Texto (Avaliar $ast.Member $esc)
            if (-not $ast.Static) {
                $o = Avaliar $ast.Expression $esc
                if ($o -is [string] -and (Conhecido $o)) {
                    $p = @(foreach ($x in $ast.Arguments) { Avaliar $x $esc })
                    try { switch ($m) { 'Trim' { return $o.Trim() } 'TrimEnd' { return $o.TrimEnd() } 'ToLower' { return $o.ToLower() } 'ToUpper' { return $o.ToUpper() } 'Replace' { return $o.Replace([string]$p[0], [string]$p[1]) } 'Split' { return , @($o -split ('[' + [regex]::Escape((Texto $p[0])) + ']')) } 'ToString' { return $o } } } catch { }
                }
            } else {
                $t = $ast.Expression.Extent.Text
                if ($t -match 'Path\]$' -and $m -eq 'Combine') { return (@(foreach ($x in $ast.Arguments) { Texto (Avaliar $x $esc) }) -join '\') }
                if ($t -match 'Environment\]$' -and $m -eq 'GetFolderPath') { return ('%' + (Texto (Avaliar $ast.Arguments[0] $esc)) + '%') }
                if ($t -match 'ScriptBlock\]$' -and $m -eq 'Create') { return (Avaliar $ast.Arguments[0] $esc) }
            }
            return (Desc $ast)
        }
        'ScriptBlockExpressionAst' { return $ast }
        'TypeExpressionAst' { return $ast.Extent.Text }
        'PipelineAst' { return (AvaliarInstrucao $ast $esc) }
        default { return (Desc $ast) }
    }
}
function AvaliarInstrucao($st, $esc) {
    if ($st -is [System.Management.Automation.Language.PipelineAst]) {
        $pe = $st.PipelineElements
        if ($pe.Count -eq 1) {
            if ($pe[0] -is [System.Management.Automation.Language.CommandExpressionAst]) { $v = Avaliar $pe[0].Expression $esc; if ($v -is [array]) { return , $v }; return $v }
            if ($pe[0] -is [System.Management.Automation.Language.CommandAst]) {
                $n = NomeComando $pe[0] $esc
                if ($n -eq 'join-path') { $b = Ligar $pe[0] $n $esc; $x = (Texto $b.p['path']).TrimEnd('\') + '\' + (Texto $b.p['childpath']); foreach ($i in $b.sobra) { $x += '\' + (Texto $i) }; return $x }
                if ($n -eq 'write-output') { return (Avaliar $pe[0].CommandElements[1] $esc) }
            }
            return (Desc $st)
        }
        return (Desc $st)
    }
    if ($st -is [System.Management.Automation.Language.CommandExpressionAst]) { $v = Avaliar $st.Expression $esc; if ($v -is [array]) { return , $v }; return $v }
    if ($st -is [System.Management.Automation.Language.IfStatementAst]) { return (Desc $st) }
    return (Desc $st)
}
function NomeComando($cmd, $esc) {
    $e = $cmd.CommandElements[0]
    $n = ''
    if ($e -is [System.Management.Automation.Language.StringConstantExpressionAst]) { $n = $e.Value } else { $n = Texto (Avaliar $e $esc) }
    $b = $n.ToLowerInvariant()
    if ($apelidos.ContainsKey($b)) { return $apelidos[$b] }
    return $b
}
function Ligar($cmd, $nome, $esc) {
    $p = @{}; $pos = New-Object System.Collections.ArrayList; $linha = New-Object System.Collections.ArrayList
    $el = $cmd.CommandElements; $i = 1
    while ($i -lt $el.Count) {
        $x = $el[$i]
        if ($x -is [System.Management.Automation.Language.CommandParameterAst]) {
            $k = $x.ParameterName.ToLowerInvariant()
            if ($x.Argument) { $p[$k] = Avaliar $x.Argument $esc }
            elseif ($chaves -contains $k -or $i + 1 -ge $el.Count -or $el[$i + 1] -is [System.Management.Automation.Language.CommandParameterAst]) { $p[$k] = $true }
            else { $p[$k] = Avaliar $el[$i + 1] $esc; $i++ }
        } elseif ($x -is [System.Management.Automation.Language.VariableExpressionAst] -and $x.Splatted) {
            $h = (Buscar $x.VariablePath.UserPath $esc).v
            if ($h -is [System.Collections.IDictionary]) { foreach ($c in $h.Keys) { $p[([string]$c).ToLowerInvariant()] = $h[$c] } } elseif ($h -is [array]) { foreach ($c in $h) { [void]$pos.Add($c) } }
        } else { $v = Avaliar $x $esc; [void]$pos.Add($v) }
        $i++
    }
    $sin = @{ 'literalpath' = 'path'; 'pspath' = 'path'; 'lp' = 'path'; 'type' = 'propertytype'; 'startuptype' = 'startuptype'; 'startmode' = 'startuptype'; 'st' = 'startuptype'; 'val' = 'value'; 'n' = 'name'; 'p' = 'path'; 'v' = 'value'; 'argument' = 'argumentlist'; 'args' = 'argumentlist'; 'scriptblock' = 'scriptblock' }
    foreach ($c in @($p.Keys)) { if ($sin.ContainsKey($c) -and -not $p.ContainsKey($sin[$c])) { $p[$sin[$c]] = $p[$c] } }
    if ($posicoes.ContainsKey($nome)) {
        $livres = @($posicoes[$nome] | Where-Object { -not $p.ContainsKey($_.ToLowerInvariant()) })
        $j = 0
        while ($pos.Count -gt 0 -and $j -lt $livres.Count) { $p[$livres[$j].ToLowerInvariant()] = $pos[0]; $pos.RemoveAt(0); $j++ }
    }
    return @{ p = $p; sobra = $pos }
}
function LinhaNativa($cmd, $esc) {
    $l = New-Object System.Collections.ArrayList
    foreach ($x in $cmd.CommandElements) {
        if ($x -is [System.Management.Automation.Language.CommandParameterAst]) { $t = '-' + $x.ParameterName; if ($x.Argument) { $t += ':' + (Texto (Avaliar $x.Argument $esc)) }; [void]$l.Add($t); continue }
        $v = Avaliar $x $esc
        if ($v -is [System.Management.Automation.Language.ScriptBlockExpressionAst]) { [void]$l.Add('{…}'); continue }
        foreach ($i in @($v)) { $t = Texto $i; if ($t -match '[\s&|]' -or $t -eq '') { $t = '"' + $t.Replace('"', '\"') + '"' }; [void]$l.Add($t) }
    }
    return ($l -join ' ')
}
function CodigoAninhado($texto, $ast, $esc) {
    if (-not $texto -or $script:profundidade -gt 5) { return }
    $err = $null; $tk = $null
    try { $a2 = [System.Management.Automation.Language.Parser]::ParseInput([string]$texto, [ref]$tk, [ref]$err) } catch { return }
    $lf = $script:linhaFixa; $af = $script:arquivoFixo
    if (-not $lf) { $script:linhaFixa = $ast.Extent.StartLineNumber; $script:arquivoFixo = $script:arquivo }
    $script:profundidade++
    try { Andar $a2 @{ v = @{}; pai = $esc } } finally { $script:profundidade--; $script:linhaFixa = $lf; $script:arquivoFixo = $af }
}
function TocaSistema($nome, $visto) {
    if ($script:toca.ContainsKey($nome)) { return $script:toca[$nome] }
    if ($visto -contains $nome) { return $false }
    $f = $script:funcoes[$nome]; if (-not $f) { return $false }
    $cmds = $f.ast.Body.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] }, $true)
    $r = $false
    foreach ($c in $cmds) {
        $n = [string]$c.GetCommandName(); if (-not $n) { continue }
        $n = $n.ToLowerInvariant(); if ($apelidos.ContainsKey($n)) { $n = $apelidos[$n] }
        $b = ($n -split '[\\/]')[-1] -replace '\.exe$', ''
        if ($forteSet.ContainsKey($n) -or $forteNat.ContainsKey($b) -or $n -match '^(set|enable|disable|new|remove)-(net|dnsclient|smb)') { $r = $true; break }
        if ($script:funcoes.ContainsKey($n) -and (TocaSistema $n (@($visto) + $nome))) { $r = $true; break }
    }
    if (-not $r -and $f.ast.Body.Extent.Text -match 'Win32\.Registry|OpenSubKey|CreateSubKey|DeleteSubKey|RegistryKey\b') { $r = $true }
    $script:toca[$nome] = $r
    return $r
}
function ParamsDe($fast) { $ps = @(); if ($fast.Parameters) { $ps += $fast.Parameters }; if ($fast.Body.ParamBlock) { $ps += $fast.Body.ParamBlock.Parameters }; return , $ps }
function Embutir($nome, $cmd, $esc) {
    $f = $script:funcoes[$nome]; $ps = ParamsDe $f.ast
    $b = Ligar $cmd ('__' + $nome) $esc
    $novo = @{ v = @{}; pai = $f.esc }
    $j = 0; $livres = New-Object System.Collections.ArrayList
    foreach ($p in $ps) {
        $pn = $p.Name.VariablePath.UserPath.ToLowerInvariant()
        $al = @($p.Attributes | Where-Object { $_.TypeName.Name -eq 'Alias' } | ForEach-Object { $_.PositionalArguments | ForEach-Object { [string]$_.Value } })
        $achou = $false
        foreach ($c in @($b.p.Keys)) { if ($c -eq $pn -or $al -contains $c -or ($pn.StartsWith($c) -and $c.Length -gt 1)) { $novo.v[$pn] = $b.p[$c]; $achou = $true; break } }
        if (-not $achou) { [void]$livres.Add($p) }
    }
    $sobra = @($b.sobra); foreach ($p in $livres) {
        $pn = $p.Name.VariablePath.UserPath.ToLowerInvariant()
        $ehChave = @($p.Attributes | Where-Object { $_.TypeName.Name -match '^switch' }).Count -gt 0
        if (-not $ehChave -and $j -lt $sobra.Count) { $novo.v[$pn] = $sobra[$j]; $j++ }
        elseif ($p.DefaultValue) { $novo.v[$pn] = Avaliar $p.DefaultValue $esc }
        elseif ($ehChave) { $novo.v[$pn] = $false }
    }
    if ($j -lt $sobra.Count) { $novo.v['args'] = [object[]]@($sobra | Select-Object -Skip $j) }
    $lf = $script:linhaFixa; $af = $script:arquivoFixo; $arq = $script:arquivo
    if (-not $lf) { $script:linhaFixa = $cmd.Extent.StartLineNumber; $script:arquivoFixo = $script:arquivo }
    if (-not $script:pilhaFunc.Count) { [void]$script:pilhaFunc.Add('(corpo do script)'); $tirar = $true } else { $tirar = $false }
    $script:arquivo = $f.arquivo; $script:profundidade++
    [void]$script:pilhaFunc.Add($nome)
    try { Andar $f.ast.Body $novo } finally { $script:pilhaFunc.RemoveAt($script:pilhaFunc.Count - 1); if ($tirar) { $script:pilhaFunc.RemoveAt(0) }; $script:profundidade--; $script:linhaFixa = $lf; $script:arquivoFixo = $af; $script:arquivo = $arq }
}
function Simples($p) {
    $h = [ordered]@{}
    foreach ($k in ($p.Keys | Sort-Object)) { $v = $p[$k]; if ($v -is [System.Management.Automation.Language.Ast]) { $h[$k] = '{…}' } elseif ($v -is [array]) { $h[$k] = @($v | ForEach-Object { if ($_ -is [System.Collections.IDictionary]) { '⟨tabela⟩' } else { Texto $_ } }) } elseif ($v -is [System.Collections.IDictionary]) { $x = [ordered]@{}; foreach ($c in $v.Keys) { $x[[string]$c] = Texto $v[$c] }; $h[$k] = $x } else { $h[$k] = $v } }
    return $h
}
function AndarComando($cmd, $esc, $antes) {
    $nome = NomeComando $cmd $esc
    $curto = ($nome -split '[\\/]')[-1] -replace '\.(exe|com|cmd|bat)$', ''
    if ($nome -eq 'foreach-object') {
        $b = Ligar $cmd $nome $esc; $blocos = @()
        foreach ($k in 'process', 'begin', 'end') { if ($b.p[$k] -is [System.Management.Automation.Language.ScriptBlockExpressionAst]) { $blocos += $b.p[$k] } }
        foreach ($s in $b.sobra) { if ($s -is [System.Management.Automation.Language.ScriptBlockExpressionAst]) { $blocos += $s } }
        foreach ($bl in $blocos) {
            if ($antes.itens) { $n = 0; foreach ($i in $antes.itens) { if ($n++ -gt $MaxLaco) { break }; Andar $bl.ScriptBlock @{ v = @{ '_' = $i; 'psitem' = $i }; pai = $esc } } }
            else { $x = '⟨cada item de ' + $antes.texto + '⟩'; Andar $bl.ScriptBlock @{ v = @{ '_' = $x; 'psitem' = $x }; pai = $esc } }
        }
        return
    }
    if ($script:funcoes.ContainsKey($nome)) {
        if ($script:profundidade -lt 4 -and (TocaSistema $nome @()) -and $script:pilhaFunc -notcontains $nome) {
            $f = $script:funcoes[$nome]
            if ((ParamsDe $f.ast).Count -gt 0 -or $cmd.CommandElements.Count -gt 1) { Embutir $nome $cmd $esc } else { Emitir 'chamada' $cmd @{ alvo = $nome } }
        }
        foreach ($x in $cmd.CommandElements) { if ($x -is [System.Management.Automation.Language.ScriptBlockExpressionAst]) { Andar $x.ScriptBlock @{ v = @{}; pai = $esc } } }
        return
    }
    if ($interesseSet.ContainsKey($nome) -or $nome -match '^(set|enable|disable|new|remove|reset|clear|rename)-(net|dnsclient|smb|printer|vpn|bitlocker|tls)') {
        $b = Ligar $cmd $nome $esc
        Emitir 'cmdlet' $cmd @{ nome = $nome; p = (Simples $b.p); sobra = @($b.sobra | ForEach-Object { Texto $_ }); antes = $antes.texto; antesp = $antes.p }
        if ($nome -eq 'invoke-expression') { CodigoAninhado (Texto $b.p['command']) $cmd $esc }
    } elseif ($nome -in 'start-process') {
        $b = Ligar $cmd $nome $esc
        $fp = Texto $b.p['filepath']; $al = $b.p['argumentlist']; $txt = $fp
        if ($null -ne $al) { $txt += ' ' + (Texto $al) }
        Emitir 'nativo' $cmd @{ texto = $txt; via = 'Start-Process'; p = (Simples $b.p) }
        if ($fp -match '(?i)(powershell|pwsh)' -and $txt -match '(?is)-(?:c|command)\s+(.+)$') { CodigoAninhado ($Matches[1].Trim().Trim('"').Trim('&').Trim().Trim('{').Trim('}')) $cmd $esc }
    } elseif ($nativoSet.ContainsKey($curto)) {
        $txt = LinhaNativa $cmd $esc
        Emitir 'nativo' $cmd @{ texto = $txt; via = '' }
        if ($curto -in 'powershell', 'pwsh') { foreach ($x in $cmd.CommandElements) { if ($x -is [System.Management.Automation.Language.ScriptBlockExpressionAst]) { Andar $x.ScriptBlock @{ v = @{}; pai = $esc } } }; if ($txt -match '(?is)-(?:c|command)\s+"?(.+?)"?$' -and $Matches[1] -notmatch '^\{…') { CodigoAninhado ($Matches[1].Replace('\"', '"')) $cmd $esc } }
    } elseif ($nome -eq 'invoke-expression') {
        $b = Ligar $cmd $nome $esc; CodigoAninhado (Texto $b.p['command']) $cmd $esc
    }
    foreach ($x in $cmd.CommandElements) {
        if ($x -is [System.Management.Automation.Language.ScriptBlockExpressionAst] -and $nome -notin 'where-object') { Andar $x.ScriptBlock @{ v = @{}; pai = $esc } }
        elseif ($x -is [System.Management.Automation.Language.ParenExpressionAst] -or $x -is [System.Management.Automation.Language.SubExpressionAst]) { AndarExpressao $x $esc }
    }
}
function AndarExpressao($e, $esc) {
    if ($null -eq $e) { return }
    foreach ($n in $e.FindAll({ param($x) $x -is [System.Management.Automation.Language.InvokeMemberExpressionAst] -or $x -is [System.Management.Automation.Language.PipelineAst] }, $false)) {
        if ($n -is [System.Management.Automation.Language.InvokeMemberExpressionAst]) {
            $m = $n.Member.Extent.Text
            if ($m -eq 'SetValue' -and $n.Arguments.Count -lt 2) { continue }
            if ($m -eq 'SetValue' -and $n.Arguments[0].Extent.Text -match '::\w+Property') { continue }
            if ($m -eq 'SetValue' -and $n.Expression.Extent.Text -match '(?i)canvas|grid|windows\.|control|brush|property|element') { continue }
            if ($m -match '^(SetValue|DeleteValue|DeleteSubKey|DeleteSubKeyTree|CreateSubKey|DownloadFile|DownloadString|DownloadData|GetStringAsync|GetByteArrayAsync|SetServiceStatus|ChangeStartMode|SetAccessControl|SetOwner|WriteAllText|WriteAllBytes|WriteAllLines|AppendAllText)$') {
                $args2 = @(foreach ($x in $n.Arguments) { $v = Avaliar $x $esc; if ($v -is [array]) { Texto $v } else { $v } })
                Emitir 'metodo' $n @{ nome = $m; alvo = $(if ($n.Static) { $n.Expression.Extent.Text } else { Texto (Avaliar $n.Expression $esc) }); a = @($args2 | ForEach-Object { if ($_ -is [System.Management.Automation.Language.Ast]) { '{…}' } else { $_ } }) }
            }
        } elseif ($n -is [System.Management.Automation.Language.PipelineAst] -and $n.PipelineElements[0] -is [System.Management.Automation.Language.CommandAst]) { AndarPipeline $n $esc }
    }
}
function AndarPipeline($pl, $esc) {
    $antes = @{ itens = $null; texto = ''; p = $null }
    foreach ($e in $pl.PipelineElements) {
        if ($e -is [System.Management.Automation.Language.CommandExpressionAst]) {
            $v = Avaliar $e.Expression $esc
            if ($v -is [array]) { $antes = @{ itens = $v; texto = (Desc $e); p = $null } } elseif ((Conhecido $v) -and $v -isnot [System.Management.Automation.Language.Ast]) { $antes = @{ itens = @(, $v); texto = (Desc $e); p = $null } } else { $antes = @{ itens = $null; texto = (Desc $e); p = $null } }
            if ($pl.PipelineElements.Count -eq 1 -or $e.Expression -isnot [System.Management.Automation.Language.StringConstantExpressionAst]) { AndarExpressao $e.Expression $esc }
            if ($e.Expression -is [System.Management.Automation.Language.ScriptBlockExpressionAst]) { Andar $e.Expression.ScriptBlock @{ v = @{}; pai = $esc } }
            continue
        }
        AndarComando $e $esc $antes
        $n = NomeComando $e $esc
        if ($n -match '^get-(appxpackage|service|scheduledtask|appxprovisionedpackage|windowsoptionalfeature|windowscapability|netadapter|childitem|item|ciminstance|wmiobject|pnpdevice|process|windowspackage)$') { $b = Ligar $e $n $esc; $antes = @{ itens = $null; texto = (($antes.texto + ' ' + (LinhaNativa $e $esc)).Trim()); p = (Simples $b.p) } }
        elseif ($n -ne 'foreach-object') { $antes = @{ itens = $(if ($n -in 'where-object', 'sort-object', 'select-object') { $antes.itens } else { $null }); texto = (($antes.texto + ' | ' + (($e.Extent.Text -replace '\s+', ' ')))); p = $antes.p } }
        if ($antes.texto.Length -gt 400) { $antes.texto = $antes.texto.Substring(0, 400) }
    }
}
function Andar($ast, $esc) {
    if ($null -eq $ast) { return }
    switch ($ast.GetType().Name) {
        'ScriptBlockAst' {
            foreach ($b in $ast.DynamicParamBlock, $ast.BeginBlock, $ast.ProcessBlock, $ast.EndBlock) { if ($b) { foreach ($s in $b.Statements) { Andar $s $esc } } }
        }
        'StatementBlockAst' { foreach ($s in $ast.Statements) { Andar $s $esc } }
        'NamedBlockAst' { foreach ($s in $ast.Statements) { Andar $s $esc } }
        'FunctionDefinitionAst' { }
        'PipelineAst' { AndarPipeline $ast $esc }
        'PipelineChainAst' { Andar $ast.LhsPipelineChain $esc; Andar $ast.RhsPipeline $esc }
        'AssignmentStatementAst' {
            $dir = $ast.Right
            $v = $null
            if ($dir -is [System.Management.Automation.Language.ForEachStatementAst] -or $dir -is [System.Management.Automation.Language.IfStatementAst] -or $dir -is [System.Management.Automation.Language.TryStatementAst] -or $dir -is [System.Management.Automation.Language.SwitchStatementAst]) { Andar $dir $esc; $v = Desc $dir }
            else { $v = AvaliarInstrucao $dir $esc; if ($dir -is [System.Management.Automation.Language.PipelineAst]) { AndarPipeline $dir $esc } elseif ($dir -is [System.Management.Automation.Language.CommandExpressionAst]) { AndarExpressao $dir.Expression $esc } }
            $alvo = $ast.Left; if ($alvo -is [System.Management.Automation.Language.ConvertExpressionAst]) { $alvo = $alvo.Child }
            if ($alvo -is [System.Management.Automation.Language.VariableExpressionAst]) {
                $nm = $alvo.VariablePath.UserPath
                if ("$($ast.Operator)" -eq 'PlusEquals') { $a = (Buscar $nm $esc).v; if ($a -is [array]) { $v = [object[]](@($a) + @($v)) } elseif ($a -is [string] -and $v -is [string]) { $v = $a + $v } }
                Guardar $nm $v $esc
            }
        }
        'IfStatementAst' {
            $neg = @()
            foreach ($c in $ast.Clauses) {
                $t = $c.Item1.Extent.Text -replace '\s+', ' '; if ($t.Length -gt 140) { $t = $t.Substring(0, 140) + '…' }
                AndarExpressao $c.Item1 $esc
                [void]$script:pilhaCond.Add('se ' + $t); try { Andar $c.Item2 $esc } finally { $script:pilhaCond.RemoveAt($script:pilhaCond.Count - 1) }
                $neg += $t
            }
            if ($ast.ElseClause) { [void]$script:pilhaCond.Add('senão (' + ($neg -join ' ; ') + ')'); try { Andar $ast.ElseClause $esc } finally { $script:pilhaCond.RemoveAt($script:pilhaCond.Count - 1) } }
        }
        'SwitchStatementAst' {
            $cond = $ast.Condition.Extent.Text -replace '\s+', ' '
            foreach ($c in $ast.Clauses) { [void]$script:pilhaCond.Add('caso ' + $cond + ' = ' + ($c.Item1.Extent.Text -replace '\s+', ' ')); try { Andar $c.Item2 $esc } finally { $script:pilhaCond.RemoveAt($script:pilhaCond.Count - 1) } }
            if ($ast.Default) { [void]$script:pilhaCond.Add('caso ' + $cond + ' = outro'); try { Andar $ast.Default $esc } finally { $script:pilhaCond.RemoveAt($script:pilhaCond.Count - 1) } }
        }
        'ForEachStatementAst' {
            $v = AvaliarInstrucao $ast.Condition $esc
            AndarExpressao $ast.Condition $esc
            $nm = $ast.Variable.VariablePath.UserPath
            if ($v -is [System.Collections.IDictionary]) { $v = @(, $v) }
            if ($v -is [array]) { $n = 0; foreach ($i in $v) { if ($n++ -gt $MaxLaco) { break }; $e2 = @{ v = @{}; pai = $esc }; $e2.v[$nm.ToLowerInvariant()] = $i; foreach ($s in $ast.Body.Statements) { Andar $s $e2 } } }
            else { $e2 = @{ v = @{}; pai = $esc }; $e2.v[$nm.ToLowerInvariant()] = $(if ((Conhecido $v) -and $v -is [string]) { $v } else { '⟨cada item de ' + ($ast.Condition.Extent.Text -replace '\s+', ' ') + '⟩' }); Andar $ast.Body $e2 }
        }
        'ForStatementAst' { if ($ast.Initializer) { Andar $ast.Initializer $esc }; Andar $ast.Body $esc }
        'WhileStatementAst' { AndarExpressao $ast.Condition $esc; Andar $ast.Body $esc }
        'DoWhileStatementAst' { Andar $ast.Body $esc }
        'DoUntilStatementAst' { Andar $ast.Body $esc }
        'TryStatementAst' { Andar $ast.Body $esc; foreach ($c in $ast.CatchClauses) { [void]$script:pilhaCond.Add('se falhar'); try { Andar $c.Body $esc } finally { $script:pilhaCond.RemoveAt($script:pilhaCond.Count - 1) } }; if ($ast.Finally) { Andar $ast.Finally $esc } }
        'ReturnStatementAst' { if ($ast.Pipeline) { Andar $ast.Pipeline $esc } }
        'ThrowStatementAst' { }
        'DataStatementAst' { Andar $ast.Body $esc }
        'CommandExpressionAst' { AndarExpressao $ast.Expression $esc }
        'CommandAst' { AndarComando $ast $esc @{ itens = $null; texto = ''; p = $null } }
        default { }
    }
}
function TextosEmbutidos($ast) {
    foreach ($n in $ast.FindAll({ param($x) $x -is [System.Management.Automation.Language.StringConstantExpressionAst] -or $x -is [System.Management.Automation.Language.ExpandableStringExpressionAst] }, $true)) {
        $t = [string]$n.Value
        if ($t.Length -gt 12 -and ($t -match '(?m)^\s*\[-?HKEY_' -or ($t.Contains("`n") -and $t -match '(?im)^\s*@?(reg(\.exe)?\s+(add|delete)|sc(\.exe)?\s+(config|stop|delete)|schtasks|bcdedit|powercfg|netsh|del |rd |dism)\b'))) {
            $f = ''; $p = $n.Parent; while ($p) { if ($p -is [System.Management.Automation.Language.FunctionDefinitionAst]) { $f = $p.Name; break }; $p = $p.Parent }
            $o = [ordered]@{ k = 'texto'; arquivo = $script:arquivo; linha = $n.Extent.StartLineNumber; funcao = $f; cond = @(); texto = $t }
            $script:escritor.WriteLine(($o | ConvertTo-Json -Compress -Depth 4)); $script:contador++
        }
    }
}

$itens = Get-Content -LiteralPath $Lista -Encoding UTF8 | Where-Object { $_ } | ForEach-Object { $_ | ConvertFrom-Json }
$asts = @()
foreach ($i in $itens) {
    $txt = [System.IO.File]::ReadAllText($i.caminho)
    if ($txt -match '\x00') { $txt = [System.IO.File]::ReadAllText($i.caminho, [System.Text.Encoding]::Unicode) }
    $err = $null; $tk = $null
    $a = [System.Management.Automation.Language.Parser]::ParseInput($txt, [ref]$tk, [ref]$err)
    $asts += @{ rel = $i.rel; ast = $a; erros = @($err).Count }
    $topo = @{ v = @{}; pai = $null }
    foreach ($f in $a.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true)) { $script:funcoes[$f.Name.ToLowerInvariant() -replace '^(global|script):', ''] = @{ ast = $f; arquivo = $i.rel; esc = $topo } }
    if ($asts[-1].erros) { $script:escritor.WriteLine(([ordered]@{ k = 'erro_sintaxe'; arquivo = $i.rel; linha = @($err)[0].Extent.StartLineNumber; texto = @($err)[0].Message; funcao = ''; cond = @() } | ConvertTo-Json -Compress)) }
    $asts[-1].topo = $topo
}
foreach ($x in $asts) {
    $cron = [System.Diagnostics.Stopwatch]::StartNew()
    $script:arquivo = $x.rel; $script:pilhaFunc.Clear(); $script:pilhaCond.Clear(); $script:linhaFixa = 0; $script:arquivoFixo = ''; $script:profundidade = 0
    try { Andar $x.ast $x.topo } catch { [Console]::Error.WriteLine('falha em ' + $x.rel + ': ' + $_.Exception.Message + ' ' + $_.InvocationInfo.PositionMessage.Split("`n")[0]) }
    foreach ($f in $x.ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true)) {
        $script:pilhaFunc.Clear(); $script:pilhaCond.Clear(); $script:linhaFixa = 0; $script:arquivoFixo = ''; $script:profundidade = 0; $script:arquivo = $x.rel
        [void]$script:pilhaFunc.Add(($f.Name.ToLowerInvariant() -replace '^(global|script):', ''))
        $e = @{ v = @{}; pai = $x.topo }
        foreach ($p in (ParamsDe $f)) { if ($p.DefaultValue) { $e.v[$p.Name.VariablePath.UserPath.ToLowerInvariant()] = Avaliar $p.DefaultValue $x.topo } }
        try { Andar $f.Body $e } catch { [Console]::Error.WriteLine('falha em ' + $x.rel + ' função ' + $f.Name + ': ' + $_.Exception.Message + ' ' + $_.InvocationInfo.PositionMessage.Split("`n")[0]) }
    }
    $script:arquivo = $x.rel
    TextosEmbutidos $x.ast
    if ($env:PS_TEMPOS -and $cron.ElapsedMilliseconds -gt 1500) { [Console]::Error.WriteLine('lento: ' + $x.rel + ' ' + $cron.ElapsedMilliseconds + ' ms') }
}
$script:escritor.Close()
"arquivos: $($asts.Count) | funções: $($script:funcoes.Count) | ocorrências: $($script:contador) | com erro de sintaxe: $(@($asts | Where-Object { $_.erros }).Count)"
