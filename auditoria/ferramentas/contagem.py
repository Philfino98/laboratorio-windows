import json, sys
E = json.load(open('/home/claude/auditoria/dados/efeitos.json'))
L = [('winutil', 'w11-winutil', 'winutil', 'w10-winutil'), ('Win11Debloat', 'w11-win11debloat', 'win11debloat', 'w10-win11debloat'), ('Sophia', 'w11-sophia', 'sophia', 'w10-jogos-c'), ('Optimizer', 'w11-optimizer', 'optimizer', 'w10-optimizer'),
     ('privacy.sexy', 'w11-privacysexy', 'privacysexy', None), ('Winhance ajustes', 'w11-winhance-limpo', 'winhance-limpo', 'w10-winhance-limpo'), ('Winhance arquivo', 'w11-winhance', 'winhance', 'w10-winhance'),
     ('Equilibrado', 'w11-equilibrado', 'equilibrado', None), ('Desempenho', 'w11-perfil-desempenho', 'desempenho', 'w10-perfil-desempenho'), ('Extremo', 'w11-extremo', 'extremo', None)]
for n, p, b, p10 in L:
    for q in (p, p10):
        if not q: continue
        x = E[q].get(b) or {}
        t = x.get('por_tipo', {})
        print('%-17s %-24s total %4d %s | voltou %s' % (n, q, sum(t.values()), dict(sorted(t.items(), key=lambda z: -z[1])), x.get('voltou_por_tipo')))
