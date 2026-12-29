import sys, json
sys.path.insert(0, '/home/claude/auditoria/ferramentas')
from comum import *
R = 'HotCakeX__Harden-Windows-Security'
T = {1: 'SZ', 2: 'EXPAND_SZ', 3: 'BINARY', 4: 'DWORD', 7: 'MULTI_SZ', 11: 'QWORD'}
out = []
for rel in arquivos(R):
    if not re.match(r'Harden System Security/Resources/[A-Za-z_]+\.json$', rel): continue
    t = ler(REPOS + '/' + R + '/' + rel)
    d = json.loads(t.lstrip('\ufeff'))
    if not isinstance(d, list) or not d or 'KeyName' not in d[0]: continue
    for x in d:
        p = t.find(x.get('ID') or '§'); l = linha_de(t, p) if p > 0 else 1
        out.append(dict(arquivo=rel, linha=l, grupo=x.get('FriendlyName') or x['ValueName'], nome=x.get('FriendlyName') or '', categoria_origem=rel.split('/')[-1][:-5], condicao='', definido_em='', padrao='categoria do programa', sentido='aplicar', tipo='registro', acao='definir', chave=chave(('HKLM\\' if x.get('Hive') == 0 else 'HKCU\\') + x['KeyName']), valor=x['ValueName'], tipo_valor=T.get(x['Type'], ''), dado=str(x.get('RegValue') or ''), nota=x.get('URL') or ''))
print(R, gravar(R, out))
