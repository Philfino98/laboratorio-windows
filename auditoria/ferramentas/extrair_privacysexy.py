import sys, yaml
sys.path.insert(0, '/home/claude/auditoria/ferramentas')
from motor import *
from comum import *
R = 'undergroundwires__privacy.sexy'
B = REPOS + '/' + R + '/'
ARQ = 'src/application/collections/windows.yaml'
txt = ler(B + ARQ)
linhas_ = txt.split('\n')
D = yaml.load(txt, Loader=yaml.CSafeLoader)
F = {f['name']: f for f in D['functions']}
TOK = re.compile(r'\{\{\s*(.*?)\s*\}\}', re.S)
ANINHADO = '{{ . {{ with $elevateToTrustedInstaller }} | inlinePowershell {{ end }} }}'
def modelo(s, p, ponto=None):
    if not isinstance(s, str):
        return s
    s = s.replace(ANINHADO, '{{ $setupCode }}')
    pos = 0
    def corre(parar):
        nonlocal pos
        o = ''
        while True:
            m = TOK.search(s, pos)
            if not m:
                o += s[pos:]
                pos = len(s)
                return o
            o += s[pos:m.start()]
            pos = m.end()
            e = m.group(1)
            if e == 'end':
                return o
            w = re.match(r'with\s+\$(\w+)', e)
            if w:
                v = p.get(w.group(1))
                ini = pos
                pilha.append(v)
                c = corre(True)
                pilha.pop()
                if v not in (None, '', False):
                    o += c
                continue
            q = e.split('|')[0].strip()
            if q == '.':
                o += str(pilha[-1]) if pilha and pilha[-1] is not None else ''
            elif q.startswith('$'):
                v = p.get(q[1:])
                o += '' if v is None else str(v)
    pilha = []
    return corre(False)
def loc(nome, ini=0):
    return ini
PRIM = {'SetRegistryValue', 'CreateRegistryKey', 'DeleteRegistryKey', 'DisableService', 'DisableServiceInRegistry', 'DisablePerUserService', 'StopService', 'StartService', 'DisableScheduledTask', 'UninstallStoreApp', 'UninstallNonRemovableStoreApp', 'UninstallNonRemovableStoreAppWithCleanup', 'SetMpPreference', 'BlockViaHostsFile', 'DisableWindowsFeature', 'UninstallCapability', 'SoftDeleteFiles', 'DeleteFiles', 'DeleteDirectory', 'ClearDirectoryContents', 'DeleteGlob', 'TerminateExecutableOnLaunch', 'TerminateRunningProcess', 'ShowMessage', 'Comment', 'ShowExplorerRestartSuggestion', 'ShowComputerRestartSuggestion', 'ShowChromeRestartSuggestion', 'ShowEdgeRestartSuggestion', 'BlockExecutablesFromRunningViaShell', 'CreatePlaceholderFile', 'RunPowerShell', 'RunInlineCode', 'RunPowerShellWithSetup', 'RunPowerShellWithOptionalElevation', 'RunPowerShellWithWindowsVersionConstraints', 'RunPowerShellWithSameCodeAndRevertCode', 'SetVsCodeSetting', 'SetJsonPropertyValue', 'IterateGlob', 'DeleteFilesFromFirefoxProfiles', 'RemoveShortcutFiles', 'ClearStoreAppDataBeforeUninstallation', 'ClearStoreAppDataAfterUninstallation'}
out = []; frag = []
def n1(d):
    return {'1': '1'}
def linha_prim(fn, p, base):
    so = ' '.join(x for x in (('mín ' + p['minimumWindowsVersion']) if p.get('minimumWindowsVersion') else '', ('máx ' + p['maximumWindowsVersion']) if p.get('maximumWindowsVersion') else '') if x)
    b = dict(base, so=so or 'W10 e W11')
    g = p.get
    if fn == 'SetRegistryValue':
        t = tipo(g('dataType'))
        orig = dado(g('dataOnRevert'), t) if g('dataOnRevert') not in (None, '') else ('ausente' if g('deleteOnRevert') else '')
        return [dict(b, tipo='registro', acao='definir', chave=chave(g('keyPath')), valor=g('valueName'), tipo_valor=t, dado=dado(g('data'), t), original=orig, desfaz='sim' if orig else 'não declarado', nota='como TrustedInstaller' if g('elevateToTrustedInstaller') else '')]
    if fn in ('CreateRegistryKey', 'DeleteRegistryKey'):
        return [dict(b, tipo='registro', acao='criar chave' if fn[0] == 'C' else 'remover chave', chave=chave(g('keyPath')), valor='', tipo_valor='', dado='')]
    if fn in ('DisableService', 'DisableServiceInRegistry', 'DisablePerUserService'):
        return [dict(b, tipo='serviço', acao='desativado', chave=g('serviceName'), valor='', tipo_valor='', dado='', original=MODO.get(str(g('defaultStartupMode')).lower(), g('defaultStartupMode')), desfaz='sim')]
    if fn in ('StopService', 'StartService'):
        return [dict(b, tipo='serviço', acao='parar' if fn[2] == 'o' else 'iniciar', chave=g('serviceName'), valor='', tipo_valor='', dado='')]
    if fn == 'DisableScheduledTask':
        return [dict(b, tipo='tarefa', acao='desativar', chave=str(g('taskPathPattern')) + str(g('taskNamePattern')), valor='', tipo_valor='', dado='', desfaz='sim')]
    if fn.startswith('Uninstall') and 'Capability' not in fn:
        return [dict(b, tipo='aplicativo', acao='remover', chave=g('packageName'), valor='', tipo_valor='', dado='app não removível' if 'NonRemovable' in fn else '')]
    if fn == 'UninstallCapability':
        return [dict(b, tipo='componente do Windows', acao='remover', chave=g('capabilityName'), valor='', tipo_valor='', dado='')]
    if fn == 'SetMpPreference':
        return [dict(b, tipo='Defender', acao='definir', chave=g('property'), valor='', tipo_valor='', dado=g('value'), original=g('default') or '', desfaz='sim')]
    if fn == 'BlockViaHostsFile':
        return [dict(b, tipo='hosts', acao='bloquear', chave=g('domain'), valor='', tipo_valor='', dado='')]
    if fn == 'DisableWindowsFeature':
        return [dict(b, tipo='recurso do Windows', acao='desativar', chave=g('featureName'), valor='', tipo_valor='', dado='', original='desativado' if g('disabledByDefault') else 'ativado')]
    if fn == 'SoftDeleteFiles':
        return [dict(b, tipo='arquivo', acao='renomear (.OLD)', chave=g('fileGlob'), valor='', tipo_valor='', dado='', nota='como TrustedInstaller' if g('elevateToTrustedInstaller') else '')]
    if fn in ('DeleteFiles', 'DeleteDirectory', 'ClearDirectoryContents', 'DeleteGlob', 'DeleteFilesFromFirefoxProfiles'):
        return [dict(b, tipo='arquivo', acao='apagar', chave=g('fileGlob') or g('directoryGlob') or g('pathGlob'), valor='', tipo_valor='', dado='')]
    if fn == 'TerminateExecutableOnLaunch':
        return [dict(b, tipo='processo', acao='impedir de abrir (IFEO)', chave=g('executableNameWithExtension'), valor='', tipo_valor='', dado='')]
    if fn == 'TerminateRunningProcess':
        return [dict(b, tipo='processo', acao='encerrar', chave=g('executableNameWithExtension'), valor='', tipo_valor='', dado='')]
    if fn == 'BlockExecutablesFromRunningViaShell':
        return [dict(b, tipo='processo', acao='impedir de abrir (DisallowRun)', chave=g('executableNameWithExtension'), valor='', tipo_valor='', dado='')]
    if fn in ('SetVsCodeSetting', 'SetJsonPropertyValue'):
        return [dict(b, tipo='arquivo', acao='editar configuração', chave=g('settingName') or g('jsonFilePath'), valor=g('propertyKey') or '', tipo_valor='', dado=g('powerShellValueExpression') or '')]
    if fn == 'IterateGlob':
        return [dict(b, tipo='arquivo', acao='percorrer e alterar', chave=g('pathGlob'), valor='', tipo_valor='', dado='')]
    if fn == 'CreatePlaceholderFile':
        return [dict(b, tipo='arquivo', acao='criar bloqueio', chave=g('placeholderFilePath'), valor='', tipo_valor='', dado='')]
    if fn == 'RunInlineCode':
        rs = []
        for c, s in ((g('code'), 'aplicar'), (g('revertCode'), 'desfazer')):
            if c:
                for r in bat_linhas(ARQ, str(c), dict(base, so=b['so'], sentido=s)):
                    r['linha'] = base['linha']
                    rs.append(r)
        return rs
    if fn.startswith('RunPowerShell'):
        for c, s in ((g('code'), 'aplicar'), (g('revertCode'), 'desfazer')):
            if c:
                frag.append(dict(texto=str(g('setupCode') or '') + '\n' + str(c), rel=ARQ, base=0, extra=dict({k: v for k, v in base.items() if k != 'arquivo'}, so=b['so'], sentido=s)))
        return []
    return []
def chamar(c, p, base, prof=0):
    for x in (c if isinstance(c, list) else [c]):
        fn = x['function']
        q = {}
        for k, v in (x.get('parameters') or {}).items():
            r = modelo(v, p) if isinstance(v, str) else v
            if isinstance(r, bool):
                r = 'true' if r else ''
            q[k] = r
        if fn in PRIM:
            out.extend(linha_prim(fn, q, base))
            continue
        f = F[fn]
        if 'call' in f:
            chamar(f['call'], q, base, prof + 1)
        else:
            out.extend(linha_prim('RunInlineCode', dict(code=modelo(f.get('code'), q), revertCode=modelo(f.get('revertCode'), q)), base))
busca = [0]
def andar(a, cam):
    for x in a:
        if 'children' in x:
            andar(x['children'], cam + [x['category']])
            continue
        pad = re.compile(r'^\s*-?\s*name:\s*["\']?' + re.escape(x['name'][:50]))
        l = next((i for i in range(busca[0], len(linhas_)) if pad.match(linhas_[i])), None)
        if l is None:
            l = next((i for i in range(len(linhas_)) if x['name'][:40] in linhas_[i]), 0)
        busca[0] = l
        rec = x.get('recommend')
        base = dict(arquivo=ARQ, linha=l + 1, grupo=x['name'], nome=x['name'], categoria_origem=' > '.join(cam), condicao='', definido_em='', padrao={'standard': 'nível Padrão', 'strict': 'nível Estrito'}.get(rec, 'só em Tudo'), sentido='aplicar', descricao=re.sub(r'\s+', ' ', (x['docs'] if isinstance(x.get('docs'), str) else ' '.join(x.get('docs') or [])))[:600])
        if 'call' in x:
            chamar(x['call'], {}, base)
        else:
            out.extend(linha_prim('RunInlineCode', dict(code=x.get('code'), revertCode=x.get('revertCode')), base))
andar(D['actions'], [])
for r in ps_linhas(frag):
    r['linha'] = r.get('linha')
    out.append(r)
print(R, gravar(R, out), 'fragmentos', len(frag))
