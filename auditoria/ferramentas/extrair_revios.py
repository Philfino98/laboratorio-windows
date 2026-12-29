import sys, yaml
sys.path.insert(0, '/home/claude/auditoria/ferramentas')
from motor import *
from comum import *
R = 'meetrevision__playbook'
B = REPOS + '/' + R + '/'
class No(dict):
    pass
class Carga(yaml.SafeLoader):
    pass
def qualquer(loader, tag, node):
    if isinstance(node, yaml.MappingNode):
        d = No(loader.construct_mapping(node, deep=True))
    elif isinstance(node, yaml.SequenceNode):
        d = No(lista=loader.construct_sequence(node, deep=True))
    else:
        d = No(valor=loader.construct_scalar(node))
    d.tag = tag
    d.linha = node.start_mark.line + 1
    return d
Carga.add_multi_constructor('!', qualquer)
out = []
frag = []
tags = {}
for rel in arquivos(R):
    if not rel.lower().endswith(('.yml', '.yaml')) or not rel.startswith('src/'):
        continue
    try:
        d = yaml.load(ler(B + rel), Loader=Carga)
    except Exception as e:
        out.append(dict(arquivo=rel, linha=1, tipo='aviso da análise', acao='erro', chave=str(e)[:200], valor='', tipo_valor='', dado='', grupo='', condicao=''))
        continue
    tit = (d or {}).get('title') or rel.split('/')[-1]
    for a in (d or {}).get('actions') or []:
        if not isinstance(a, No):
            continue
        tg = a.tag.rstrip(':')
        tags[tg] = tags.get(tg, 0) + 1
        x = {str(k).lower(): v for k, v in a.items()}
        cond = json.dumps({k: x[k] for k in ('option', 'options', 'builds', 'cpuarch', 'runas', 'onupgrade') if k in x}, ensure_ascii=False)
        base = dict(arquivo=rel, linha=a.linha, grupo=rel.split('/')[-1].rsplit('.', 1)[0], nome=tit, descricao=(d.get('description') or '').strip()[:300], condicao='' if cond == '{}' else cond, definido_em='', padrao='só com opção' if x.get('option') or x.get('options') else 'sempre', sentido='aplicar')
        if tg == 'registryValue':
            t = tipo(x.get('type'))
            op = str(x.get('operation', 'add')).lower()
            out.append(dict(base, tipo='registro', acao='remover valor' if op == 'delete' else 'definir', chave=chave(x['path']), valor=x.get('value') or '(padrão)', tipo_valor=t, dado=dado(x.get('data'), t)))
        elif tg == 'registryKey':
            out.append(dict(base, tipo='registro', acao='criar chave' if str(x.get('operation', 'delete')).lower() == 'add' else 'remover chave', chave=chave(x['path']), valor='', tipo_valor='', dado=''))
        elif tg == 'service':
            op = str(x.get('operation', 'delete')).lower()
            out.append(dict(base, tipo='serviço', acao=MODO.get(str(x.get('startup')), str(x.get('startup'))) if op == 'change' else {'delete': 'excluir', 'stop': 'parar', 'start': 'iniciar'}.get(op, op), chave=x['name'], valor='', tipo_valor='', dado=''))
        elif tg == 'scheduledTask':
            out.append(dict(base, tipo='tarefa', acao={'delete': 'excluir', 'deletefolder': 'excluir pasta', 'disable': 'desativar', 'enable': 'ativar'}.get(str(x.get('operation', 'delete')).lower(), str(x.get('operation'))), chave=x['path'], valor='', tipo_valor='', dado=''))
        elif tg in ('appx',):
            out.append(dict(base, tipo='aplicativo', acao=str(x.get('operation', 'remove')).lower().replace('remove', 'remover').replace('clearcache', 'limpar cache'), chave=x.get('name'), valor='', tipo_valor='', dado=str(x.get('type', ''))))
        elif tg == 'file':
            out.append(dict(base, tipo='arquivo', acao='apagar', chave=x['path'], valor='', tipo_valor='', dado=''))
        elif tg == 'taskKill':
            out.append(dict(base, tipo='processo', acao='encerrar', chave=x.get('name'), valor='', tipo_valor='', dado=''))
        elif tg in ('cmd', 'run', 'powerShell'):
            c = x.get('command') or ('"%s" %s' % (x.get('exe'), x.get('args') or ''))
            if tg == 'powerShell' or re.match(r'(?i)^"?powershell(\.exe)?"?\s', c.strip()):
                frag.append(dict(texto=re.sub(r'(?i)^"?powershell(\.exe)?"?\s+(-\w+(\s+Bypass)?\s+)*', '', c.strip()).strip('"') if tg != 'powerShell' else c, rel=rel, base=a.linha - 1, extra={k: v for k, v in base.items() if k not in ('arquivo', 'linha', 'condicao', 'definido_em')}))
                continue
            rs = shell_linhas(c)
            for r in rs or [dict(tipo='execução de programa', acao=tg, chave=c[:300], valor='', tipo_valor='', dado='')]:
                out.append(dict(base, **r))
        elif tg in ('writeStatus', 'task', 'status'):
            continue
        else:
            out.append(dict(base, tipo='outro', acao=tg, chave=json.dumps(x, ensure_ascii=False)[:300], valor='', tipo_valor='', dado=''))
for r in ps_linhas(frag):
    out.append(r)
for r in generico(R, ignorar=r'^(?!src/)'):
    r['padrao'] = 'script de apoio'
    r.setdefault('sentido', 'aplicar')
    out.append(r)
print(R, gravar(R, out), tags)
