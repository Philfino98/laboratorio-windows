import sys, gzip, json, os
sys.path.insert(0, '/home/claude/laboratorio-windows/vm')
import estados
P, B = sys.argv[1], sys.argv[2]
C = sys.argv[3] if len(sys.argv) > 3 else 'controle'
D = '/home/claude/auditoria/dados/nuvem/testes/%s/' % P


def ler(n):
    f = '/tmp/est_%s_%s' % (P, n)
    open(f, 'wb').write(gzip.open(D + n + '.gz').read()); return estados.ler(f)


o = ler('estado_comum_original.json')
nat = set()
if os.path.exists(D + 'estado_%s_depois.json.gz' % C):
    nat = {(k, str(v[1])) for k, v in estados.mudancas(o, ler('estado_%s_depois.json' % C)).items()}
    print(C, 'mudou sozinho', len(nat))
for quando in ('depois', 'fim'):
    if not os.path.exists(D + 'estado_%s_%s.json.gz' % (B, quando)): continue
    x = estados.mudancas(o, ler('estado_%s_%s.json' % (B, quando)))
    y = {k: v for k, v in x.items() if (k, str(v[1])) not in nat}
    print('=====', B, quando, 'mudou', len(x), 'fora do natural', len(y))
    if quando == 'depois' or '-fim' in sys.argv:
        for k, v in y.items(): print('   ', str(k)[:190], '|', str(v)[:240])
