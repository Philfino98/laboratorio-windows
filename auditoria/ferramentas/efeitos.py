import json, gzip, glob, os, re, sys, collections
D = '/home/claude/auditoria/dados/nuvem/testes/'
RUIDO = re.compile(r'(?i)CurrentVersion\\Start\|Config$|SharedAccess\\Epoch|AutoLogonCount|ServiceStartStates|DiagTrackStatus|DiagTrackAuthorization|MiniTraceSlot|ShowedToastAtLevel|IsHcfPresent|lastaccess|timestamp|lastwrite|\\count$|installtime|lastscan|sessionid|checksum|lastupdate')


def ler(f): return json.loads(gzip.open(f).read().decode('utf-8-sig')) if os.path.exists(f) else None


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


def analisar(nome):
    p = D + nome + '/'
    o = ler(p + 'estado_comum_original.json.gz')
    if not o: return None
    O = plano(o); sai = {}
    r = json.load(open(p + 'resultado.json'))
    brs = [b['nome'] for b in r['plano']['bracos']]
    c = ler(p + 'estado_%s_depois.json.gz' % brs[0]); cf = ler(p + 'estado_%s_fim.json.gz' % brs[0])
    base = dif(O, plano(c)) if c else {}
    basef = dif(O, plano(cf)) if cf else {}
    for b in brs:
        d = ler(p + 'estado_%s_depois.json.gz' % b); f = ler(p + 'estado_%s_fim.json.gz' % b)
        if not d: continue
        x = dif(O, plano(d))
        if b != brs[0]: x = {k: v for k, v in x.items() if base.get(k, (None, None))[1] != v[1]}
        volta = {}
        if f:
            F = plano(f)
            for k, v in x.items():
                if F.get(k, 'não existe mais') != v[1] and F.get(k, 'não existia') == v[0]: volta[k] = v
        sai[b] = dict(mudou={'%s|%s' % k: v for k, v in x.items()}, voltou={'%s|%s' % k: v for k, v in volta.items()}, por_tipo=dict(collections.Counter(k[0] for k in x)), voltou_por_tipo=dict(collections.Counter(k[0] for k in volta)), disco_gb=(o.get('disco_usado_gb'), d.get('disco_usado_gb')))
    return sai


if __name__ == '__main__':
    T = {}
    for f in sorted(glob.glob(D + '*/estado_comum_original.json.gz')):
        n = os.path.basename(os.path.dirname(f)); T[n] = analisar(n)
        for b, x in T[n].items(): print(n, b, sum(x['por_tipo'].values()), x['por_tipo'], '| voltou', x['voltou_por_tipo'], x['disco_gb'])
    json.dump(T, open('/home/claude/auditoria/dados/efeitos.json', 'w'), ensure_ascii=False)
    for a in sys.argv[1:]:
        n, b = a.split('/')
        for k, v in sorted(T[n][b]['mudou'].items()): print('  ', k[-150:], v[0], '->', v[1])
