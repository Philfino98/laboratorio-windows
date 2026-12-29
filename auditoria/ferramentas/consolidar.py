import sys, json, glob, os, collections
sys.path.insert(0, '/home/claude/auditoria/ferramentas')
from comum import *
DADOS = '/home/claude/auditoria/dados'
START = {'0': 'boot', '1': 'sistema', '2': 'automático', '3': 'manual', '4': 'desativado'}
SRV = {'desativado': 'desativado', 'desativar': 'desativado', 'disabled': 'desativado', 'manual': 'manual', 'demand': 'manual', 'automático': 'automático', 'auto': 'automático', 'automatic': 'automático', 'automático (atrasado)': 'automático (atrasado)', 'delayed-auto': 'automático (atrasado)', 'automaticdelayedstart': 'automático (atrasado)'}
def ck(k):
    k = re.sub(r'(?i)\\ControlSet00\d\\', r'\\CurrentControlSet\\', str(k))
    k = re.sub(r'(?i)^HKLM\\(TEMP|zSYSTEM|zSOFTWARE|OFFLINE\w*|SOFTWARE_\w+|SYSTEM_\w+)\\', lambda m: 'HKLM\\' + ('SYSTEM\\' if 'SYS' in m.group(1).upper() else 'SOFTWARE\\'), k)
    k = re.sub(r'(?i)^HKLM\\zNTUSER\\', r'HKCU\\', k)
    k = re.sub(r'(?i)^(HKU\\(\.DEFAULT|Default\w*|AME_UserHive_\w+|S-1-5-21[^\\]*|⟨[^⟩]*⟩|\*))\\', r'HKCU\\', k)
    k = re.sub(r'(?i)\\Wow6432Node\\', r'\\WOW6432Node\\', k)
    return k.rstrip('\\')
def canon(r):
    t = r['tipo']; k = str(r.get('chave') or ''); v = str(r.get('valor') or ''); d = str(r.get('dado') if r.get('dado') is not None else '')
    if t == 'registro':
        k = ck(k)
        m = re.match(r'(?i)^HKLM\\SYSTEM\\CurrentControlSet\\Services\\([^\\]+)$', k)
        if m and v.lower() == 'start' and r['acao'] == 'definir':
            return ('serviço', m.group(1), '', START.get(d, d), 'modo')
        a = r['acao']
        return ('registro', k, v if v else ('(Padrão)' if a in ('definir', 'remover valor') else ''), d if a == 'definir' else '⟨' + a + '⟩', a)
    if t == 'serviço':
        a = str(r['acao']).lower()
        modo = SRV.get(a) or SRV.get(d.lower())
        return ('serviço', k, '', modo or a, 'modo' if modo else a)
    if t == 'tarefa':
        n = k.replace('/', '\\')
        n = re.sub(r'\\+', r'\\', n)
        return ('tarefa', n.strip('\\'), '', r['acao'], r['acao'])
    if t == 'boot (bcdedit)':
        return ('boot (bcdedit)', k, '', d if r['acao'] == 'definir' else r['acao'], r['acao'])
    return (t, k, v, d or r['acao'], r['acao'])
PROJ = json.load(open(DADOS + '/projetos.json')) if os.path.exists(DADOS + '/projetos.json') else {}
itens = {}
brut = 0
for f in sorted(glob.glob(DADOS + '/brutos/*.jsonl')):
    R = os.path.basename(f)[:-6]
    visto = set()
    for l in open(f):
        r = json.loads(l); brut += 1
        c = canon(r)
        pos = r.get('definido_em') or '%s:%s' % (r['arquivo'], r['linha'])
        q = (c, r.get('sentido'), pos, r.get('grupo'))
        if q in visto: continue
        visto.add(q)
        id_ = (c[0], c[1].lower(), c[2].lower())
        it = itens.setdefault(id_, dict(tipo=c[0], chave=collections.Counter(), valor=collections.Counter(), usos=[]))
        it['chave'][c[1]] += 1; it['valor'][c[2]] += 1
        it['usos'].append(dict(p=R, dado=c[3], acao=c[4], s=r.get('sentido') or 'aplicar', tv=r.get('tipo_valor') or '', arq=pos, usa='%s:%s' % (r['arquivo'], r['linha']), g=r.get('grupo') or '', n=r.get('nome') or '', cat=r.get('categoria_origem') or '', pad=r.get('padrao') or '', so=r.get('so') or '', orig='' if r.get('original') is None else str(r.get('original')), cond=r.get('condicao') or '', nota=r.get('nota') or ''))
out = []
for id_, it in itens.items():
    out.append(dict(id='|'.join(id_), tipo=it['tipo'], chave=it['chave'].most_common(1)[0][0], valor=it['valor'].most_common(1)[0][0], usos=it['usos'], projetos=sorted({u['p'] for u in it['usos']}), aplicam=sorted({u['p'] for u in it['usos'] if u['s'] == 'aplicar'})))
json.dump(out, open(DADOS + '/consolidado.json', 'w'), ensure_ascii=False)
c = collections.Counter(x['tipo'] for x in out)
print('linhas brutas', brut, 'itens únicos', len(out))
print(c.most_common(40))
print('itens em 2+ projetos', sum(len(x['aplicam']) >= 2 for x in out), '| 5+', sum(len(x['aplicam']) >= 5 for x in out), '| 10+', sum(len(x['aplicam']) >= 10 for x in out))
