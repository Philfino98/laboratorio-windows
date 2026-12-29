import sys, json, glob, os, collections
sys.path.insert(0, '/home/claude/auditoria/ferramentas')
from comum import *
DADOS = '/home/claude/auditoria/dados'
PADS = [
    ('registro', r'(?i)(\breg(\.exe)?["\']?\s+(add|delete|import)\b|\b(Set|New|Remove)-ItemProperty\b|\bSet-Registry|Registry\.SetValue|\.SetValue\(|DeleteValue\(|DeleteSubKey|^\s*"[^"]+"\s*=\s*(dword|hex|"|-))'),
    ('serviço', r'(?i)(\bsc(\.exe)?\s+(config|stop|delete|start)\b|\b(Set|Stop|Start)-Service\b|\bnet\s+(stop|start)\b)'),
    ('tarefa', r'(?i)(\bschtasks(\.exe)?\b|\b(Disable|Unregister|Enable|Register|Stop)-ScheduledTask\b)'),
    ('boot', r'(?i)\bbcdedit(\.exe)?\b.*(set|deletevalue|/default|/timeout)'),
    ('energia', r'(?i)\bpowercfg(\.exe)?\b'),
    ('rede', r'(?i)(\bnetsh\b|\b(Set|Disable|Enable)-Net\w+)'),
    ('recursos/apps', r'(?i)(Remove-Appx|\bdism(\.exe)?\b|(Dis|En)able-WindowsOptionalFeature|Remove-WindowsCapability|MMAgent|fsutil)'),
]
EXT = ('.bat', '.cmd', '.ps1', '.psm1', '.reg', '.nt')
alvo = sys.argv[1:] or sorted(os.path.basename(f)[:-6] for f in glob.glob(DADOS + '/brutos/*.jsonl'))
tot = []
for R in alvo:
    rows = [json.loads(l) for l in open(DADOS + '/brutos/%s.jsonl' % R)]
    pos = collections.defaultdict(set)
    for r in rows:
        try: pos[r['arquivo']].add(int(r['linha'] or 0))
        except Exception: pass
        m = re.match(r'(.*):(\d+)$', str(r.get('definido_em') or ''))
        if m: pos[m.group(1)].add(int(m.group(2)))
    c = collections.Counter(); f = collections.Counter(); faltam = []
    for rel in arquivos(R):
        if not rel.lower().endswith(EXT): continue
        t = ler(REPOS + '/' + R + '/' + rel)
        for i, l in enumerate(t.split('\n')):
            s = l.strip()
            if not s or s[0] in '#;' or re.match(r'(?i)^(::|rem\b|echo\b|write-(host|output|log|verbose)|@?echo)', s): continue
            for nome, p in PADS:
                if re.search(p, s):
                    c[nome] += 1
                    if not any((i + 1 + d) in pos[rel] for d in range(-6, 3)):
                        f[nome] += 1; faltam.append((nome, rel, i + 1, s[:150]))
                    break
    a = sum(c.values()); b = sum(f.values())
    print('%-46s linhas %6d  sem linha extraída %5d  cobertura %5.1f%%  %s' % (R, a, b, 100 * (a - b) / a if a else 100, dict(f)))
    json.dump(faltam, open('/tmp/falta_%s.json' % R, 'w'))
