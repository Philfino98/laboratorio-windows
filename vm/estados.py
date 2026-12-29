import json, gzip, os, re

RUIDO = re.compile(r'(?i)CurrentVersion\\Start\|Config$|SharedAccess\\Epoch|AutoLogonCount|ServiceStartStates|DiagTrackStatus|DiagTrackAuthorization|MiniTraceSlot|ShowedToastAtLevel|IsHcfPresent|lastaccess|timestamp|lastwrite|\\count$|installtime|lastscan|sessionid|checksum|lastupdate')


def ler(f):
    if os.path.exists(f): b = open(f, 'rb').read()
    elif os.path.exists(f + '.gz'): b = gzip.open(f + '.gz').read()
    else: return None
    return json.loads(b.decode('utf-8-sig'))


def plano(e):
    r = {}
    for k, l in e.get('registro', []):
        for n, t, v in l: r[('registro', k + '|' + n)] = v
    for n, s, a, t in e.get('servicos', []): r[('serviço', re.sub(r'_[0-9a-f]{4,8}$', '', n))] = {0: 'boot', 1: 'sistema', 2: 'automático atrasado' if a else 'automático', 3: 'manual', 4: 'desativado'}.get(s, s)
    for n, s in e.get('tarefas', []): r[('tarefa', re.sub(r'S-1-5-21[-\d]+', '<usuário>', n))] = 'desativada' if s == 'Disabled' else 'ativa'
    for x in e.get('apps', []):
        if not x[2]: r[('aplicativo', x[0])] = 'instalado'
    for n in e.get('provisionados', []) or []: r[('modelo de aplicativo', n)] = 'presente'
    for n in e.get('recursos', []) or []: r[('recurso', n)] = 'ativo'
    for n in e.get('capacidades', []) or []: r[('capacidade', n.split('~')[0])] = 'instalada'
    for k, v in (e.get('mmagent') or {}).items(): r[('memória', k)] = str(v)
    for l in (e.get('bcd') or '').splitlines():
        m = re.match(r'^(\S+)\s{2,}(.+)$', l.strip())
        if m and m.group(1) not in ('identifier', 'resumeobject', 'recoverysequence'): r[('boot', m.group(1))] = m.group(2)
    r[('energia', 'plano ativo')] = re.sub(r'.*GUID: \S+\s*', '', e.get('plano') or '')
    for l in (e.get('tcp') or '').splitlines():
        m = re.match(r'^(.+?)\s*:\s*(.+)$', l.strip())
        if m: r[('rede tcp', m.group(1))] = m.group(2)
    for n in e.get('ligacoes', []) or []: r[('rede', 'componente ' + n)] = 'ligado'
    d = e.get('defender') or {}
    for k in ('AMServiceEnabled', 'RealTimeProtectionEnabled', 'IsTamperProtected', 'BehaviorMonitorEnabled', 'NISEnabled'): r[('defender', k)] = str(d.get(k))
    for n, v in e.get('firewall', []): r[('firewall', n)] = v
    return r


def dif(a, b):
    o = {}
    for k in set(a) | set(b):
        if a.get(k) != b.get(k) and not RUIDO.search(k[1]): o[k] = (a.get(k, 'não existia'), b.get(k, 'não existe mais'))
    return o


def mudancas(antes, depois):
    x = dif(plano(antes), plano(depois))
    return {k: v for k, v in x.items() if k != ('tarefa', '\\LAB_T') and 'PendingFileRenameOperations' not in k[1]}
