import sys
sys.path.insert(0, '/home/claude/auditoria/ferramentas')
from motor import *
from comum import *
R = 'meetrevision__revision-tool'
B = REPOS + '/' + R + '/'
def args(t, i):
    prof = 0; j = i; ini = i + 1; a = []
    while j < len(t):
        c = t[j]
        if c in '"\'':
            cru = t[j - 1] == 'r'
            tri = t[j:j + 3] in ("'''", '"""')
            f = t[j:j + 3] if tri else c
            j += len(f)
            while t[j:j + len(f)] != f:
                j += 2 if (t[j] == '\\' and not cru) else 1
            j += len(f)
            continue
        if c in '([{': prof += 1
        elif c in ')]}':
            prof -= 1
            if prof == 0:
                a.append(t[ini:j].strip()); return [x for x in a if x], j
        elif c == ',' and prof == 1:
            a.append(t[ini:j].strip()); ini = j + 1
        j += 1
    return a, j
def val(e):
    e = e.strip()
    m = re.fullmatch(r"(r)?('''|\"\"\"|'|\")(.*)\2", e, re.S)
    if m:
        return m.group(3) if m.group(1) else m.group(3).replace('\\\\', '\\')
    if re.fullmatch(r'-?\d+|0x[0-9a-fA-F]+', e):
        return str(int(e, 0))
    return '⟨' + ' '.join(e.split())[:80] + '⟩'
H = {'localMachine': 'HKLM', 'currentUser': 'HKCU', 'classesRoot': 'HKCR', 'allUsers': 'HKU', 'LOCAL_MACHINE': 'HKLM', 'CURRENT_USER': 'HKCU', 'USERS': 'HKU', 'CLASSES_ROOT': 'HKCR'}
out = []; frag = []
for rel in arquivos(R):
    if not rel.endswith('.dart') or not rel.startswith('src/lib') or rel.endswith('win_registry_service.dart'):
        continue
    t = re.sub(r'(?m)(?:^\s*///?.*|(?<=[,;({ ])//[^\'"\n]*)$', '', ler(B + rel))
    def fn(p):
        x = [m for m in re.finditer(r'(?m)^\s*(?:Future<[^\n{]*?>|void|bool|FutureOr<[^\n{]*?>)\s+(?:get\s+)?(\w+)\s*(?:\([^{;]*?\))?\s*(?:async\s*)?(?:\{|=>)', t[:p])]
        return x[-1].group(1) if x else ''
    for m in re.finditer(r'WinRegistryService\.(writeRegistryValue|deleteValue|deleteKey|createKey|unhidePageVisibilitySettings|hidePageVisibilitySettings)\s*(?:<[^>]*>)?\s*\(', t):
        a, _ = args(t, m.end() - 1)
        f = fn(m.start())
        base = dict(arquivo=rel, linha=linha_de(t, m.start()), grupo=f, nome=f, condicao='', definido_em='', padrao='escolha do usuário', sentido='desfazer' if f.lower().startswith('enable') and 'mitig' in f.lower() else 'aplicar')
        k = re.sub(r'.*\.', '', a[0]) if a else ''
        ch = H.get(k, k) + '\\' + (val(a[1]) if len(a) > 1 else '')
        if m.group(1) == 'writeRegistryValue' and len(a) > 3:
            v = val(a[3]); out.append(dict(base, tipo='registro', acao='definir', chave=chave(ch), valor=val(a[2]), tipo_valor='DWORD' if v.isdigit() and not a[3].strip().startswith(("'", '"', "r'")) else 'SZ', dado=v))
        elif m.group(1) == 'deleteValue' and len(a) > 2:
            out.append(dict(base, tipo='registro', acao='remover valor', chave=chave(ch), valor=val(a[2]), tipo_valor='', dado=''))
        else:
            out.append(dict(base, tipo='registro', acao=m.group(1), chave=chave(ch), valor='', tipo_valor='', dado=''))
    for m in re.finditer(r'\b(runPSCommand|Process\.run|Process\.start|shell\.run|run)\s*\(', t):
        a, _ = args(t, m.end() - 1)
        if not a: continue
        f = fn(m.start()); s = val(a[0])
        base = dict(arquivo=rel, linha=linha_de(t, m.start()), grupo=f, nome=f, condicao='', definido_em='', padrao='escolha do usuário', sentido='aplicar')
        if m.group(1) == 'runPSCommand':
            frag.append(dict(texto=s, rel=rel, base=linha_de(t, m.start()) - 1, extra=dict(grupo=f, nome=f, padrao='escolha do usuário', sentido='aplicar')))
        else:
            lst = re.findall(r"r?'([^']*)'|r?\"([^\"]*)\"", a[1]) if len(a) > 1 else []
            linha = s + ' ' + ' '.join(('"%s"' % (x or y) if ' ' in (x or y) else (x or y)) for x, y in lst)
            for l in linha.split('\n'):
                for r in shell_linhas(l): out.append(dict(base, **r))
    for m in re.finditer(r"(?s)r?'''(.*?)'''", t):
        for i, l in enumerate(m.group(1).split('\n')):
            for r in shell_linhas(l): out.append(dict(arquivo=rel, linha=linha_de(t, m.start()) + i, grupo=fn(m.start()), nome=fn(m.start()), condicao='', definido_em='', padrao='escolha do usuário', sentido='aplicar', **r))
    for m in re.finditer(r'https?://[^\s\'"\\<>]+', t):
        out.append(dict(arquivo=rel, linha=linha_de(t, m.start()), grupo=fn(m.start()), nome='', condicao='', definido_em='', padrao='', sentido='aplicar', tipo='endereço de rede no código', acao='referência', chave=m.group(0), valor='', tipo_valor='', dado=''))
out += ps_linhas(frag) if frag else []
print(R, gravar(R, out))
