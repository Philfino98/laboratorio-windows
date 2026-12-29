import json, csv, os, subprocess, collections, gzip, sys
R = '/home/claude/auditoria/repos/'
D = '/home/claude/auditoria/dados/'
S = '/home/claude/laboratorio-windows/auditoria/'
C = json.load(open(D + 'consolidado.json'))
nomes = {}
com = {}
for p in sorted({u['p'] for c in C for u in c['usos']}):
    u = subprocess.run(['git', '-C', R + p, 'remote', 'get-url', 'origin'], capture_output=True, text=True).stdout.strip()
    com[p] = subprocess.run(['git', '-C', R + p, 'rev-parse', 'HEAD'], capture_output=True, text=True).stdout.strip()
    nomes[p] = u.replace('https://github.com/', '').removesuffix('.git') or p.replace('__', '/')
def limpa(s):
    s = str(s).replace('\r', ' ').replace('\n', ' ⏎ ').replace('\t', ' ')
    return s if len(s) <= 400 else s[:397] + '...'
ms = {k.lower(): v for k, v in json.load(open(D + 'ms_servicos.json')).items()}
orig = {}
if os.path.exists(D + 'originais.json'):
    orig = json.load(open(D + 'originais.json'))
def link(p, arq):
    a, _, l = arq.rpartition(':')
    if p == 'QuakedK__Oneclick' and a.endswith('.bat') and 'Oneclick' in a: return 'https://github.com/QuakedK/Oneclick/releases'
    return 'https://github.com/%s/blob/%s/%s#L%s' % (nomes[p], com[p][:10], a.replace(' ', '%20').replace('#', '%23'), l)
porp = collections.defaultdict(list)
with open(S + 'alteracoes-unicas.csv', 'w', newline='', encoding='utf-8-sig') as f:
    w = csv.writer(f)
    w.writerow(['tipo', 'chave ou item', 'valor', 'projetos que aplicam', 'dado aplicado (projetos)', 'padrão no Windows 11 26H2 da VM', 'padrão no Windows 10 22H2 da VM', 'orientação da Microsoft (serviços)', 'exemplo no código'])
    for c in sorted(C, key=lambda x: (-len(x['aplicam']), x['tipo'], x['chave'].lower(), x['valor'].lower())):
        ap = collections.defaultdict(set)
        for u in c['usos']:
            if u['s'] == 'aplicar': ap[limpa(u['dado']) or u['acao']].add(nomes[u['p']])
        t = ' | '.join('%s: %s' % (d, ', '.join(sorted(v))) for d, v in sorted(ap.items(), key=lambda z: -len(z[1])))
        ex = next((u for u in c['usos'] if u['s'] == 'aplicar'), c['usos'][0])
        o = orig.get(c['id'], ['', ''])
        g = ms.get(c['chave'].split('_')[0].lower(), [''])[0] if c['tipo'] == 'serviço' else ''
        w.writerow([c['tipo'], limpa(c['chave']), limpa(c['valor']), len(c['aplicam']), t.replace(chr(10), ' ') if len(t) <= 6000 else t[:5997] + '...', o[0], o[1], g, link(ex['p'], ex['arq'])])
        for u in c['usos']:
            a, _, l = u['arq'].rpartition(':')
            porp[u['p']].append([c['tipo'], limpa(c['chave']), limpa(c['valor']), limpa(u['dado']), u['acao'], u['s'], limpa(u['n'] or u['g']), limpa(u['g'] if u['n'] else ''), limpa(u['pad']), limpa(u['so']), limpa(u['orig']), limpa(u['cond']), a, l])
tab = []
for p, rows in sorted(porp.items()):
    rows.sort(key=lambda r: (r[12].lower(), int(r[13]) if str(r[13]).isdigit() else 0))
    with open(S + 'projetos/' + p + '.csv', 'w', newline='', encoding='utf-8-sig') as f:
        w = csv.writer(f)
        w.writerow(['tipo', 'chave ou item', 'valor', 'dado', 'ação', 'sentido', 'nome no projeto', 'grupo ou função', 'padrão do projeto', 'Windows', 'original declarado', 'condição', 'arquivo', 'linha'])
        w.writerows(rows)
    tab.append((nomes[p], com[p], len(rows), len({tuple(r[:3]) for r in rows if r[5] == 'aplicar'}), p))
md = ['# Auditoria do código', '',
      'Lista completa do que cada projeto altera no Windows, extraída do código-fonte em 28/12/2026.', '',
      '- `alteracoes-unicas.csv`: %s mudanças diferentes, cada uma contada uma vez, com os projetos que a aplicam e o valor usado por cada um.' % format(len(C), ',').replace(',', '.'),
      '- As colunas "padrão no Windows 11" e "padrão no Windows 10" trazem o valor lido em uma instalação limpa, dentro da máquina virtual, para %s dessas mudanças. "não existe" significa que o Windows usa o comportamento padrão sem gravar o valor.' % format(len(orig), ',').replace(',', '.'),
      '- `projetos/*.csv`: %s ocorrências, com arquivo e linha.' % format(sum(t[2] for t in tab), ',').replace(',', '.'),
      '- `ferramentas/`: os extratores usados. Eles leem os arquivos como texto e não executam nada dos projetos.', '',
      'Para abrir uma linha no GitHub: `https://github.com/PROJETO/blob/COMMIT/ARQUIVO#LLINHA`.', '',
      '| Projeto | Commit lido | Ocorrências | Mudanças únicas aplicadas |', '| --- | --- | --- | --- |']
for n, c, a, b, p in sorted(tab, key=lambda t: -t[3]):
    md.append('| [%s](projetos/%s.csv) | [`%s`](https://github.com/%s/tree/%s) | %s | %s |' % (n, p, c[:10], n, c, format(a, ',').replace(',', '.'), format(b, ',').replace(',', '.')))
md += ['', '## Limites', '',
       '- A extração lê comandos escritos no código. Valores montados durante a execução aparecem com o nome da variável entre `⟨ ⟩`.',
       '- Código que baixa e executa outro projeto aparece como download; o conteúdo do outro projeto não é repetido aqui.',
       '- Arquivos de teste, de tradução e cópias para outras edições do Windows ficaram fora.', '']
open(S + 'README.md', 'w').write('\n'.join(md))
print(len(tab), sum(t[2] for t in tab)); print('\n'.join(md[12:20]))
