import sys
sys.path.insert(0, '/home/claude/auditoria/ferramentas')
from motor import *
from comum import *
R = 'farag2__Sophia-Script-for-Windows'
B = REPOS + '/' + R + '/'
out = []
for pasta, so in (('src/Sophia_Script_for_Windows_11', 'W11'), ('src/Sophia_Script_for_Windows_10', 'W10')):
    pre = [x for x in arquivos(R) if x == pasta + '/Sophia.ps1'][0]
    t = ler(B + pre)
    ativos = {}
    comentados = {}
    for i, l in enumerate(t.split('\n')):
        m = re.match(r'^\s*(#\s*)?([A-Z][A-Za-z0-9]+(?:-[A-Z][A-Za-z0-9]+)*)((?:\s+-\w+(?:\s+[^#\s-][^#]*)?)*)\s*$', l)
        if m:
            (comentados if m.group(1) else ativos)[(m.group(2).lower(), (re.search(r'-(\w+)', m.group(3)) or [None, ''])[1].lower())] = i + 1
    mod = pasta + '/Module/Sophia.psm1'
    rs = ps_linhas([dict(texto=ler(B + mod), rel=mod, base=0, extra=dict(so=so))])
    for r in rs:
        f = r['grupo']
        m = re.search(r"ParameterSetName\s*=\s*[\"'](\w+)[\"']", r['condicao'])
        ps = m.group(1) if m else ''
        r['estado'] = ps
        k = (f, ps.lower())
        r['padrao'] = 'ativo no preset (linha %d)' % ativos[k] if k in ativos else ('ativo no preset (linha %d)' % ativos[(f, '')] if (f, '') in ativos and not ps else 'comentado no preset' if k in comentados or (f, '') in comentados else 'fora do preset')
        r['nome'] = f + (' -' + ps if ps else '')
        r['sentido'] = 'aplicar' if k in ativos or (f, '') in ativos else 'desfazer ou alternativa'
    out += rs
print(R, gravar(R, out))
