import json, re, sys
sys.path.insert(0, '/home/claude/auditoria/ferramentas')
from motor import *
from comum import *
R = 'Raphire__Win11Debloat'
B = REPOS + '/' + R + '/'
F = json.loads(ler(B + 'Config/Features.json'))['Features']
D = json.loads(ler(B + 'Config/DefaultSettings.json'))
pad = {}
for s in D.get('Settings', D if isinstance(D, list) else []):
    if isinstance(s, dict):
        pad[s.get('Name')] = s.get('Value')
lang = {}
L = {}
for x in arquivos(R):
    if x.startswith('Config/Languages/en-US/') and x.endswith('.json'):
        L[x.split('/')[-1][:-5]] = json.loads(ler(B + x))
def achatar(o, p=''):
    if isinstance(o, dict):
        for k, v in o.items():
            achatar(v, p + '.' + k if p else k)
    else:
        lang[p] = o
achatar(L)
def rotulo(fid):
    for k, v in lang.items():
        if k.split('.')[-1] in ('Label', 'label', 'Name') and ('.' + fid + '.') in ('.' + k + '.'):
            return v
    for k, v in lang.items():
        if k.endswith('.' + fid) and isinstance(v, str):
            return v
    return ''
mapa = {}
for f in F:
    for campo, sent in (('RegistryKey', 'aplicar'), ('RegistryUndoKey', 'desfazer')):
        if f.get(campo):
            mapa.setdefault(f[campo].lower(), []).append((f, sent))
out = []
sem = []
for rel in arquivos(R):
    if not rel.lower().endswith('.reg') or rel.startswith('Regfiles/Sysprep/'):
        continue
    nome = rel.split('/')[-1].lower()
    fs = mapa.get(nome)
    if not fs:
        sem.append(rel)
        fs = [(dict(FeatureId='(arquivo sem função no Features.json)', Category=None), 'desfazer' if '/Undo/' in rel else 'aplicar')]
    for f, sent in fs:
        v = [x for x in (('mín ' + str(f.get('MinVersion'))) if f.get('MinVersion') else '', ('máx ' + str(f.get('MaxVersion'))) if f.get('MaxVersion') else '') if x]
        ex = dict(grupo=f['FeatureId'], nome=rotulo(f['FeatureId']) or f['FeatureId'], categoria_origem=f.get('Category') or '', sentido=sent, so='build ' + ', '.join(v) if v else 'W10 e W11', padrao='padrão (-RunDefaults)' if pad.get(f['FeatureId']) else 'opcional', desfaz=f.get('RegistryUndoKey') or 'não tem')
        out += reg_arquivo(rel, ler(B + rel), ex)
A = json.loads(ler(B + 'Config/Apps.json'))
ta = ler(B + 'Config/Apps.json')
for a in A.get('Apps', []):
    ids = a.get('AppId')
    for i in (ids if isinstance(ids, list) else [ids]):
        p = ta.find('"' + str(i) + '"')
        out.append(dict(arquivo='Config/Apps.json', linha=linha_de(ta, p), grupo='RemoveApps', nome=a.get('FriendlyName'), categoria_origem='Aplicativos', descricao=a.get('Description', ''), sentido='aplicar', condicao='', padrao='padrão (-RunDefaults)' if a.get('SelectedByDefault') else 'opcional', tipo='aplicativo', acao='remover', chave=i, valor='', tipo_valor='', dado='', risco_autor=a.get('Recommendation', '')))
psi = [dict(texto=ler(B + x), rel=x, base=0, extra=dict(padrao='função interna')) for x in arquivos(R) if x.endswith('.ps1') and not x.startswith(('Tests/', 'Tools/'))]
out += ps_linhas(psi)
print(R, gravar(R, out), 'sem funcao:', sem[:20], 'rotulo exemplo:', rotulo('DisableTelemetry'))
