import json, gzip, re
D = '/home/claude/auditoria/dados/'
C = json.load(open(D + 'consolidado.json'))
pedidas = {}
for x in json.load(open('/home/claude/laboratorio-windows/testes/chaves.json')):
    pedidas.setdefault(x['k'].lower(), set()).update(v.lower() for v in x['v'])
INI = {0: 'boot', 1: 'sistema', 3: 'manual', 4: 'desativado'}


def carregar(w):
    e = json.loads(gzip.open(D + 'nuvem/testes/%s-fumaca/estado_comum_original.json.gz' % w).read().decode('utf-8-sig'))
    r = {}
    for k, l in e['registro']:
        r[k.lower()] = {n.lower(): (t, v) for n, t, v in l}
    s = {}
    for n, i, a, t in e['servicos']:
        s[re.sub(r'_[0-9a-f]{4,8}$', '', n).lower()] = {2: 'automático (atrasado)' if a else 'automático'}.get(i) or INI.get(i, str(i))
    t = {n.strip('\\').lower(): ('desativada' if st == 'Disabled' else 'ativa') for n, st in e['tarefas']}
    ap = {}
    for x in e['apps']: ap[x[0].lower()] = 'instalado'
    prov = {str(n).lower() for n in e.get('provisionados') or []}
    return r, s, t, ap, prov


W = [carregar('w11'), carregar('w10')]
HK = {'hkey_local_machine': 'hklm', 'hkey_current_user': 'hkcu', 'hkey_classes_root': 'hkcr', 'hkey_users': 'hku', 'hkey_current_config': 'hkcc'}
out = {}
conta = {}
for c in C:
    v = ['', '']
    k = c['chave'].lower().rstrip('\\')
    for i, (r, s, t, ap, prov) in enumerate(W):
        if c['tipo'] == 'registro':
            a, _, resto = k.partition('\\'); kk = HK.get(a, a) + '\\' + resto
            if kk not in pedidas: continue
            val = (c['valor'] or '').lower()
            if val in ('', '(chave)', '*'): v[i] = 'a chave existe' if kk in r else 'a chave não existe'; continue
            if val not in pedidas[kk]: continue
            x = r.get(kk, {}).get(val)
            v[i] = 'não existe' if x is None else ('(vazio)' if x[1] in ('', None) else '%s (%s)' % (str(x[1])[:200], x[0]))
        elif c['tipo'] == 'serviço' and '⟨' not in k and '*' not in k:
            v[i] = s.get(re.sub(r'_[0-9a-f]{4,8}$', '', k), 'não existe')
        elif c['tipo'] == 'tarefa' and '⟨' not in k and '*' not in k:
            v[i] = t.get(k.strip('\\'), 'não existe')
        elif c['tipo'] == 'aplicativo' and '⟨' not in k:
            n = k.strip('*')
            achou = [x for x in ap if (n in x if '*' in k else x == n)] if len(n) > 3 else []
            v[i] = 'instalado' if achou else 'não vem instalado'
    if any(v): out[c['id']] = v
    conta.setdefault(c['tipo'], [0, 0]); conta[c['tipo']][0] += 1; conta[c['tipo']][1] += bool(any(v))
json.dump(out, open(D + 'originais.json', 'w'), ensure_ascii=False)
print(len(out), {k: v for k, v in conta.items() if v[1]})
for c in C:
    if c['id'] in out and len(c['aplicam']) >= 14: print(c['tipo'], c['chave'][-70:], c['valor'], out[c['id']])
