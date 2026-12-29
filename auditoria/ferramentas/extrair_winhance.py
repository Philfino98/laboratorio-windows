import json, re, sys, glob
sys.path.insert(0, '/home/claude/auditoria/ferramentas')
from motor import *
from comum import *
R = 'MemstechTips__Winhance'
B = REPOS + '/' + R + '/'
cat = json.loads(ler(B + 'extras/docs-export/catalog.json'))
onde = {}
for p in glob.glob(B + 'src/Winhance.Core/Features/**/Catalogs/*.cs', recursive=True):
    t = ler(p)
    for m in re.finditer(r'\bId\s*=\s*"([^"]+)"', t):
        onde.setdefault(m.group(1), (p[len(B):], linha_de(t, m.start())))
out = []
def celulas(mat, so, s, base):
    if not mat:
        return
    cols = mat['columns']
    grupos = mat['groups']
    def grupo(i):
        for g in grupos:
            if g['startColumn'] <= i < g['startColumn'] + g['columnSpan']:
                return g
        return {}
    rec = [o for o in mat['options'] if o.get('isRecommended') or o.get('recommendedContext')]
    dfl = [o for o in mat['options'] if o.get('isWindowsDefault') or o.get('defaultContext')]
    def val(o, i):
        c = o['cells'][i] if i < len(o['cells']) else {}
        if c.get('isCheck'):
            return 'marcado'
        return c.get('text', '')
    leit = mat.get('readingCells') or []
    for i, c in enumerate(cols):
        g = grupo(i)
        k = g.get('kind') or c['kind']
        orig = ' | '.join(dict.fromkeys(val(o, i) for o in dfl))
        reco = ' | '.join(dict.fromkeys(val(o, i) for o in rec))
        todas = {o['label']: val(o, i) for o in mat['options']}
        alvos = [p['full'] for p in g.get('paths', [])] or ['']
        for a in alvos:
            r = dict(base, so=so, original=orig, dado=reco or '', opcoes=todas, rotulo_padrao=', '.join(o['label'] for o in dfl), rotulo_recomendado=', '.join(o['label'] for o in rec))
            if k == 'Registry' or c['kind'] == 'Value':
                r.update(tipo='registro', acao=('remover valor' if reco == 'deletes value' else 'remover chave' if reco == 'deletes key' else 'definir') if reco else 'definir (opção do usuário)', chave=chave(a), valor=c['header'], tipo_valor=tipo(c.get('typeName')))
            elif k in ('ScheduledTask',) or c['kind'] == 'Task':
                r.update(tipo='tarefa', acao=reco or 'opção do usuário', chave=(a or c['header']), valor='', tipo_valor='')
            elif k in ('Power', 'PowerPlan') or c['kind'] == 'Power':
                r.update(tipo='energia (powercfg)', acao='definir' if reco else 'definir (opção do usuário)', chave=(a or g.get('label') or ''), valor=c['header'], tipo_valor=c.get('typeName', ''))
            else:
                r.update(tipo='script ou arquivo', acao=k, chave=a or c['header'], valor=c['header'], tipo_valor=c.get('typeName', ''))
            out.append(r)
for f in cat['features']:
    for s in f['settings']:
        arq, lin = onde.get(s['id'], ('extras/docs-export/catalog.json', 0))
        av = s['availability']
        base = dict(arquivo=arq, linha=lin, grupo=s['id'], nome=s['name'], descricao=s['description'], categoria_origem=f['id'] + ' / ' + (s.get('group') or ''), condicao=json.dumps({k: v for k, v in av.items() if v and k != 'message'}, ensure_ascii=False), preferencia=s['isSubjectivePreference'], avisos=s.get('optionWarnings'), codigo=[x for x in (s['matrix'].get('codeBlocks') or [])], notas=s['matrix'].get('notes'), sentido='aplicar', desfaz='padrão do Windows declarado')
        m10 = s.get('matrixWin10')
        if not m10 or json.dumps([m10['columns'], m10['options'], [g.get('paths') for g in m10['groups']]]) == json.dumps([s['matrix']['columns'], s['matrix']['options'], [g.get('paths') for g in s['matrix']['groups']]]):
            celulas(s['matrix'], 'W10 e W11' if m10 else 'W11', s, base)
        else:
            celulas(s['matrix'], 'W11', s, base)
            celulas(m10, 'W10', s, base)
ta = ler(B + 'src/Winhance.Core/Features/SoftwareApps/Catalogs/WindowsAppDefinitions.cs')
for m in re.finditer(r'AppxPackageNames?\s*=\s*(\[[^\]]*\]|"[^"]+")', ta):
    for n in re.findall(r'"([^"]+)"', m.group(1)):
        out.append(dict(arquivo='src/Winhance.Core/Features/SoftwareApps/Catalogs/WindowsAppDefinitions.cs', linha=linha_de(ta, m.start()), grupo='WindowsApps', nome=n, categoria_origem='Aplicativos', sentido='aplicar', condicao='', tipo='aplicativo', acao='remover', chave=n, valor='', tipo_valor='', dado='', so='W10 e W11'))
print(R, gravar(R, out))
