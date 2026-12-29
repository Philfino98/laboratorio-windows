import sys, json, subprocess, os
sys.path.insert(0, '/home/claude/auditoria/ferramentas')
from motor import *
from comum import *
import cs
DADOS = '/home/claude/auditoria/dados'
def juntar(R, novas, marca):
    f = DADOS + '/brutos/%s.jsonl' % R
    velhas = [json.loads(l) for l in open(f)] if os.path.exists(f) else []
    velhas = [r for r in velhas if r.get('launcher') != marca]
    for r in novas: r['launcher'] = marca
    print(R, marca, len(novas), gravar(R, velhas + novas))
R = 'builtbybel__Winslop'
out = []
for rel in arquivos(R):
    if not re.search(r'Winslopr\.Archived/Features/.*\.cs$', rel): continue
    t = cs.limpar(ler(REPOS + '/' + R + '/' + rel))
    cat = rel.split('/')[-2]
    c = {}
    for m in re.finditer(r'(?:const|readonly|static)\s+(?:readonly\s+)?(string|int|uint)\s+(\w+)\s*=\s*([^;]+);', t):
        c[m.group(2)] = m.group(3).strip()
    def v(e):
        e = e.strip()
        if e in c: e = c[e]
        e = re.sub(r'^unchecked\(\(int\)(\w+)\)$', r'\1', e)
        m = re.fullmatch(r'(@?)"(.*)"', e, re.S)
        if m: return m.group(2) if m.group(1) else m.group(2).replace('\\\\', '\\')
        if re.fullmatch(r'0x[0-9a-fA-F]+|\d+', e): return str(int(e, 0))
        return '⟨' + ' '.join(e.split())[:60] + '⟩'
    nome = re.search(r'ID\(\)\s*(?:\{\s*return|=>)\s*"([^"]+)"', t)
    nome = nome.group(1) if nome else rel.split('/')[-1][:-3]
    des = t.find('UndoFeature'); ini = t.find('DoFeature')
    for m in re.finditer(r'Registry\.SetValue\s*\(|\.DeleteValue\s*\(|\.DeleteSubKeyTree\s*\(|\.SetValue\s*\(|(?:RunCommand|Process\.Start|ExecuteCommand)\s*\(', t):
        a, _ = cs.partes(t, m.end() - 1)
        s = 'desfazer' if des > 0 and m.start() > des and not (ini > des and m.start() > ini) else 'aplicar'
        b = dict(arquivo=rel, linha=linha_de(t, m.start()), grupo=nome, nome=nome, categoria_origem=cat, condicao='', definido_em='', padrao='recomendado pelo programa', sentido=s)
        if m.group(0).startswith('Registry.SetValue') and len(a) >= 3:
            tv = tipo(a[3].split('.')[-1]) if len(a) > 3 else ''
            out.append(dict(b, tipo='registro', acao='definir', chave=chave(v(a[0])), valor=v(a[1]), tipo_valor=tv, dado=dado(v(a[2]), tv) if tv else v(a[2])))
        elif 'Delete' in m.group(0) and a:
            k = re.findall(r'(?:OpenSubKey|CreateSubKey)\s*\(\s*([^,)]+)', t[:m.start()])
            h = re.findall(r'Registry\.(LocalMachine|CurrentUser|ClassesRoot)', t[:m.start()])
            ch = {'LocalMachine': 'HKLM', 'CurrentUser': 'HKCU', 'ClassesRoot': 'HKCR'}.get(h[-1] if h else '', '?') + '\\' + (v(k[-1]) if k else '?')
            out.append(dict(b, tipo='registro', acao='remover valor' if 'Value' in m.group(0) else 'remover chave', chave=chave(ch), valor=v(a[0]) if 'Value' in m.group(0) else '', tipo_valor='', dado=''))
        elif '.SetValue' in m.group(0) and len(a) >= 2:
            k = re.findall(r'(?:OpenSubKey|CreateSubKey)\s*\(\s*([^,)]+)', t[:m.start()])
            h = re.findall(r'Registry\.(LocalMachine|CurrentUser|ClassesRoot)', t[:m.start()])
            ch = {'LocalMachine': 'HKLM', 'CurrentUser': 'HKCU', 'ClassesRoot': 'HKCR'}.get(h[-1] if h else '', '?') + '\\' + (v(k[-1]) if k else '?')
            tv = tipo(a[2].split('.')[-1]) if len(a) > 2 else ''
            out.append(dict(b, tipo='registro', acao='definir', chave=chave(ch), valor=v(a[0]), tipo_valor=tv, dado=v(a[1])))
        elif a:
            for r in shell_linhas(' '.join(v(x) for x in a[:2])): out.append(dict(b, **r))
juntar(R, out, 'cs')
R = 'valleyofdoom__PC-Tuning'
ps = r'''
$t=$null;$e=$null
$a=[System.Management.Automation.Language.Parser]::ParseFile($args[0],[ref]$t,[ref]$e)
$x=$a.FindAll({param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -eq '$ENTRIES'},$true)[0]
$h=$x.Right.Find({param($n) $n -is [System.Management.Automation.Language.HashtableAst]},$true)
$o=foreach($p in $h.KeyValuePairs){ $k=$p.Item1.SafeGetValue(); $i=$p.Item2.Find({param($n) $n -is [System.Management.Automation.Language.HashtableAst]},$true); foreach($q in $i.KeyValuePairs){ $v=$q.Item2.Find({param($n) $n -is [System.Management.Automation.Language.HashtableAst]},$true); $d=@{}; foreach($r in $v.KeyValuePairs){ $d[$r.Item1.SafeGetValue()]=$r.Item2.Extent.Text }; [pscustomobject]@{k=$k;v=$q.Item1.SafeGetValue();l=$q.Item1.Extent.StartLineNumber;d=$d} } }
$o | ConvertTo-Json -Depth 5
'''
open('/tmp/pct.ps1', 'w').write(ps)
r = subprocess.run(['/home/claude/ferramentas/pwsh/pwsh', '-NoProfile', '-File', '/tmp/pct.ps1', REPOS + '/' + R + '/bin/apply-registry.ps1'], capture_output=True, text=True, env=dict(os.environ, POWERSHELL_TELEMETRY_OPTOUT='1'))
out = []
for x in json.loads(r.stdout):
    d = x['d']; tira = lambda s: s.strip().strip('"\'')
    ops = re.findall(r'"([^"]+)"', d.get('apply_if', ''))
    tv = tipo(tira(d.get('type', '"REG_DWORD"')))
    vv = tira(d.get('value', ''))
    ap = 'remover valor' if d.get('value') in (None, '$null') or 'delete' in d else 'definir'
    so = ' '.join(k + ' ' + d[k] for k in ('min_version', 'max_version') if k in d)
    out.append(dict(arquivo='bin/apply-registry.ps1', linha=x['l'], grupo=' + '.join(ops), nome=' + '.join(ops), condicao='', definido_em='', padrao='opção do guia', sentido='aplicar', so=so, tipo='registro', acao=ap, chave=chave(x['k']), valor=x['v'], tipo_valor=tv, dado=dado(vv, tv) if ap == 'definir' else ''))
juntar(R, out, 'tabela')
R = 'FR33THYFR33THY__Ultimate'
out = []
for rel in arquivos(R):
    if not rel.lower().endswith('.ps1'): continue
    for i, l in enumerate(ler(REPOS + '/' + R + '/' + rel).split('\n')):
        m = re.match(r"^\s*'cmd /c \"(.*)\"',?\s*$", l.rstrip('\r'))
        if m:
            for x in shell_linhas(m.group(1).replace('`"', '"')):
                out.append(dict(arquivo=rel, linha=i + 1, grupo=rel.split('/')[-1][:-4], nome=rel.split('/')[-1][:-4], condicao='', definido_em='', padrao='', sentido='aplicar', **x))
juntar(R, out, 'texto')
