import sys, json
sys.path.insert(0, '/home/claude/auditoria/ferramentas')
from motor import *
from comum import *
R = 'QuakedK__Oneclick'
t = open('/home/claude/auditoria/repos_extra/oneclick/Oneclick-V8.3.bat', 'rb').read().decode('utf-8', 'replace').replace('\r', '')
f = '/home/claude/auditoria/dados/brutos/%s.jsonl' % R
velhas = [r for r in (json.loads(l) for l in open(f)) if r.get('launcher') != 'release']
nov = bat_linhas('Oneclick-V8.3.bat (publicado em Releases)', t, dict(grupo='', nome='', condicao='', definido_em='', padrao='', sentido='aplicar'))
for r in nov: r['launcher'] = 'release'
print(len(velhas), len(nov), gravar(R, velhas + nov))
