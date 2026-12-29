import json, sys, collections, statistics as st
D = '/home/claude/auditoria/dados/nuvem/testes/'


def medias(r, b):
    s = collections.defaultdict(float); n = 0
    for m in r['medidas']:
        if m['braco'] != b or not isinstance(m.get('repouso'), dict): continue
        n += 1
        for x in m['repouso'].get('lista', []): s[x[0]] += x[2]
    return {k: v / n for k, v in s.items()}, n


for a in sys.argv[1:]:
    p, b = a.split('/'); r = json.load(open(D + p + '/resultado.json')); c = r['plano']['bracos'][0]['nome']
    C, n = medias(r, c); T, k = medias(r, b); d = {x: T.get(x, 0) - C.get(x, 0) for x in set(C) | set(T)}
    print('==', a, n, k, 'soma da memória privada %.0f -> %.0f' % (sum(C.values()), sum(T.values())))
    for x, v in sorted(d.items(), key=lambda z: z[1])[:14]: print('   %-34s %7.1f -> %7.1f  %+7.1f' % (x, C.get(x, 0), T.get(x, 0), v))
    print('   maiores aumentos', [(x, round(v, 1)) for x, v in sorted(d.items(), key=lambda z: -z[1])[:5]])
