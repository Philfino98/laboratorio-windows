import json, re, sys
sys.path.insert(0, '/home/claude/auditoria/ferramentas')
from motor import *
from comum import *
R = 'ChrisTitusTech__winutil'
B = REPOS + '/' + R + '/'
out = []
txt = ler(B + 'config/tweaks.json')
t = json.loads(txt, strict=False)
pre = json.loads(ler(B + 'config/preset.json'), strict=False)
frag = []
for tid, v in t.items():
    p0 = txt.index('"' + tid + '"')
    pos = p0
    ps = [k for k in ('Minimal', 'Standard', 'Advanced') if tid in pre.get(k, [])]
    base = dict(arquivo='config/tweaks.json', grupo=tid, nome=v.get('Content'), categoria_origem=v.get('category'), descricao=v.get('Description', ''), padrao=('preset ' + ', '.join(ps)) if ps else 'opcional', condicao='', definido_em='', desfaz='')
    for r in v.get('registry', []):
        q = txt.find('"' + r['Name'].replace('\\', '\\\\') + '"', pos)
        pos = q if q > 0 else pos
        tv = tipo(r.get('Type'))
        d = r.get('Value')
        rem = str(d) == '<RemoveEntry>'
        for cam in ([r['Path']] if isinstance(r['Path'], str) else r['Path']):
            out.append(dict(base, linha=linha_de(txt, pos), tipo='registro', acao='remover valor' if rem else 'definir', chave=chave(cam), valor=r['Name'], tipo_valor=tv, dado='' if rem else dado(d, tv), original=dado(r.get('OriginalValue'), tv), desfaz='OriginalValue'))
    for s in v.get('service', []):
        q = txt.find('"' + s['Name'] + '"', pos)
        out.append(dict(base, linha=linha_de(txt, q if q > 0 else pos), tipo='serviço', acao=MODO.get(str(s['StartupType']).lower(), s['StartupType']), chave=s['Name'], valor='', tipo_valor='', dado='', original=MODO.get(str(s.get('OriginalType', '')).lower(), s.get('OriginalType', '')), desfaz='OriginalType'))
    for campo, ac in (('InvokeScript', 'aplicar'), ('UndoScript', 'desfazer')):
        for s in v.get(campo, []):
            q = txt.find('"' + campo + '"', p0)
            frag.append(dict(texto=s, rel='config/tweaks.json', base=linha_de(txt, q), extra=dict({k: x for k, x in base.items() if k not in ('arquivo', 'condicao', 'definido_em')}, sentido=ac, desfaz='UndoScript' if v.get('UndoScript') else 'não declarado')))
out += ps_linhas(frag)
a = json.loads(ler(B + 'config/appx.json'), strict=False)
ta = ler(B + 'config/appx.json')
for k, v in a.items():
    out.append(dict(arquivo='config/appx.json', linha=linha_de(ta, ta.index('"' + k + '"')), grupo=k, nome=v.get('content') or v.get('Content'), categoria_origem='AppX', descricao=v.get('description', ''), padrao='preset AppxDefault' if k in pre.get('AppxDefault', []) else 'opcional', condicao='', tipo='aplicativo', acao='remover', chave=v.get('PackageName') or v.get('packageName') or v.get('appx') or k, valor='', tipo_valor='', dado='', desfaz='reinstalar pela Loja'))
f = json.loads(ler(B + 'config/feature.json'), strict=False)
tf = ler(B + 'config/feature.json')
fr = []
for k, v in f.items():
    l = linha_de(tf, tf.index('"' + k + '"'))
    for x in v.get('feature', []):
        out.append(dict(arquivo='config/feature.json', linha=l, grupo=k, nome=v.get('Content'), categoria_origem=v.get('category', ''), descricao=v.get('Description', ''), padrao='opcional', condicao='', tipo='recurso do Windows', acao='ativar', chave=x, valor='', tipo_valor='', dado=''))
    for s in v.get('InvokeScript', []):
        fr.append(dict(texto=s, rel='config/feature.json', base=l, extra=dict(grupo=k, nome=v.get('Content'), categoria_origem=v.get('category', ''), padrao='opcional')))
out += ps_linhas(fr)
psi = [dict(texto=ler(B + x), rel=x, base=0, extra=dict(padrao='função interna')) for x in arquivos(R) if x.endswith(('.ps1', '.psm1')) and not re.match(r'(pester|tools|lint|scripts/)', x) or x == 'scripts/main.ps1' or x == 'scripts/start.ps1']
out += ps_linhas([x for x in psi if x['rel'].endswith('.ps1')])
print(R, gravar(R, out))
