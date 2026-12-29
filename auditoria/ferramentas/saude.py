import json, glob, os, sys, gzip
D = '/home/claude/auditoria/dados/nuvem/testes/'


def achatar(x, p=''):
    if isinstance(x, dict):
        for k, v in x.items(): yield from achatar(v, p + '/' + str(k))
    elif isinstance(x, list):
        for i, v in enumerate(x): yield from achatar(v, p + '/' + (str(v.get('nome') or v.get('id') or i) if isinstance(v, dict) else str(i)))
    else: yield p, x


def sac(p):
    if not os.path.exists(p): return None
    e = json.loads(gzip.open(p).read().decode('utf-8-sig'))
    for k, l in e.get('registro', []):
        for n, t, v in l:
            if n == 'VerifiedAndReputablePolicyState': return v


for f in sorted(glob.glob(D + '*/resultado.json')):
    n = os.path.basename(os.path.dirname(f)); r = json.load(open(f)); brs = [b['nome'] for b in r['plano']['bracos']]
    if sys.argv[1:] and not any(a in n for a in sys.argv[1:]): continue
    print('=====', n, 'SAC', {b: (sac(D + n + '/estado_%s_depois.json.gz' % b), sac(D + n + '/estado_%s_fim.json.gz' % b)) for b in brs}, 'original', sac(D + n + '/estado_comum_original.json.gz'))
    S = r.get('saude') or {}
    if brs[0] not in S: continue
    c = dict(achatar(S[brs[0]]))
    for b in brs[1:]:
        if b not in S: continue
        d = dict(achatar(S[b])); o = []
        for k in sorted(set(c) | set(d)):
            a, z = c.get(k), d.get(k)
            if a == z or k.endswith('_s') or '/tempo' in k: continue
            if isinstance(a, (int, float)) and isinstance(z, (int, float)) and not isinstance(a, bool) and a and abs(z - a) / abs(a) < .5: continue
            o.append((k, a, z))
        print('  --', b, len(o))
        for k, a, z in o: print('     ', k[:90], '|', str(a)[:130], '->', str(z)[:130])
