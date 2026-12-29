import sys
sys.path.insert(0, '/home/claude/auditoria/ferramentas')
from cs import *
R = 'hellzerg__optimizer'
B = REPOS + '/' + R + '/'
out = []
frag = []
RESTA = re.compile(r'^(Enable(?!PerformanceTweaks|GamingMode|HAGS|LongPaths|LegacyVolumeSlider|TaskbarColor|FilesCompactMode|PeriodicRegistryBackup|SvcHost)|Reset|Restore(?!Classic)|Compromise|Include|Show|Install|Allow|Add)')
for rel in arquivos(R):
    if not rel.endswith('.cs') or 'Designer' in rel:
        continue
    bruto = ler(B + rel)
    t = limpar(bruto)
    c = constantes(t)
    fs = funcoes(t)
    def fn(p):
        x = [f for f in fs if f[0] <= p <= f[1]]
        return x[-1][2] if x else ''
    def add(p, d):
        f = fn(p)
        out.append(dict(arquivo=rel, linha=linha_de(t, p), grupo=f or '(dados)', nome=re.sub(r'(?<!^)(?=[A-Z][a-z])', ' ', f), condicao='', definido_em='', padrao='escolha do usuário', sentido='desfazer' if RESTA.match(f) or f.startswith(('DisablePerformanceTweaks', 'DisableGamingMode', 'DisableHAGS', 'DisableLongPaths', 'DisableLegacyVolume', 'DisableTaskbarColor', 'DisableFilesCompact')) else 'aplicar', **d))
    for m in re.finditer(r'\b(?:ActivityRegistry|Registry)\.SetValue\s*\(', t):
        a, _ = partes(t, m.end() - 1)
        if len(a) < 3:
            continue
        k = texto(a[0], c)
        tv = tipo(a[3].split('.')[-1]) if len(a) > 3 else ('DWORD' if re.match(r'^-?\d', a[2]) else 'SZ')
        add(m.start(), dict(tipo='registro', acao='definir', chave=chave(k), valor=texto(a[1], c) or '(padrão)', tipo_valor=tv, dado=dado(texto(a[2], c), tv)))
    for m in re.finditer(r'\bnew RegistryValueDefinition\s*\(', t):
        a, _ = partes(t, m.end() - 1)
        if len(a) >= 3:
            tv = tipo(a[3].split('.')[-1]) if len(a) > 3 else 'SZ'
            add(m.start(), dict(tipo='registro', acao='definir', chave=chave(texto(a[0], c)), valor=texto(a[1], c) or '(padrão)', tipo_valor=tv, dado=dado(texto(a[2], c), tv)))
    for m in re.finditer(r'\bUtilities\.TryDeleteRegistryValue(DefaultUsers)?\s*\(', t):
        a, _ = partes(t, m.end() - 1)
        if m.group(1):
            add(m.start(), dict(tipo='registro', acao='remover valor', chave='HKU\\.DEFAULT\\' + texto(a[0], c), valor=texto(a[1], c), tipo_valor='', dado=''))
        elif len(a) >= 3:
            add(m.start(), dict(tipo='registro', acao='remover valor', chave=('HKLM\\' if a[0].strip() == 'true' else 'HKCU\\') + texto(a[1], c), valor=texto(a[2], c), tipo_valor='', dado=''))
    for m in re.finditer(r'\bActivityRegistry\.(DeleteValue|DeleteSubKeyTree|DeleteSubKey|CreateSubKey)\s*\(', t):
        a, _ = partes(t, m.end() - 1)
        add(m.start(), dict(tipo='registro', acao={'DeleteValue': 'remover valor', 'CreateSubKey': 'criar chave'}.get(m.group(1), 'remover chave'), chave=chave(' '.join(texto(x, c) for x in a[:2] if x)), valor=texto(a[2], c) if m.group(1) == 'DeleteValue' and len(a) > 2 else '', tipo_valor='', dado=''))
    for m in re.finditer(r'\bUtilities\.(StopService|StartService|DisableProtectedService|EnableProtectedService|TrySetServiceStartupType|PreventProcessFromRunning|AllowProcessToRun|DisableHPET|EnableHPET|DisableHibernation|EnableHibernation|UnlockAllCores|DisableSvcHostProcessSplitting|EnableSvcHostProcessSplitting)\s*\(', t):
        a, _ = partes(t, m.end() - 1)
        n = m.group(1)
        v = texto(a[0], c) if a else ''
        if n in ('StopService', 'StartService'):
            add(m.start(), dict(tipo='serviço', acao='parar' if n[2] == 'o' else 'iniciar', chave=v, valor='', tipo_valor='', dado=''))
        elif n == 'TrySetServiceStartupType':
            add(m.start(), dict(tipo='serviço', acao=MODO.get(texto(a[1], c), texto(a[1], c)), chave=v, valor='', tipo_valor='', dado=''))
        elif 'ProtectedService' in n:
            add(m.start(), dict(tipo='serviço', acao='desativado' if n.startswith('Dis') else 'ativar', chave=v, valor='', tipo_valor='', dado='', nota='serviço protegido, muda permissões'))
        elif 'Process' in n and 'Svc' not in n:
            add(m.start(), dict(tipo='processo', acao='impedir de abrir (IFEO)' if n.startswith('Prev') else 'permitir', chave=v, valor='', tipo_valor='', dado=''))
        else:
            add(m.start(), dict(tipo='função interna', acao='chamar', chave=n, valor='', tipo_valor='', dado=', '.join(texto(x, c) or '' for x in a)))
    for m in re.finditer(r'\b(?:Utilities\.)?(RunCommand|RunProcess|RunBatchFile|RunSmbPowerShellCommand|RunPowerShell\w*)\s*\(', t):
        if re.search(r'(static|void|bool)\s+$', t[max(0, m.start() - 12):m.start()]):
            continue
        a, _ = partes(t, m.end() - 1)
        if fn(m.start()) == m.group(1):
            continue
        ps_ = []
        for x in a:
            k = re.match(r'(?:Utilities\.)?SystemToolPath\("([^"]+)"\)$', x.strip())
            v = k.group(1) if k else (texto(x, c) or '')
            if re.fullmatch(r'\d{4,}', v):
                continue
            ps_.append('"' + v + '"' if ' ' in v and not v.startswith('"') and len(a) > 2 else v)
        s = ' '.join(ps_)
        rs = shell_linhas(s)
        if 'PowerShell' in m.group(1) or re.match(r'(?i)^\S*powershell', s):
            frag.append(dict(texto=re.sub(r'(?is)^.*?-(?:command|c)\s+', '', s).strip('"'), rel=rel, base=linha_de(t, m.start()) - 1, extra=dict(grupo=fn(m.start()), nome=fn(m.start()), padrao='escolha do usuário')))
        for r in rs or [dict(tipo='execução de programa', acao=m.group(1), chave=s[:300], valor='', tipo_valor='', dado='')]:
            add(m.start(), r)
    for m in re.finditer(r'"((?=[a-z]+(?:\.exe)? )[^"\n]*(?:bcdedit|powercfg|schtasks|sc config|netsh|dism|fsutil|reg add|reg delete)[^"\n]*)"', t):
        for r in shell_linhas(m.group(1).replace('\\\\', '\\')):
            add(m.start(), r)
    for m in re.finditer(r'https?://[^\s"\\<>]+', t):
        add(m.start(), dict(tipo='endereço de rede no código', acao='referência', chave=m.group(0), valor='', tipo_valor='', dado=''))
    for m in re.finditer(r'(?s)(\w*(?:Tasks|tasks))\s*(?:=|\()\s*(?:new\s*(?:string)?\s*\[\s*\])?\s*\{(.*?)\}', t):
        for x in re.finditer(r'@?"([^"]*\\[^"]+)"', m.group(2)):
            add(m.start() + m.group(0).find(x.group(0)), dict(tipo='tarefa', acao='alternar (lista ' + m.group(1) + ')', chave=x.group(1).replace('\\\\', '\\'), valor='', tipo_valor='', dado=''))
if frag:
    out += ps_linhas(frag)
print(R, gravar(R, out))
