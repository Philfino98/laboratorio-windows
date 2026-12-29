import sys, time
sys.path.insert(0, '/home/claude/auditoria/ferramentas')
from motor import *
from comum import *
IGN = {
    'HotCakeX__Harden-Windows-Security': r'(?i)test|/bin/|\.cs$',
    'simeononsecurity__Windows-Optimize-Debloat': r'PSWindowsUpdate',
    'ntdevlabs__tiny11builder': r'(?i)test',
    'nohuto__regkit': r'.',
    'TairikuOokami__Windows': r'^$',
}
R = sys.argv[1]
t = time.time()
out = generico(R, ignorar=IGN.get(R))
for r in out:
    rel = r['arquivo'].lower()
    r.setdefault('padrao', '')
    if re.search(r'(?i)(revert|undo|restore|default|unapply|enable optional|\[revert\]|reset)', r['arquivo'].split('/')[-1] + '/' + '/'.join(r['arquivo'].split('/')[-2:-1])):
        r['sentido'] = 'desfazer'
    else:
        r.setdefault('sentido', 'aplicar')
md = []
for rel in arquivos(R):
    if rel.lower().endswith('.md') and R in ('nohuto__win-config', 'valleyofdoom__PC-Tuning', 'djdallmann__GamingPCSetup', 'AlchemyTweaks__Verified-Tweaks', 'BoringBoredom__PC-Optimization-Hub', 'denis-g__windows10-latency-optimization'):
        tx = ler(REPOS + '/' + R + '/' + rel)
        for r in blocos_reg(tx):
            md.append(dict(arquivo=rel, grupo='documentação', condicao='', definido_em='', padrao='texto do guia', sentido='aplicar', **r))
        for i, l in enumerate(tx.split('\n')):
            l2 = l.strip().strip('`').strip()
            if re.match(r'(?i)^(reg(\.exe)?\s+(add|delete)|bcdedit|powercfg|netsh|sc(\.exe)?\s+(config|stop)|fsutil|schtasks|dism)\b', l2):
                for r in shell_linhas(l2):
                    md.append(dict(arquivo=rel, linha=i + 1, grupo='documentação', condicao='', definido_em='', padrao='texto do guia', sentido='aplicar', **r))
out += md
print(R, gravar(R, out), '%.0fs' % (time.time() - t))
