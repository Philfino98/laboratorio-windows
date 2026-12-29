import sys, re, json
sys.path.insert(0, '/home/claude/auditoria/ferramentas')
from comum import *
R = 'zoicware__ZOICWARE'; A = 'src/zFunctions.psm1'
f = '/home/claude/auditoria/dados/brutos/%s.jsonl' % R
rows = [json.loads(l) for l in open(f)]
rows = [r for r in rows if r.get('grupo') != 'FixUploadBufferBloat']
t = ler(REPOS + '/' + R + '/' + A).split('\n')
ini = next(i for i, l in enumerate(t) if l.startswith('function FixUploadBufferBloat'))
fim = next(i for i, l in enumerate(t[ini + 1:], ini + 1) if l.startswith('function ') or l.startswith('Export-ModuleMember -Function FixUploadBufferBloat'))
desf = next(i for i, l in enumerate(t[ini:fim], ini) if 'elseif ($Disable)' in l)
n = 0
def por(i, **k):
    global n
    r = dict(arquivo=A, linha=i + 1, grupo='FixUploadBufferBloat', condicao='', definido_em='', tipo_valor='', padrao='', sentido='aplicar' if i < desf else 'desfazer', projeto='zoicware/ZOICWARE', commit='2363922c51', valor='', dado='')
    r.update(k); rows.append(r); n += 1
for i in range(ini, fim):
    s = re.sub(r'\s+#.*$', '', t[i].strip()).rstrip(';').strip()
    m = re.search(r"(Set|Remove)-ItemProperty\s+(['\"])(HK\w+:[^'\"]+)\2\s+('[^']+'|\S+)\s*(.*)", s)
    if m:
        k = m.group(3).replace('HKLM:', 'HKLM').replace('$_', '⟨GUID da placa⟩'); v = m.group(4).strip("'")
        if m.group(1) == 'Set':
            q = re.match(r"(\$\([^)]*\)|\S+)\s+-type\s+(\w+)", m.group(5))
            d = q.group(1)
            d = {'0xffffffff': '4294967295', '0xffff': '65535', '$(2048 * 4096)': '8388608'}.get(d, d)
            por(i, tipo='registro', acao='definir', chave=k, valor=v, dado=d, tipo_valor=q.group(2).upper())
        else: por(i, tipo='registro', acao='remover valor', chave=k, valor=v)
        continue
    if s.lower().startswith('netsh '):
        for r in comando(s): por(i, **{k: v for k, v in r.items() if k in ('tipo', 'acao', 'chave', 'valor', 'dado', 'tipo_valor')})
        continue
    m = re.match(r"(Set-NetAdapterAdvancedProperty) .*-RegistryKeyword '([^']+)' -RegistryValue (\S+)", s)
    if m: por(i, tipo='rede (PowerShell)', acao='definir', chave='propriedade da placa: ' + m.group(2), dado=m.group(3)); continue
    m = re.match(r"((?:Set|Enable|Disable)-Net\w+|New-NetQosPolicy|Remove-NetQosPolicy|New-Item)\s*(.*)", s)
    if m and m.group(1) != 'New-Item': por(i, tipo='rede (PowerShell)', acao=m.group(1).lower(), chave=re.sub(r'\s*-(ea 0|Confirm:\$False)', '', m.group(2)).replace('$_', '⟨placa⟩'))
with open(f, 'w') as g:
    for r in rows: g.write(json.dumps(r, ensure_ascii=False) + '\n')
print('acrescentadas', n, 'total', len(rows))
