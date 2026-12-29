import json, re, subprocess, sys, os
sys.path.insert(0, '/home/claude/auditoria/ferramentas')
from motor import *
from comum import *
R = 'Atlas-OS__Atlas'
B = REPOS + '/' + R + '/'
P = 'package/Executables/AtlasModules/'
al = [x for x in arquivos(R) if x.endswith('.psd1') and x.startswith((P + 'Scripts/Tweaks/', P + 'Toggles/')) and not x.endswith('manifest.psd1')]
open('/tmp/atlas_l.txt', 'w').write('\n'.join(B + x for x in al))
subprocess.run([PWSH, '-NoProfile', '-File', '/home/claude/auditoria/ferramentas/psd1_json.ps1', '-Lista', '/tmp/atlas_l.txt', '-Saida', '/tmp/atlas_j.jsonl'], check=True, cwd='/tmp', env=dict(os.environ, POWERSHELL_TELEMETRY_OPTOUT='1'))
man = ler(B + P + 'Scripts/Tweaks/tweaks.manifest.psd1')
desab = set(re.findall(r"Slug\s*=\s*'([^']+)'\s*;?\s*\n?\s*Reason", man))
out = []
lst = lambda v: v if isinstance(v, list) else ([v] if v else [])
def linhas(d, rel, txt, base, sent):
    pos = [0]
    def onde(s):
        i = txt.find(s, pos[0])
        if i < 0:
            i = txt.find(s)
        if i >= 0:
            pos[0] = i
        return linha_de(txt, max(i, 0))
    for r in lst(d.get('Registry')):
        op = r.get('Operation', 'Set')
        t = tipo(r.get('Type'))
        dv = r.get('Data')
        if t == 'BINARY' and isinstance(dv, list):
            dv = ''.join('%02x' % int(x) for x in dv)
        out.append(dict(base, linha=onde("'" + str(r.get('Name', '')) + "'"), sentido=sent, tipo='registro', acao={'Set': 'definir', 'Delete': 'remover valor', 'DeleteKey': 'remover chave', 'AddKey': 'criar chave'}.get(op, op), chave=chave(r['Path']), valor=(r.get('Name') or '(padrão)') if op in ('Set', 'Delete') else '', tipo_valor=t, dado=dado(dv, t) if op == 'Set' else '', nota=json.dumps({k: v for k, v in r.items() if k not in ('Path', 'Name', 'Type', 'Data', 'Operation')}, ensure_ascii=False) if set(r) - {'Path', 'Name', 'Type', 'Data', 'Operation'} else ''))
    for s in lst(d.get('Services')):
        op = s.get('Operation', 'Change')
        out.append(dict(base, linha=onde("'" + s['Name'] + "'"), sentido=sent, tipo='serviço', acao=MODO.get(str(s.get('StartupType')), str(s.get('StartupType'))) if op == 'Change' else {'Stop': 'parar', 'Start': 'iniciar'}.get(op, op), chave=s['Name'], valor='', tipo_valor='', dado=''))
    for s in lst(d.get('ScheduledTasks')):
        out.append(dict(base, linha=onde(s['Path'].split('\\')[-1]), sentido=sent, tipo='tarefa', acao='ativar' if s.get('Operation') == 'Enable' else 'desativar', chave=s['Path'], valor='', tipo_valor='', dado=''))
    for s in lst(d.get('Toggle')):
        out.append(dict(base, linha=onde("'" + s['Name'] + "'"), sentido=sent, tipo='interruptor do Atlas', acao=s['State'], chave=s['Name'], valor='', tipo_valor='', dado=''))
    for s in lst(d.get('Run')):
        c = '"' + s['Exe'].replace('{windir}', '%SystemRoot%') + '" ' + ' '.join(('"' + a + '"' if re.search(r'[\s&|]', a) else a) for a in lst(s.get('Args')))
        rs = shell_linhas(c) or [dict(tipo='execução de programa', acao=os.path.basename(s['Exe'].replace('\\', '/')), chave=c, valor='', tipo_valor='', dado='')]
        for x in rs:
            out.append(dict(base, linha=onde(s['Exe']), sentido=sent, **x))
    for s in lst(d.get('RemovePaths')):
        out.append(dict(base, linha=onde(s['Path']), sentido=sent, tipo='arquivo', acao='apagar', chave=s['Path'], valor='', tipo_valor='', dado=''))
for l in open('/tmp/atlas_j.jsonl', encoding='utf-8'):
    j = json.loads(l)
    rel = j['caminho'][len(B):]
    if 'erro' in j:
        out.append(dict(arquivo=rel, linha=1, tipo='aviso da análise', acao='erro', chave=j['erro'], valor='', tipo_valor='', dado='', grupo='', condicao=''))
        continue
    d = j['dados']
    txt = ler(B + rel)
    tw = 'Scripts/Tweaks/' in rel
    slug = rel.split('Scripts/Tweaks/')[-1][:-5] if tw else rel.split('Toggles/')[-1][:-5]
    cond = {k: d[k] for k in ('Option', 'Arch', 'MinBuild', 'MaxBuild', 'OnUpgrade', 'RunAs') if d.get(k)}
    base = dict(arquivo=rel, grupo=slug, nome=d.get('Name'), descricao=d.get('Description', ''), categoria_origem=('instalação / ' if tw else 'interruptor / ') + slug.split('/')[0], condicao=json.dumps(cond, ensure_ascii=False) if cond else '', definido_em='', so='W11', padrao=('desativado no manifesto' if slug in desab else ('só com a opção ' + d['Option'] if d.get('Option') else 'sempre na instalação')) if tw else 'escolha do usuário')
    if tw:
        linhas(d, rel, txt, base, 'aplicar')
    else:
        linhas(d, rel, txt, base, 'aplicar')
        for s in lst(d.get('States')):
            linhas(s, rel, txt, dict(base, nome='%s: %s' % (d.get('Name'), s.get('Name')), estado=s.get('Name'), launcher=s.get('Launcher', '')), 'desfazer' if re.search(r'\(default\)', str(s.get('Launcher'))) else 'aplicar')
psi = []
for x in arquivos(R):
    if x.endswith(('.ps1', '.psm1')) and x.startswith(('package/', 'app/resources/')):
        ex = dict(padrao='código de apoio', so='W11')
        psi.append(dict(texto=ler(B + x), rel=x, base=0, extra=ex))
out += ps_linhas(psi)
for x in arquivos(R):
    if x.startswith('package/') and x.lower().endswith('.reg'):
        out += reg_arquivo(x, ler(B + x), dict(padrao='arquivo de apoio', so='W11'))
print(R, gravar(R, out), 'desabilitados:', sorted(desab))
