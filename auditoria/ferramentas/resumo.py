import json, collections, re, csv
D = '/home/claude/auditoria/dados/'
C = json.load(open(D + 'consolidado.json'))
S = collections.defaultdict(lambda: collections.defaultdict(set))
DES = collections.defaultdict(set); COND = collections.defaultdict(set)
SEG = {
 'desliga Defender': r'(windows defender\|disableantispyware|disablerealtimemonitoring|disableantivirus|disablebehaviormonitoring|serviço\|windefend|serviço\|wdfilter)',
 'desliga SmartScreen': r'(enablesmartscreen|smartscreenenabled|enablewebcontentevaluation|smartscreen\.exe)',
 'desliga UAC': r'(enablelua|consentpromptbehavioradmin)',
 'desliga Firewall': r'(enablefirewall|serviço\|mpssvc|advfirewall)',
 'desliga VBS/HVCI': r'(enablevirtualizationbasedsecurity|hypervisorenforcedcodeintegrity|hypervisorlaunchtype)',
 'desliga mitigações': r'(featuresettingsoverride\b|mitigationoptions|disableexceptionchainvalidation|kernelsehopenabled)',
 'desliga Windows Update': r'(serviço\|wuauserv|serviço\|usosvc|serviço\|waasmedicsvc|noautoupdate|wuserver)',
 'desliga lista de drivers vulneráveis': r'vulnerabledriverblocklistenable',
 'apaga/desliga restauração': r'(vssadmin|systemrestore\|disablesr|systemrestore\|disableconfig)',
}
seg = collections.defaultdict(lambda: collections.defaultdict(list))
OK = {'desliga Defender': ('1', 'desativado', '⟨remover'), 'desliga SmartScreen': ('0', 'Off', 'off', '⟨remover chave⟩'), 'desliga UAC': ('0',), 'desliga Firewall': ('0', 'desativado'), 'desliga VBS/HVCI': ('0', 'off', 'Off'), 'desliga mitigações': ('3', '1', '2', '0'), 'desliga Windows Update': ('desativado', '1'), 'desliga lista de drivers vulneráveis': ('0',)}
for x in C:
    for u in x['usos']:
        k = (x['chave'], x['valor'], u['dado'])
        if u['s'] == 'aplicar':
            S[u['p']][x['tipo']].add(k)
            if u['orig']: DES[u['p']].add(x['id'])
            for n, r in SEG.items():
                if re.search(r, x['id']):
                    if n in OK and not str(u['dado']).startswith(OK[n]): continue
                    seg[u['p']][n].append((x['chave'][-50:], x['valor'], u['dado'], u['arq'], u['g'][:50], u['pad']))
        else: DES[u['p']].add(x['id'])
json.dump({p: {n: v[:12] for n, v in d.items()} for p, d in seg.items()}, open(D + 'seguranca.json', 'w'), ensure_ascii=False, indent=1)
out = []
for p, t in S.items():
    ids = {(a, b) for ty in t for a, b, c in t[ty]}
    apl = {x['id'] for x in C if p in x['aplicam']}
    out.append((len(apl), p, {ty[:22]: len({(a, b) for a, b, c in v}) for ty, v in sorted(t.items(), key=lambda z: -len(z[1]))}, len(apl & DES[p]), {n: len(v) for n, v in seg[p].items()}))
for n, p, t, d, s in sorted(out, reverse=True):
    print(p[:42].ljust(42), 'itens', n, '| com volta declarada', d, '%d%%' % (100 * d / n if n else 0), '|', list(t.items())[:6]); print('        ', s)
