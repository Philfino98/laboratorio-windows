import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

sys.path.insert(0, '/home/claude/auditoria/ferramentas')
from comum import (REPOS, REDE, URL, arquivos, blocos_reg, chave, comando, dado, ler, tipo, MODO)

PWSH = '/home/claude/ferramentas/pwsh/pwsh'
EH_REG = re.compile(r'^(HK(LM|CU|CR|U|CC)\b|HKEY_|Registry::|Microsoft\.PowerShell\.Core\\Registry::|HKUD?\b)', re.I)


def ps_rodar(itens):
    """itens: dicts com texto ou caminho, rel, base (linha somada) e extra (campos fixos)."""
    d = tempfile.mkdtemp(prefix='ps_')
    mapa = {}
    with open(d + '/lista.jsonl', 'w', encoding='utf-8') as f:
        for i, it in enumerate(itens):
            rot = '%05d' % i
            cam = it.get('caminho')
            if cam is None:
                cam = d + '/' + rot + '.ps1'
                with open(cam, 'w', encoding='utf-8') as g:
                    g.write(it['texto'])
            mapa[rot] = it
            f.write(json.dumps(dict(caminho=cam, rel=rot)) + '\n')
    r = subprocess.run([PWSH, '-NoProfile', '-NonInteractive', '-File', '/home/claude/auditoria/ferramentas/ps_extrair.ps1', '-Lista', d + '/lista.jsonl', '-Saida', d + '/s.jsonl'], capture_output=True, text=True, cwd='/tmp', env=dict(os.environ, POWERSHELL_TELEMETRY_OPTOUT='1', POWERSHELL_UPDATECHECK='Off'))
    if r.stderr.strip():
        print('   aviso ps:', r.stderr.strip()[:1500])
    oc = []
    for l in open(d + '/s.jsonl', encoding='utf-8'):
        j = json.loads(l)
        it = mapa[j['arquivo']]
        j['arquivo'] = it['rel']
        j['linha'] = (j.get('linha') or 1) + it.get('base', 0)
        if j.get('definido_em'):
            a, b = j['definido_em'].rsplit(':', 1)
            j['definido_em'] = mapa[a]['rel'] + ':' + str(int(b) + mapa[a].get('base', 0)) if a in mapa else ''
        j['_extra'] = it.get('extra', {})
        oc.append(j)
    shutil.rmtree(d)
    return oc


def lista(v):
    if v is None:
        return ['']
    if isinstance(v, list):
        return v or ['']
    return [v]


def novo(tipo_, acao, chave_, valor='', tv='', d=''):
    return dict(tipo=tipo_, acao=acao, chave=str(chave_), valor=str(valor), tipo_valor=tv, dado=d)


ENV_REL = re.compile(r'(?i)(system32|syswow64|\\windows|%systemroot%|%windir%|hosts|startup|program files|%programfiles|%programdata%|%localappdata%|%appdata%|winsxs|\.exe|\.dll|\.sys|onedrive|edge)')


def cmdlet_linhas(j):
    n = j['nome']
    p = j.get('p') or {}
    ap = j.get('antesp') or {}
    antes = j.get('antes') or ''
    out = []

    def nomes(*ks):
        for k in ks:
            if p.get(k) not in (None, '', True):
                return [str(x) for x in lista(p[k])]
        for k in ks:
            if ap.get(k) not in (None, '', True):
                return [str(x) for x in lista(ap[k])]
        return ['⟨' + (antes or 'não resolvido') + '⟩']

    if n in ('set-itemproperty', 'new-itemproperty', 'remove-itemproperty', 'clear-itemproperty', 'rename-itemproperty'):
        for cam in nomes('path'):
            if not EH_REG.match(cam) and '⟨' not in cam:
                if n == 'set-itemproperty':
                    out.append(novo('arquivo', 'alterar atributo', cam, p.get('name', ''), '', str(p.get('value', ''))))
                continue
            for nm in [str(x) for x in lista(p.get('name'))]:
                if n == 'remove-itemproperty':
                    out.append(novo('registro', 'remover valor', chave(cam), nm))
                elif n == 'clear-itemproperty':
                    out.append(novo('registro', 'limpar valor', chave(cam), nm))
                elif n == 'rename-itemproperty':
                    out.append(novo('registro', 'renomear valor', chave(cam), nm, '', str(p.get('newname', ''))))
                else:
                    t = tipo(p.get('propertytype'))
                    v = p.get('value')
                    if not t:
                        t = 'DWORD' if isinstance(v, int) and not isinstance(v, bool) else ('SZ' if isinstance(v, str) else '')
                    if t == 'BINARY' and isinstance(v, list):
                        try:
                            v = ''.join('%02x' % (int(x, 16) if isinstance(x, str) and x.lower().startswith('0x') else int(x)) for x in v)
                        except ValueError:
                            v = ','.join(map(str, v))
                    out.append(novo('registro', 'definir', chave(cam), nm if nm not in ('(Default)', '(default)', '@') else '(padrão)', t, dado(v, t)))
        return out
    if n in ('new-item', 'remove-item', 'set-item', 'rename-item', 'move-item', 'copy-item'):
        for cam in nomes('path'):
            nm = p.get('name')
            if EH_REG.match(cam):
                k = chave(cam + ('\\' + str(nm) if nm and n == 'new-item' else ''))
                if n == 'new-item':
                    out.append(novo('registro', 'criar chave', k))
                    if p.get('value') not in (None, True):
                        out.append(novo('registro', 'definir', k, '(padrão)', 'SZ', str(p.get('value'))))
                elif n == 'remove-item':
                    out.append(novo('registro', 'remover chave', k))
                elif n == 'set-item':
                    out.append(novo('registro', 'definir', k, '(padrão)', 'SZ', str(p.get('value', ''))))
                elif n in ('rename-item', 'move-item', 'copy-item'):
                    out.append(novo('registro', n, k, '', '', str(p.get('newname') or p.get('destination') or '')))
            elif re.match(r'(?i)^(function|env|variable|alias|cert|wsman):', cam):
                continue
            elif n == 'remove-item':
                if cam.startswith('⟨') and antes and not ap:
                    cam = '⟨' + antes[:200] + '⟩'
                out.append(novo('arquivo', 'apagar', cam))
            elif n in ('rename-item', 'move-item') and ENV_REL.search(cam):
                out.append(novo('arquivo', 'renomear ou mover', cam, '', '', str(p.get('newname') or p.get('destination') or '')))
            elif n == 'copy-item' and re.search(r'(?i)system32|syswow64|startup|\\windows\\', str(p.get('destination') or '')):
                out.append(novo('arquivo', 'copiar para pasta do sistema', cam, '', '', str(p.get('destination'))))
        return out
    if n.endswith('-service'):
        for s in nomes('name', 'inputobject', 'displayname'):
            if n == 'set-service':
                st = p.get('startuptype')
                if st not in (None, True):
                    out.append(novo('serviço', MODO.get(str(st).lower(), str(st)), s))
                if p.get('status') not in (None, True):
                    out.append(novo('serviço', {'stopped': 'parar', 'running': 'iniciar'}.get(str(p['status']).lower(), str(p['status'])), s))
            else:
                out.append(novo('serviço', {'stop-service': 'parar', 'start-service': 'iniciar', 'restart-service': 'reiniciar', 'remove-service': 'excluir', 'suspend-service': 'pausar', 'new-service': 'criar'}[n], s, '', '', str(p.get('binarypathname') or '')))
        return out
    if n.endswith('-scheduledtask'):
        tn = nomes('taskname', 'inputobject')
        tp = p.get('taskpath') or ap.get('taskpath') or ''
        ac = {'disable': 'desativar', 'enable': 'ativar', 'unregister': 'excluir', 'register': 'criar', 'set': 'alterar', 'stop': 'encerrar', 'start': 'executar'}[n.split('-')[0]]
        for t in tn:
            full = t if t.startswith('\\') or not tp or t.startswith('⟨') and not tp else str(tp).rstrip('\\') + '\\' + t
            out.append(novo('tarefa', ac, full))
        return out
    if n == 'remove-appxpackage':
        return [novo('aplicativo', 'remover', a, '', '', 'todos os usuários' if p.get('allusers') or 'allusers' in antes.lower() else '') for a in nomes('package', 'name')]
    if n == 'remove-appxprovisionedpackage':
        return [novo('aplicativo', 'remover provisionado', a) for a in nomes('packagename', 'name')]
    if n == 'add-appxpackage':
        return [novo('aplicativo', 'instalar ou registrar', a) for a in nomes('path', 'name')]
    if n in ('disable-windowsoptionalfeature', 'enable-windowsoptionalfeature', 'uninstall-windowsfeature'):
        return [novo('recurso do Windows', 'desativar' if n[0] in 'du' else 'ativar', a) for a in nomes('featurename', 'name')]
    if n in ('remove-windowscapability', 'add-windowscapability', 'remove-windowspackage'):
        return [novo('componente do Windows', 'adicionar' if n[0] == 'a' else 'remover', a) for a in nomes('name', 'packagename')]
    if n in ('set-mppreference', 'add-mppreference', 'remove-mppreference'):
        for k, v in p.items():
            if k in ('force', 'erroraction', 'ea', 'whatif', 'warningaction'):
                continue
            out.append(novo('Defender', n.split('-')[0].replace('set', 'definir').replace('add', 'adicionar').replace('remove', 'remover'), k, '', '', dado(v)))
        return out
    if n in ('disable-mmagent', 'enable-mmagent', 'set-mmagent'):
        ks = [k for k in p if k not in ('erroraction', 'ea')]
        return [novo('memória (MMAgent)', n.split('-')[0].replace('disable', 'desativar').replace('enable', 'ativar').replace('set', 'definir'), k, '', '', dado(p[k]) if p[k] is not True else '') for k in ks] or [novo('memória (MMAgent)', n, '(tudo)')]
    if n in ('invoke-webrequest', 'invoke-restmethod', 'start-bitstransfer'):
        u = nomes('uri', 'source', 'url')
        return [novo('rede: download ou requisição', n, x, '', '', str(p.get('outfile') or p.get('destination') or '')) for x in u]
    if n in ('install-module', 'install-package', 'install-script', 'install-packageprovider'):
        return [novo('rede: download ou requisição', n, x) for x in nomes('name')]
    if n in ('set-content', 'add-content', 'out-file'):
        for cam in nomes('path', 'filepath'):
            if re.search(r'(?i)(system32|syswow64|hosts|startup|\\windows\\|%systemroot%)', cam):
                out.append(novo('arquivo', 'gravar', cam))
        return out
    if n == 'stop-process':
        return [novo('processo', 'encerrar', x) for x in nomes('name', 'processname', 'id', 'inputobject')]
    if n == 'invoke-expression':
        return [novo('execução dinâmica', 'Invoke-Expression', str(p.get('command') or antes or '')[:300])]
    if re.match(r'^(set|enable|disable|new|remove|reset|clear|rename)-(net|dnsclient|smb)', n):
        return [novo('rede (PowerShell)', n, '; '.join('%s=%s' % (k, dado(v)) for k, v in p.items() if k not in ('erroraction', 'ea', 'confirm')) or antes, '', '', antes if p else '')]
    if n in ('set-ciminstance', 'set-wmiinstance', 'new-ciminstance', 'remove-ciminstance', 'invoke-cimmethod', 'invoke-wmimethod', 'remove-wmiobject'):
        return [novo('CIM/WMI', n, json.dumps({k: v for k, v in p.items() if k not in ('erroraction', 'ea')}, ensure_ascii=False)[:400], '', '', antes[:200])]
    return [novo('sistema (PowerShell)', n, json.dumps({k: v for k, v in p.items() if k not in ('erroraction', 'ea', 'force', 'confirm')}, ensure_ascii=False)[:400], '', '', antes[:200])]


def dividir(texto):
    """Divide uma linha de shell em comandos, fora de aspas."""
    partes = []
    atual = ''
    asp = False
    i = 0
    while i < len(texto):
        c = texto[i]
        if c == '^' and i + 1 < len(texto):
            atual += texto[i:i + 2]
            i += 2
            continue
        if c == '"':
            asp = not asp
        if not asp and c in '&|':
            partes.append(atual)
            atual = ''
            while i < len(texto) and texto[i] in '&|':
                i += 1
            continue
        atual += c
        i += 1
    partes.append(atual)
    return [x.strip() for x in partes if x.strip()]


PREFIXO = re.compile(r'^\s*(?:@|\(|call\s+|start\s+(?:""\s*)?(?:/\w+\s+)*|(?:"?[^"\s]*(?:nsudo|nsudolc|minsudo|powerrun|psexec(?:64)?|trustedinstaller|superUser(?:64)?|launcher)[^"\s]*"?)\s+(?:[-/][\w:]+\s+)*)', re.I)


def shell_linhas(texto, prof=0):
    out = []
    for c in dividir(texto):
        for _ in range(4):
            m = PREFIXO.match(c)
            if not m or not m.group(0):
                break
            c = c[m.end():]
        c = c.strip().rstrip(')').strip() if c.count('(') < c.count(')') else c.strip()
        m = re.match(r'^"?(?:[^"\s]*\\)?cmd(?:\.exe)?"?\s+(?:/\w+\s+)*/[ck]\s*(.*)$', c, re.I | re.S)
        if m and prof < 4:
            d = m.group(1).strip()
            if d.startswith('"') and d.endswith('"'):
                d = d[1:-1]
            d = d.replace('\\"', '"')
            out += shell_linhas(d, prof + 1)
            continue
        out += comando(c)
        if REDE.search(c):
            u = URL.findall(c)
            for x in u or ['']:
                out.append(novo('rede: download ou requisição', REDE.search(c).group(0).split()[0].lower(), x or c[:200]))
    return out


def ps_linhas(itens):
    out = []
    generico = []
    for j in ps_rodar(itens):
        k = j['k']
        base = dict(arquivo=j['arquivo'], linha=j['linha'], grupo=j.get('funcao') or '', condicao=' > '.join(j.get('cond') or []), definido_em=j.get('definido_em') or '')
        rs = []
        if k == 'cmdlet':
            rs = cmdlet_linhas(j)
        elif k == 'nativo':
            t = j['texto']
            rs = shell_linhas(t)
            if not rs:
                m = re.match(r'^"?(?:[^"\s]*\\)?([\w.-]+?)(?:\.exe)?"?(?:\s|$)', t)
                b = (m.group(1) if m else '').lower()
                if b in ('regedit', 'msiexec', 'rundll32', 'usoclient', 'sfc', 'robocopy', 'xcopy', 'copy', 'mklink', 'attrib', 'shutdown', 'regini', 'chkdsk', 'wsreset') or (j.get('via') and re.search(r'\.(exe|msi|ps1|bat|cmd|reg)\b', t, re.I)):
                    rs = [novo('execução de programa', b or 'programa', t[:400])]
        elif k == 'metodo':
            a = j.get('a') or []
            nm = j['nome']
            alvo = str(j.get('alvo') or '')
            if nm == 'SetValue' and 'Registry' in alvo and len(a) >= 3:
                rs = [novo('registro', 'definir', chave(a[0]), a[1] or '(padrão)', tipo(a[3]) if len(a) > 3 else '', dado(a[2], tipo(a[3]) if len(a) > 3 else ''))]
            elif nm in ('SetValue', 'DeleteValue', 'DeleteSubKey', 'DeleteSubKeyTree', 'CreateSubKey'):
                rs = [novo('registro', {'SetValue': 'definir', 'DeleteValue': 'remover valor', 'CreateSubKey': 'criar chave'}.get(nm, 'remover chave'), '⟨' + alvo.strip('⟨⟩') + '⟩', a[0] if a and nm in ('SetValue', 'DeleteValue') else '', tipo(a[2]) if len(a) > 2 else '', dado(a[1]) if nm == 'SetValue' and len(a) > 1 else (str(a[0]) if a else ''))]
            elif nm.startswith(('Download', 'Get')):
                rs = [novo('rede: download ou requisição', nm, a[0] if a else alvo, '', '', str(a[1]) if len(a) > 1 else '')]
            elif nm.startswith(('Write', 'Append')):
                if a and re.search(r'(?i)(system32|syswow64|hosts|startup|\\windows\\|%systemroot%)', str(a[0])):
                    rs = [novo('arquivo', 'gravar', a[0])]
            else:
                rs = [novo('permissão', nm, alvo, '', '', ' '.join(map(str, a))[:200])]
        elif k == 'texto':
            t = j['texto']
            for r in blocos_reg(t):
                r['linha'] = j['linha'] + r['linha'] - 1
                rs.append(r)
            if not rs or re.search(r'(?im)^\s*@?reg(\.exe)?\s+(add|delete)', t):
                for i, l in enumerate(t.split('\n')):
                    for r in shell_linhas(l):
                        r['linha'] = j['linha'] + i
                        rs.append(r)
        elif k == 'erro_sintaxe':
            rs = [novo('aviso da análise', 'erro de sintaxe', j.get('texto', '')[:200])]
        for r in rs:
            x = dict(base)
            x.update(r)
            for a, b in j.get('_extra', {}).items():
                if a == 'grupo' and x.get('grupo'):
                    x['condicao'] = ('função ' + x['grupo'] + (' > ' + x['condicao'] if x['condicao'] else ''))
                x[a] = b
            if '⟨$' in x['chave'] and x['tipo'] in ('registro', 'serviço', 'tarefa', 'arquivo') and re.match(r'^⟨\$[^⟩]*⟩$', x['chave']):
                x['generico'] = True
            out.append(x)
    return out


def bat_linhas(rel, texto, extra=None):
    """Interpreta .bat/.cmd: variáveis simples, laços for com lista, blocos e rótulos."""
    linhas = texto.split('\n')
    juntas = []
    i = 0
    while i < len(linhas):
        l = linhas[i]
        n = i + 1
        while l.rstrip().endswith('^') and i + 1 < len(linhas):
            i += 1
            l = l.rstrip()[:-1] + ' ' + linhas[i].strip()
        juntas.append((n, l))
        i += 1
    out = []
    frag = []
    var = {}
    rotulo = ['']
    cond = []

    def exp(s, loc):
        for a, b in loc.items():
            s = re.sub(r'%%~?[a-z]*' + re.escape(a) + r'(?![A-Za-z])', lambda m: b, s)
        for _ in range(3):
            s2 = re.sub(r'%([^%\s:]+)%', lambda m: var.get(m.group(1).lower(), m.group(0)), s)
            s2 = re.sub(r'!([^!\s:]+)!', lambda m: var.get(m.group(1).lower(), m.group(0)), s2)
            if s2 == s:
                break
            s = s2
        return s

    def emitir(n, s):
        for r in shell_linhas(s):
            x = dict(arquivo=rel, linha=n, grupo=rotulo[0], condicao=' > '.join(cond), definido_em='')
            x.update(r)
            x.update(extra or {})
            out.append(x)
        for m in re.finditer(r'(?i)\b(?:powershell|pwsh)(?:\.exe)?"?\s+(.*)$', s, re.S):
            a = m.group(1)
            c = re.search(r'(?is)(?:-(?:c|command)\s+)(.+)$', a)
            cod = c.group(1) if c else (a if not re.match(r'(?i)^-(file|f|enc|encodedcommand|e)\b', a.strip()) else '')
            cod = re.sub(r'(?i)^(?:-(?:nop|noprofile|noni|noninteractive|nologo|sta|mta)\s+|-(?:ep|ex|exec|executionpolicy|w|windowstyle)\s+\w+\s+|-(?:c|command)\s+)+', '', cod.strip())
            cod = cod.strip()
            if cod.startswith('"'):
                fim = cod.rfind('"')
                cod = cod[1:fim] if fim > 0 else cod[1:]
            cod = cod.replace('\\"', '"').replace('""', '"').strip()
            if cod.startswith('&') and '{' in cod:
                cod = cod[cod.index('{') + 1:]
                cod = cod[:cod.rindex('}')] if '}' in cod else cod
            if cod and not re.match(r'(?i)^-(file|f)\b', cod):
                frag.append(dict(texto=cod, rel=rel, base=n - 1, extra=dict(extra or {}, grupo=rotulo[0]), cond=' > '.join(cond)))

    def corpo(ls, loc, prof=0):
        j = 0
        while j < len(ls):
            n, l = ls[j]
            j += 1
            s = l.strip()
            if not s or re.match(r'(?i)^@?\s*(rem\b|::)', s):
                continue
            if s.startswith(':') and not s.startswith('::'):
                rotulo[0] = s[1:].split()[0] if s[1:].split() else ''
                continue
            m = re.match(r'(?i)^@?\s*set\s+(?:/a\s+)?"?([^=\s"/][^="]*)=(.*?)"?\s*$', s)
            if m and not re.match(r'(?i)^@?\s*set\s+/p', s):
                var[m.group(1).strip().lower()] = exp(m.group(2), loc)
                continue
            m = re.match(r'(?i)^@?\s*\(?\s*for\s+(/f\s+(?:"[^"]*"\s+)?|/l\s+|/r\s+(?:"[^"]*"\s+)?|/d\s+)?%%~?(\w)\s+in\s*\((.*?)\)\s*do\s*(.*)$', s, re.S)
            if not m:
                m2 = re.match(r'(?i)^@?\s*for\s+(/\w+\s+)?%%~?(\w)\s+in\s*\(\s*$', s)
                if m2:
                    itens = []
                    while j < len(ls) and not re.match(r'(?i)^\s*\)\s*do\b', ls[j][1]):
                        itens.append(ls[j][1].strip())
                        j += 1
                    resto = re.sub(r'(?i)^\s*\)\s*do\s*', '', ls[j][1].strip()) if j < len(ls) else ''
                    j += 1
                    m = re.match(r'(?s)()(\w)\x00(.*)\x00(.*)$', m2.group(2) + '\x00' + ' '.join(itens) + '\x00' + resto)
            if m:
                fl, v, conj, resto = (m.group(1) or '').strip().lower(), m.group(2), exp(m.group(3), loc), m.group(4).strip()
                bloco = []
                if resto.startswith('('):
                    ab = resto.count('(') - resto.count(')')
                    ini = resto[1:].strip()
                    if ini and ab > 0:
                        bloco.append((n, ini))
                    elif ini:
                        bloco.append((n, ini.rstrip(')')))
                    while ab > 0 and j < len(ls):
                        t = ls[j][1]
                        lim = re.sub(r'"[^"]*"', '', t)
                        ab += lim.count('(') - lim.count(')')
                        if ab > 0 or t.strip() not in (')',):
                            bloco.append(ls[j] if ab > 0 else (ls[j][0], t.rstrip().rstrip(')')))
                        j += 1
                else:
                    bloco = [(n, resto)]
                if fl.startswith(('/f', '/r', '/d', '/l')):
                    itens = ['⟨item·de·' + re.sub(r'\s+', '·', conj[:100].replace('"', "'")) + '⟩']
                else:
                    itens = [x.strip('"') for x in re.findall(r'"[^"]*"|[^\s,;]+', conj)]
                for it in itens[:1500]:
                    corpo(bloco, dict(loc, **{v: it}), prof + 1)
                continue
            s = exp(s, loc)
            m = re.match(r'(?i)^@?\s*(?:\)\s*else\s+)?(if\s+(?:/i\s+)?(?:not\s+)?(?:/i\s+)?(?:exist\s+(?:"[^"]*"|\S+)|defined\s+\S+|errorlevel\s+\d+|(?:"[^"]*"|\S+)\s*(?:==|\b(?:equ|neq|lss|leq|gtr|geq)\b)\s*(?:"[^"]*"|\S+)))\s*(.*)$', s, re.S)
            if m:
                c, r = m.group(1), m.group(2).strip()
                if r.startswith('('):
                    lim = re.sub(r'"[^"]*"', '', r)
                    if lim.count('(') > lim.count(')'):
                        cond.append(c[:120])
                        if r[1:].strip():
                            emitir(n, r[1:].strip())
                        continue
                    r = r[1:].rstrip(')')
                cond.append(c[:120])
                emitir(n, r)
                cond.pop()
                continue
            if re.match(r'^\)\s*else\s*\(?', s, re.I):
                if cond:
                    cond[-1] = 'senão de ' + cond[-1]
                s = re.sub(r'(?i)^\)\s*else\s*\(?', '', s)
                if not s:
                    continue
            elif s.startswith(')'):
                if cond:
                    cond.pop()
                s = s[1:].strip()
                if not s:
                    continue
            emitir(n, s)

    corpo(juntas, {})
    for r in blocos_reg(texto):
        x = dict(arquivo=rel, grupo='trecho .reg embutido', condicao='', definido_em='')
        x.update(r)
        x.update(extra or {})
        out.append(x)
    if frag:
        fr = ps_linhas(frag)
        out += fr
    return out


def reg_arquivo(rel, texto, extra=None):
    out = []
    for r in blocos_reg(texto):
        x = dict(arquivo=rel, grupo=os.path.splitext(os.path.basename(rel))[0], condicao='', definido_em='')
        x.update(r)
        x.update(extra or {})
        out.append(x)
    return out


def generico(repo, ignorar=None, ps=True, extra=None):
    """Extração padrão: .reg, .bat/.cmd e PowerShell do repositório inteiro."""
    out = []
    psi = []
    for rel in arquivos(repo):
        if ignorar and re.search(ignorar, rel, re.I):
            continue
        cam = REPOS + '/' + repo + '/' + rel
        ext = rel.lower().rsplit('.', 1)[-1] if '.' in rel else ''
        if ext == 'reg':
            out += reg_arquivo(rel, ler(cam), extra(rel) if extra else None)
        elif ext in ('bat', 'cmd'):
            out += bat_linhas(rel, ler(cam), extra(rel) if extra else None)
        elif ext in ('ps1', 'psm1') and ps:
            psi.append(dict(texto=ler(cam), rel=rel, base=0, extra=extra(rel) if extra else {}))
    if psi:
        out += ps_linhas(psi)
    return out
