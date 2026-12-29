import re, sys
sys.path.insert(0, '/home/claude/auditoria/ferramentas')
from motor import *
from comum import *


def limpar(t):
    """Apaga comentários preservando posições e respeitando textos."""
    o = []
    i = 0
    n = len(t)
    while i < n:
        c = t[i]
        if c == '/' and t[i:i + 2] == '//':
            j = t.find('\n', i)
            j = n if j < 0 else j
            o.append(' ' * (j - i))
            i = j
            continue
        if c == '/' and t[i:i + 2] == '/*':
            j = t.find('*/', i)
            j = n if j < 0 else j + 2
            o.append(re.sub(r'[^\n]', ' ', t[i:j]))
            i = j
            continue
        m = re.match(r'(\$@|@\$|@)"', t[i:i + 3])
        if m:
            j = i + len(m.group(0))
            while j < n:
                if t[j] == '"':
                    if t[j:j + 2] == '""':
                        j += 2
                        continue
                    break
                j += 1
            o.append(t[i:j + 1])
            i = j + 1
            continue
        if c == '"':
            j = i + 1
            while j < n and t[j] != '"' and t[j] != '\n':
                j += 2 if t[j] == '\\' else 1
            o.append(t[i:j + 1])
            i = j + 1
            continue
        if c == "'":
            j = i + 1
            while j < n and t[j] != "'" and j < i + 8:
                j += 2 if t[j] == '\\' else 1
            o.append(t[i:j + 1])
            i = j + 1
            continue
        o.append(c)
        i += 1
    return ''.join(o)


def partes(t, i):
    """t[i] == '('. Devolve (argumentos, fim)."""
    prof = 0
    args = []
    ini = i + 1
    n = len(t)
    j = i
    while j < n:
        c = t[j]
        m = re.match(r'(\$@|@\$|@|\$)?"', t[j:j + 3])
        if m:
            verb = '@' in (m.group(1) or '')
            j += len(m.group(0))
            while j < n:
                if t[j] == '"':
                    if verb and t[j:j + 2] == '""':
                        j += 2
                        continue
                    break
                j += 2 if (not verb and t[j] == '\\') else 1
            j += 1
            continue
        if c == "'":
            j += 3 if t[j + 1] != '\\' else 4
            continue
        if c in '([{':
            prof += 1
        elif c in ')]}':
            prof -= 1
            if prof == 0:
                args.append(t[ini:j].strip())
                return [a for a in args if a != ''], j
        elif c == ',' and prof == 1:
            args.append(t[ini:j].strip())
            ini = j + 1
        j += 1
    return args, n


def texto(e, consts=None):
    """Valor de uma expressão de texto simples; partes não resolvidas viram ⟨...⟩."""
    if e is None:
        return None
    e = e.strip()
    o = ''
    i = 0
    achou = False
    while i < len(e):
        m = re.match(r'\s*\+?\s*(\$@|@\$|@|\$)?"', e[i:])
        if m:
            achou = True
            pre = m.group(1) or ''
            j = i + len(m.group(0))
            s = ''
            while j < len(e):
                if e[j] == '"':
                    if '@' in pre and e[j:j + 2] == '""':
                        s += '"'
                        j += 2
                        continue
                    break
                if e[j] == '\\' and '@' not in pre:
                    s += {'n': '\n', 't': '\t', 'r': '\r', '0': '\0'}.get(e[j + 1], e[j + 1])
                    j += 2
                    continue
                s += e[j]
                j += 1
            if '$' in pre:
                s = re.sub(r'\{([^{}]+)\}', lambda x: (consts or {}).get(x.group(1).strip(), '⟨' + x.group(1) + '⟩'), s)
            o += s
            i = j + 1
            continue
        m = re.match(r'\s*\+?\s*([A-Za-z_][\w.]*(?:\([^()]*\))?)', e[i:])
        if m:
            k = m.group(1)
            o += (consts or {}).get(k, '⟨' + k + '⟩') if k not in ('null',) else ''
            i += len(m.group(0))
            continue
        m = re.match(r'\s*\+?\s*(-?0x[0-9a-fA-F]+|-?\d+)[uUlL]*', e[i:])
        if m:
            o += str(int(m.group(1), 16) if 'x' in m.group(1).lower() else int(m.group(1)))
            i += len(m.group(0))
            continue
        i += 1
    return o


def funcoes(t):
    """[(ini, fim, nome)] dos métodos."""
    r = []
    for m in re.finditer(r'(?m)^[ \t]*(?:(?:public|private|internal|protected|static|async|override|virtual|sealed|unsafe|extern|new|partial)\s+)+[\w<>\[\],.? ]+?\s+(\w+)\s*\(', t):
        _, f = partes(t, m.end() - 1)
        k = re.match(r'\s*(?:where[^{]+)?\{', t[f + 1:])
        if not k:
            continue
        a = f + 1 + k.end() - 1
        _, z = partes(t, a)
        r.append((m.start(), z, m.group(1)))
    return r


def constantes(t):
    c = {}
    for m in re.finditer(r'(?:const|static readonly|readonly static)\s+(?:string|int)\s+(\w+)\s*=\s*([^;]+);', t):
        c[m.group(1)] = texto(m.group(2), c)
    return c
