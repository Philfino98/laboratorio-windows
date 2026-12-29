import json, sys, os
sys.path.insert(0, '/home/claude/auditoria/ferramentas')
import efeitos as e
B = '/home/claude/auditoria/dados/nuvem/testes/'
for p in sys.argv[1:]:
    D = B + p + '/'; r = json.load(open(D + 'resultado.json')); print('==', p, r['erros'], [x[0] for x in r.get('refeitos', [])])
    O = e.plano(e.ler(D + 'estado_comum_original.json.gz'))
    brs = [b['nome'] for b in r['plano']['bracos']]
    natural = {}
    for b in brs:
        x = r['bracos'].get(b, {}); print('##', b, 'ok', x.get('ok'), 'mudou', x.get('mudou'))
        for l in x.get('atualizacao', []): print('    ', l[0], l[1][:150])
        a, d = e.ler(D + 'estado_%s_antes_da_atualizacao.json.gz' % b), e.ler(D + 'estado_%s_depois.json.gz' % b)
        if not a or not d: continue
        A, P = e.plano(a), e.plano(d); m = e.dif(O, A); at = e.dif(A, P)
        if b == brs[0]: natural = at
        desf = [(k, m[k], P.get(k)) for k in m if P.get(k, 'não existe mais') != m[k][1]]
        print('   mudanças antes da atualização %d; desfeitas ou alteradas depois %d' % (len(m), len(desf)))
        for k, x_, y in desf[:40]: print('       ', k[0], k[1][-100:], x_, '-> agora', y)
        novos = {k: v for k, v in at.items() if k not in natural or natural[k][1] != v[1]}
        print('   a atualização mexeu em %d itens; fora do controle: %d' % (len(at), len(novos)))
        for k, v in list(novos.items())[:25]: print('       +', k[0], k[1][-100:], v)
        s = r['saude'].get(b) or {}
        print('   exame:', {k: (str(v)[:140]) for k, v in s.items() if k in ('windows_update', 'loja', 'sfc', 'dism', 'defender_bloqueia_teste', 'firewall', 'instalar_msi', 'eventos_total', 'internet')}, (s.get('programas') or {}))
