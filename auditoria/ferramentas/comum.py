import json
import os
import re
import shlex
import subprocess

RAIZ = '/home/claude/auditoria'
REPOS = RAIZ + '/repos'
BRUTOS = RAIZ + '/dados/brutos'

HIVES = [
    ('HKEY_LOCAL_MACHINE', 'HKLM'), ('HKEY_CURRENT_USER', 'HKCU'), ('HKEY_CLASSES_ROOT', 'HKCR'),
    ('HKEY_USERS', 'HKU'), ('HKEY_CURRENT_CONFIG', 'HKCC'),
]
TIPOS = {
    'dword': 'DWORD', 'reg_dword': 'DWORD', 'qword': 'QWORD', 'reg_qword': 'QWORD', 'string': 'SZ', 'reg_sz': 'SZ', 'sz': 'SZ',
    'expandstring': 'EXPAND_SZ', 'reg_expand_sz': 'EXPAND_SZ', 'binary': 'BINARY', 'reg_binary': 'BINARY',
    'multistring': 'MULTI_SZ', 'reg_multi_sz': 'MULTI_SZ', 'reg_none': 'NONE', 'none': 'NONE', 'reg_dword_little_endian': 'DWORD',
}


def tipo(t):
    if t is None:
        return ''
    t = str(t).strip().strip('"\'')
    return TIPOS.get(t.lower(), t)


def chave(k):
    k = str(k).strip().strip('"\'').strip()
    k = re.sub(r'^(Microsoft\.PowerShell\.Core\\)?Registry::', '', k, flags=re.I)
    k = k.replace('/', '\\') if k.lower().startswith(('hklm:/', 'hkcu:/')) else k
    k = re.sub(r'\\{2,}', r'\\', k)
    for longo, curto in HIVES:
        k = re.sub('^' + longo + r'(?=\\|:|$)', curto, k, flags=re.I)
    k = re.sub(r'^(HKLM|HKCU|HKCR|HKU|HKCC|HKUD?):\\?', lambda m: m.group(1).upper() + '\\', k, flags=re.I)
    m = re.match(r'^(hklm|hkcu|hkcr|hku|hkcc)(?=\\|$)', k, flags=re.I)
    if m:
        k = m.group(1).upper() + k[m.end():]
    k = re.sub(r'^(HKLM\\SYSTEM)\\(ControlSet00\d|CurrentControlSet)(?=\\|$)', r'\1\\CurrentControlSet', k, flags=re.I)
    return k.rstrip('\\')


def dado(v, t=''):
    if v is None:
        return ''
    if isinstance(v, bool):
        return '1' if v else '0'
    if isinstance(v, (int, float)):
        return str(int(v)) if float(v).is_integer() else str(v)
    if isinstance(v, (list, tuple)):
        return ','.join(dado(x) for x in v)
    s = str(v).strip()
    if t in ('DWORD', 'QWORD'):
        x = s.strip('"\'').strip()
        try:
            n = int(x, 16) if x.lower().startswith('0x') else int(x)
            if n < 0:
                n += 2 ** (32 if t == 'DWORD' else 64)
            return str(n)
        except ValueError:
            return x
    if t == 'BINARY':
        x = re.sub(r'[\s,"\']', '', s.lower())
        x = re.sub(r'0x', '', x)
        return x
    return s


def linha_de(texto, pos):
    return texto.count('\n', 0, pos) + 1


def ler(caminho):
    b = open(caminho, 'rb').read()
    if b[:2] == b'\xff\xfe':
        return b.decode('utf-16', 'replace').replace('\r\n', '\n')
    if b[:2] == b'\xfe\xff':
        return b.decode('utf-16', 'replace').replace('\r\n', '\n')
    for c in ('utf-8-sig', 'cp1252'):
        try:
            return b.decode(c).replace('\r\n', '\n').replace('\r', '\n')
        except UnicodeDecodeError:
            pass
    return b.decode('latin1').replace('\r\n', '\n')


def arquivos(repo):
    r = subprocess.run(['git', '-c', 'core.hooksPath=/dev/null', '-c', 'core.quotepath=off', '-C', REPOS + '/' + repo, 'ls-files', '-z'], capture_output=True)
    return [x for x in r.stdout.decode('utf-8', 'replace').split('\0') if x]


def commit(repo):
    r = subprocess.run(['git', '-c', 'core.hooksPath=/dev/null', '-C', REPOS + '/' + repo, 'rev-parse', 'HEAD'], capture_output=True, text=True)
    return r.stdout.strip()


def dado_reg(bruto):
    b = bruto.strip()
    if b == '-':
        return 'remover', '', ''
    m = re.match(r'^dword:([0-9a-fA-F]+)', b)
    if m:
        return 'definir', 'DWORD', str(int(m.group(1), 16))
    m = re.match(r'^qword:([0-9a-fA-F]+)', b)
    if m:
        return 'definir', 'QWORD', str(int(m.group(1), 16))
    m = re.match(r'^hex(\(([0-9a-fA-F]+)\))?:(.*)$', b, re.S)
    if m:
        cod = (m.group(2) or '3').lower()
        t = {'0': 'NONE', '1': 'SZ', '2': 'EXPAND_SZ', '3': 'BINARY', '4': 'DWORD', '7': 'MULTI_SZ', 'b': 'QWORD'}.get(cod, 'HEX(' + cod + ')')
        limpo = re.sub(r'[^0-9a-fA-F]', '', m.group(3).split(';')[0])
        try:
            by = bytes.fromhex(limpo)
        except ValueError:
            return 'definir', t, limpo.lower()
        if t in ('SZ', 'EXPAND_SZ'):
            return 'definir', t, by.decode('utf-16-le', 'replace').rstrip('\0')
        if t == 'MULTI_SZ':
            return 'definir', t, ' | '.join(x for x in by.decode('utf-16-le', 'replace').split('\0') if x)
        if t == 'DWORD' and len(by) == 4:
            return 'definir', t, str(int.from_bytes(by, 'little'))
        if t == 'QWORD' and len(by) == 8:
            return 'definir', t, str(int.from_bytes(by, 'little'))
        return 'definir', t, limpo.lower()
    m = re.match(r'^"((?:[^"\\]|\\.)*)"', b, re.S)
    if m:
        return 'definir', 'SZ', re.sub(r'\\(["\\])', r'\1', m.group(1))
    return 'definir', '?', b


def blocos_reg(texto, inicio=0):
    linhas = texto.split('\n')
    atual = None
    i = 0
    while i < len(linhas):
        n = i + 1 + inicio
        l = linhas[i].strip()
        i += 1
        if not l or l.startswith(';'):
            continue
        m = re.match(r'^\[(-?)((?:HKEY_[A-Z_]+|HKLM|HKCU|HKCR|HKU|HKCC)(?:\\.*)?)\]\s*(;.*)?$', l, re.I)
        if m:
            if m.group(1):
                yield dict(tipo='registro', acao='remover chave', chave=chave(m.group(2)), valor='', tipo_valor='', dado='', linha=n)
                atual = None
            else:
                atual = chave(m.group(2))
            continue
        m = re.match(r'^("(?:[^"\\]|\\.)*"|@)\s*=\s*(.*)$', l, re.S)
        if m and atual:
            bruto = m.group(2)
            while bruto.rstrip().endswith('\\') and re.match(r'^hex', bruto.strip()) and i < len(linhas):
                bruto = bruto.rstrip()[:-1] + linhas[i].strip()
                i += 1
            nome = '(padrão)' if m.group(1) == '@' else re.sub(r'\\(["\\])', r'\1', m.group(1)[1:-1])
            ac, t, d = dado_reg(bruto)
            yield dict(tipo='registro', acao=ac if ac == 'definir' else 'remover valor', chave=atual, valor=nome, tipo_valor=t, dado=d, linha=n)
        elif l.startswith('Windows Registry Editor') or l.startswith('REGEDIT4'):
            atual = None


def argumentos(s):
    s = s.replace('^', '')
    partes = []
    atual = ''
    asp = False
    tem = False
    i = 0
    while i < len(s):
        c = s[i]
        if c == '\\' and i + 1 < len(s) and s[i + 1] == '"':
            atual += '"'
            tem = True
            i += 2
            continue
        if c == '"':
            asp = not asp
            tem = True
        elif c in ' \t' and not asp:
            if atual or tem:
                partes.append(atual)
            atual = ''
            tem = False
        else:
            atual += c
            tem = True
        i += 1
    if atual or tem:
        partes.append(atual)
    return partes


def cortar_comando(s):
    asp = None
    for i, c in enumerate(s):
        if asp:
            if c == asp:
                asp = None
            continue
        if c == '"':
            asp = c
        elif c in '&|' or (c == '>' and not s[:i].rstrip().endswith('=')):
            corte = s[:i]
            return re.sub(r'\s+[12]$', '', corte)
    return s


def reg_exe(args):
    a = [x for x in args]
    if len(a) < 2:
        return None
    op = a[0].lower()
    if op not in ('add', 'delete', 'import', 'load', 'unload', 'copy', 'export', 'query', 'save', 'restore'):
        return None
    if op in ('query', 'export', 'save', 'load', 'unload'):
        return None
    r = dict(tipo='registro', chave=chave(a[1]), valor='', tipo_valor='', dado='')
    if op == 'import':
        return dict(tipo='registro', acao='importar arquivo', chave=a[1], valor='', tipo_valor='', dado='')
    if op in ('copy', 'restore'):
        r['acao'] = op
        return r
    i = 2
    tem_v = False
    va = False
    while i < len(a):
        x = a[i].lower()
        if x in ('/v', '-v') and i + 1 < len(a):
            r['valor'] = a[i + 1]
            tem_v = True
            i += 2
            continue
        if x in ('/ve', '-ve'):
            r['valor'] = '(padrão)'
            tem_v = True
        elif x in ('/va', '-va'):
            va = True
        elif x in ('/t', '-t') and i + 1 < len(a):
            r['tipo_valor'] = tipo(a[i + 1])
            i += 2
            continue
        elif x in ('/d', '-d') and i + 1 < len(a):
            r['dado'] = a[i + 1]
            i += 2
            continue
        i += 1
    if op == 'add':
        r['acao'] = 'definir' if tem_v else 'criar chave'
        if tem_v and not r['tipo_valor']:
            r['tipo_valor'] = 'SZ'
        r['dado'] = dado(r['dado'], r['tipo_valor'])
    else:
        r['acao'] = 'remover valor' if tem_v else ('remover todos os valores' if va else 'remover chave')
    return r


MODO = {'disabled': 'desativado', 'demand': 'manual', 'manual': 'manual', 'auto': 'automático', 'automatic': 'automático', 'delayed-auto': 'automático (atraso)', 'automaticdelayedstart': 'automático (atraso)', 'boot': 'boot', 'system': 'sistema', '4': 'desativado', '3': 'manual', '2': 'automático', '1': 'sistema', '0': 'boot'}


def comando(linha):
    """Interpreta uma linha de comando de programa do Windows. Devolve lista de linhas de inventário."""
    s = cortar_comando(linha.strip().lstrip('@').strip())
    if not s:
        return []
    a = argumentos(s)
    if not a:
        return []
    base = a[0].replace('/', '\\').split('\\')[-1].lower()
    base = re.sub(r'\.(exe|com|cmd)$', '', base)
    resto = a[1:]
    baixo = [x.lower() for x in resto]
    if base == 'reg':
        r = reg_exe(resto)
        return [r] if r else []
    if base == 'sc' and resto:
        if baixo[0].startswith('\\\\') and len(resto) > 1:
            resto = resto[1:]
            baixo = baixo[1:]
        op = baixo[0]
        if op == 'config' and len(resto) > 1:
            m = re.search(r'start=\s*"?([\w-]+)', ' '.join(resto), re.I)
            if m:
                return [dict(tipo='serviço', acao=MODO.get(m.group(1).lower(), m.group(1)), chave=resto[1], valor='', tipo_valor='', dado='')]
            return [dict(tipo='serviço', acao='config', chave=resto[1], valor='', tipo_valor='', dado=' '.join(resto[2:]))]
        if op in ('stop', 'delete', 'start', 'create') and len(resto) > 1:
            return [dict(tipo='serviço', acao={'stop': 'parar', 'delete': 'excluir', 'start': 'iniciar', 'create': 'criar'}[op], chave=resto[1], valor='', tipo_valor='', dado=' '.join(resto[2:]))]
        if op in ('sdset', 'failure', 'triggerinfo', 'sidtype', 'privs') and len(resto) > 1:
            return [dict(tipo='serviço', acao=op, chave=resto[1], valor='', tipo_valor='', dado=' '.join(resto[2:]))]
        return []
    if base in ('net', 'net1') and len(resto) > 1 and baixo[0] in ('stop', 'start'):
        return [dict(tipo='serviço', acao='parar' if baixo[0] == 'stop' else 'iniciar', chave=resto[1], valor='', tipo_valor='', dado='')]
    if base == 'net' and resto and baixo[0] in ('accounts', 'user', 'config'):
        return [dict(tipo='conta', acao='net ' + baixo[0], chave=' '.join(resto[1:]), valor='', tipo_valor='', dado='')]
    if base == 'schtasks':
        tn = None
        for i, x in enumerate(baixo):
            if x in ('/tn', '-tn') and i + 1 < len(resto):
                tn = resto[i + 1]
        if '/change' in baixo or '-change' in baixo:
            ac = 'desativar' if ('/disable' in baixo or '-disable' in baixo) else ('ativar' if ('/enable' in baixo or '-enable' in baixo) else 'alterar')
        elif '/delete' in baixo or '-delete' in baixo:
            ac = 'excluir'
        elif '/create' in baixo or '-create' in baixo:
            ac = 'criar'
        elif '/end' in baixo or '-end' in baixo:
            ac = 'encerrar'
        elif '/run' in baixo:
            ac = 'executar'
        else:
            return []
        return [dict(tipo='tarefa', acao=ac, chave=tn or ' '.join(resto), valor='', tipo_valor='', dado='')]
    if base == 'bcdedit' and resto:
        op = baixo[0].lstrip('/-')
        if op in ('set', 'deletevalue', 'timeout', 'bootsequence', 'displayorder', 'default', 'copy', 'create', 'delete', 'import'):
            p = resto[1:]
            alvo = ''
            if p and p[0].startswith('{'):
                alvo = p[0]
                p = p[1:]
            return [dict(tipo='boot (bcdedit)', acao='definir' if op in ('set', 'timeout') else op, chave=(p[0] if p else '') if op != 'timeout' else 'timeout', valor=alvo, tipo_valor='', dado=' '.join(p[1:]) if op != 'timeout' else ' '.join(p))]
        return []
    if base == 'powercfg' and resto:
        op = baixo[0].lstrip('/-')
        if op in ('query', 'q', 'list', 'l', 'getactivescheme', 'aliases', 'energy', 'sleepstudy', 'batteryreport', 'a', 'availablesleepstates', 'devicequery', 'lastwake', 'requests', 'systempowerreport', 'srumutil', '?', 'help', 'export'):
            return []
        return [dict(tipo='energia (powercfg)', acao=op, chave=' '.join(resto[1:]), valor='', tipo_valor='', dado='')]
    if base == 'netsh' and resto:
        if 'show' in baixo or 'dump' in baixo:
            return []
        return [dict(tipo='rede (netsh)', acao='executar', chave=' '.join(resto), valor='', tipo_valor='', dado='')]
    if base == 'fsutil' and resto and ('set' in baixo or 'create' in baixo or 'delete' in baixo or 'deletejournal' in baixo or 'disable' in baixo or 'enable' in baixo):
        return [dict(tipo='armazenamento (fsutil)', acao='executar', chave=' '.join(resto), valor='', tipo_valor='', dado='')]
    if base == 'dism':
        t = ' '.join(resto)
        m = re.search(r'/(disable|enable)-feature', t, re.I)
        if m:
            nomes = re.findall(r'/featurename:"?([^\s"]+)', t, re.I)
            return [dict(tipo='recurso do Windows', acao='desativar' if m.group(1).lower() == 'disable' else 'ativar', chave=n, valor='', tipo_valor='', dado='') for n in nomes or ['?']]
        m = re.search(r'/remove-(provisionedappxpackage|package|capability)', t, re.I)
        if m:
            nomes = re.findall(r'/(?:packagename|capabilityname):"?([^\s"]+)', t, re.I)
            return [dict(tipo='componente do Windows', acao='remover', chave=n, valor='', tipo_valor='', dado='') for n in nomes or ['?']]
        m = re.search(r'/(startcomponentcleanup|resetbase|set-reservedstoragestate\S*|restorehealth|set-edition\S*|add-package\S*)', t, re.I)
        if m:
            return [dict(tipo='imagem (dism)', acao='executar', chave=t, valor='', tipo_valor='', dado='')]
        return []
    if base in ('taskkill', 'tskill') and resto:
        return [dict(tipo='processo', acao='encerrar', chave=' '.join(resto), valor='', tipo_valor='', dado='')]
    if base in ('takeown', 'icacls', 'cacls') and resto:
        return [dict(tipo='permissão de arquivo', acao=base, chave=resto[0] if base != 'takeown' else ' '.join(resto), valor='', tipo_valor='', dado=' '.join(resto[1:]) if base != 'takeown' else '')]
    if base in ('del', 'erase', 'rd', 'rmdir') and resto:
        return [dict(tipo='arquivo', acao='apagar', chave=' '.join(x for x in resto if not x.startswith('/')), valor='', tipo_valor='', dado=' '.join(x for x in resto if x.startswith('/')))]
    if base in ('ren', 'rename', 'move') and resto:
        return [dict(tipo='arquivo', acao='renomear ou mover', chave=' '.join(resto), valor='', tipo_valor='', dado='')]
    if base == 'wmic' and resto and any(x in ('set', 'create', 'delete', 'call') for x in baixo):
        return [dict(tipo='wmic', acao='executar', chave=' '.join(resto), valor='', tipo_valor='', dado='')]
    if base in ('regsvr32', 'lodctr', 'winmgmt', 'defrag', 'compact', 'cipher', 'manage-bde', 'vssadmin', 'cleanmgr', 'ipconfig', 'w32tm', 'reagentc', 'setx', 'label', 'format', 'diskpart', 'tzutil', 'mountvol', 'auditpol', 'wevtutil', 'gpupdate', 'secedit', 'lgpo', 'wusa', 'pnputil', 'devmanview', 'nvidiaprofileinspector', 'nvidia-smi', 'nvidiaInspector'.lower()) and resto:
        if base == 'ipconfig' and '/all' in baixo:
            return []
        if base == 'wevtutil' and baixo[0] in ('el', 'enum-logs', 'gl', 'qe'):
            return []
        return [dict(tipo='programa do Windows' if base not in ('devmanview', 'nvidiaprofileinspector', 'nvidiainspector', 'nvidia-smi') else 'programa de terceiros', acao=base, chave=' '.join(resto), valor='', tipo_valor='', dado='')]
    return []


REDE = re.compile(r'(?i)\b(?:Invoke-WebRequest|iwr|Invoke-RestMethod|irm|curl(?:\.exe)?|wget|Start-BitsTransfer|bitsadmin|certutil\s+-urlcache|DownloadFile(?:Async|TaskAsync)?|DownloadString|DownloadData|winget(?:\.exe)?\s+install|choco(?:\.exe)?\s+install|scoop\s+install|Install-Module|Install-Package|GetStringAsync|GetByteArrayAsync|GetStreamAsync)\b')
URL = re.compile(r'https?://[^\s"\'`<>)\]}]+')


def gravar(repo, linhas):
    os.makedirs(BRUTOS, exist_ok=True)
    c = commit(repo)
    with open(BRUTOS + '/' + repo + '.jsonl', 'w', encoding='utf-8') as f:
        for l in linhas:
            l['projeto'] = repo.replace('__', '/')
            l['commit'] = c[:10]
            f.write(json.dumps(l, ensure_ascii=False) + '\n')
    return len(linhas)
