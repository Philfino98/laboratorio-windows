import re
import sys

import yaml

arq, nivel, saida = sys.argv[1], sys.argv[2], sys.argv[3]
D = yaml.load(open(arq, encoding='utf-8'), Loader=getattr(yaml, 'CSafeLoader', yaml.SafeLoader))
F = {f['name']: f for f in D['functions']}
TOK = re.compile(r'\{\{\s*(.*?)\s*\}\}', re.S)


def linhas_ps(c):
    if not c or not re.search(r'[\r\n]', c):
        return c
    c = re.sub(r'<#.*?#>|#(.*)', lambda m: m.group(0) if m.group(1) is None else ('<# %s #>' % m.group(1).strip() if m.group(1).strip() else '<##>'), c)

    def here(m):
        q = m.group(1)
        return q + ("'+\"`r`n\"+'" if q == "'" else '`r`n').join(re.split(r'\r\n|\r|\n', m.group(2).replace(q, "''" if q == "'" else '`"'))) + q
    c = re.sub(r"""@(['"])\s*(?:\r\n|\r|\n)((?:.|\n|\r)+?)(?:\r\n|\r|\n)\1@""", here, c)
    c = re.sub(r' +`\s*(?:\r\n|\r|\n)\s*', ' ', c)
    c = re.sub(r'\s*\{[\r\n]\s*', ' { ', c)
    c = re.sub(r'\s*\}[\r\n]\s*(?=elseif|else|catch|finally|until)', ' } ', c)
    base = c
    c = re.sub(r'\s*\}[\r\n]\s*(?=while)', lambda m: ' } ' if re.search(r'do\s*\{[^\r\n]*$', base[:m.start()]) else m.group(0), c)
    l = [x.strip() for x in re.split(r'\r\n|\r|\n', c) if x.strip()]
    return ' '.join(x if i == len(l) - 1 or x.endswith(';') else x + ';' for i, x in enumerate(l))


ANINHADO = '{{ . {{ with $elevateToTrustedInstaller }} | inlinePowershell {{ end }} }}'
PIPES = {'inlinePowerShell': linhas_ps, 'escapeDoubleQuotes': lambda s: s.replace('"', '"^""')}


def modelo(s, p):
    if not isinstance(s, str):
        return s
    s = s.replace(ANINHADO, '{{ $setupCode }}')
    pilha = []

    def corre(pos):
        o = ''
        while True:
            m = TOK.search(s, pos)
            if not m:
                return o + s[pos:], len(s)
            o += s[pos:m.start()]
            pos = m.end()
            e = m.group(1)
            if e == 'end':
                return o, pos
            w = re.match(r'with\s+\$(\w+)', e)
            if w:
                v = p.get(w.group(1))
                pilha.append(v)
                c, pos = corre(pos)
                pilha.pop()
                if v not in (None, '', False):
                    o += c
                continue
            x = [y.strip() for y in e.split('|')]
            v = pilha[-1] if x[0] == '.' else p.get(x[0][1:])
            v = '' if v is None else str(v)
            for q in x[1:]:
                v = PIPES[q](v)
            o += v
    return corre(0)[0]


def chamar(c, p):
    o = []
    for x in c if isinstance(c, list) else [c]:
        q = {}
        for k, v in (x.get('parameters') or {}).items():
            r = modelo(v, p)
            q[k] = ('true' if r else '') if isinstance(r, bool) else r
        f = F[x['function']]
        o += chamar(f['call'], q) if 'call' in f else [modelo(f['code'], q)]
    return o


L = ['@echo off', 'setlocal EnableExtensions DisableDelayedExpansion']
n = 0


def andar(a):
    global n
    for x in a:
        if 'children' in x:
            andar(x['children'])
            continue
        r = x.get('recommend')
        if r == 'standard' or (nivel == 'strict' and r == 'strict'):
            n += 1
            c = '\n'.join(y for y in (chamar(x['call'], {}) if 'call' in x else [x['code']]) if y and y.strip())
            L.extend(['echo --- ' + re.sub(r'[&|<>^%"]', ' ', x['name']), c])


andar(D['actions'])
L.append('exit /b 0')
open(saida, 'w', encoding='utf-8', newline='').write('\r\n'.join('\n'.join(L).split('\n')))
print('%d ajustes, %d linhas' % (n, len(L)))
