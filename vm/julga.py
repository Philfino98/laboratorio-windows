import json
import os
import re

AQUI = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CAT = json.load(open(AQUI + '/dois7/itens.json'))
ITENS = {i['Uid']: i for i in CAT['itens']}
def travado(sddl): return bool(re.search(r'D:P', sddl)) and '(A;CI;KR;;;SY)' in sddl and 'KA;;;' not in sddl
BOM = 'ded574b5-45a0-4f42-8737-46345c09c238'
EQUILIBRADO = '381b4222-f694-41f0-9685-ff5bb260df2e'
PLANO_MAXIMO = None
L = lambda x: [] if x is None else x if isinstance(x, list) else [x]
PROTEGIDOS = re.compile(r'(?i)^(SecurityHealth|WindowsDefender|Rtk|RTHDV|Realtek|Nahimic|Waves|DTS|Dolby|igfx|Intel|Nv|Lenovo|Synaptics|SynTP|ETD|AMD)')


def chave(v): return v['Caminho'].replace(':', '') + '|' + v['Nome']


def achar_reg(e, k):
    r = e['registro']
    if k in r: return r[k]
    return next((v for q, v in r.items() if q.lower() == k.lower()), None)


def serve(i, win): return i.get('Win', 'Ambos') in ('Ambos', 'Win' + win)


def valores(i, win): return [v for v in L(i.get('Valores')) if v.get('Win', 'Ambos') in ('Ambos', 'Win' + win)]


def esperado(v, uid, versao):
    x = v['Valor']
    if uid == 'seguranca:versao': x = {'ProductVersion': versao[0], 'TargetReleaseVersionInfo': versao[1]}.get(v['Nome'], x)
    if v['Tipo'] == 'DWord': return 'DWord:%d' % (int(x) & 0xffffffff)
    return '%s:%s' % (v['Tipo'], x)


def inicio_do(uid, e):
    p = uid.split(':', 2)
    if p[1] == 'loja':
        m = re.search(r'SystemAppData\\([^\\]+)\\([^|]+)\|State', uid)
        return 'loja %s %s' % (m.group(1), m.group(2))
    m = re.match(r'(HK..):\\.*StartupApproved\\(\w+)\|(.+)$', p[2])
    return '%s %s%s' % (m.group(1), 'pasta ' if m.group(2) == 'StartupFolder' else '', m.group(3))


def desligado(uid, e, win, versao, reiniciou=True):
    """O que falta para este item estar mesmo desligado (lista vazia = desligado). None = nao existe neste Windows."""
    f = []
    s = e['especiais']
    if uid.startswith('inicio:'):
        x = s['inicio'].get(inicio_do(uid, e))
        return [] if x in ('nao abre', 'estado 1', None) else ['ainda abre sozinho: %s' % x]
    i = ITENS[uid]
    if not serve(i, win): return None
    t = i['Tipo']
    if t == 'reg':
        vs = valores(i, win)
        if not vs: return None
        for v in vs:
            a = achar_reg(e, chave(v))
            if a != esperado(v, uid, versao): f.append('%s é %s, devia ser %s' % (chave(v), a, esperado(v, uid, versao)))
        return f
    if t in ('servicos', 'update'):
        n = 0
        for x in L(i['Servicos']):
            d = e['servicos'].get(x['Nome'])
            if not d: continue
            n += 1
            if d['inicio'] != 4: f.append('%s com inicio %s' % (x['Nome'], d['inicio']))
            if d['estado'] == 'Running' and reiniciou: f.append('%s rodando' % x['Nome'])
            if reiniciou and 'Running' in L(d.get('copias')): f.append('%s com cópia da conta rodando' % x['Nome'])
            if not travado(d['acesso']): f.append('%s sem trava: %s' % (x['Nome'], d['acesso'][:90]))
            if 'ligar' in d and d['ligar'] != 1058: f.append('%s: tentativa de ligar deu %s (%s)' % (x['Nome'], d['ligar'], d.get('depois')))
            if 'mudar' in d and d['mudar'] != 5: f.append('%s: tentativa de tirar a trava deu %s' % (x['Nome'], d['mudar']))
        return f if n else None
    if t == 'tarefas':
        n = 0
        for x in L(i['Tarefas']):
            d = e['tarefas'].get(x['Pasta'] + x['Nome'])
            if not d: continue
            n += 1
            if d['ligada']: f.append('%s ligada' % x['Nome'])
            if d.get('estado') == 4: f.append('%s rodou' % x['Nome'])
        return f if n else None
    if t == 'app':
        f = ['%s instalado' % p for p in L(i['Pacotes']) if e['pacotes'].get(p) == 'instalado']
        if uid in ('apps:office', 'apps:copilot') and s.get('copilot'): f.append('programa Copilot instalado')
        if uid == 'apps:xbox' and not all('systray' in x for x in s['links_gamebar']): f.append('Win+G ainda pede outro aplicativo')
        return f
    sys = e['servicos']['SysMain']
    r = {
        'onedrive': lambda: ['OneDrive instalado'] if s['onedrive'] else [],
        'sysmain': lambda: ([] if sys['inicio'] == 2 and sys['estado'] == 'Running' else ['SysMain %s' % sys]) + ([] if s['compressao'] or not reiniciou else ['compressão desligada']),
        'semsysmain': lambda: [] if sys['inicio'] == 4 and travado(sys['acesso']) else ['SysMain ligado'],
        'janela': lambda: [] if all(x in (achar_reg(e, 'HKCU\\Software\\Microsoft\\DirectX\\UserGpuPreferences|DirectXUserGlobalSettings') or '') for x in ('SwapEffectUpgradeEnable=1;', 'VRROptimizeEnable=1;')) else ['texto %s' % achar_reg(e, 'HKCU\\Software\\Microsoft\\DirectX\\UserGpuPreferences|DirectXUserGlobalSettings')],
        'energia': lambda: [] if s['modo'] == BOM and s['plano'] == EQUILIBRADO else ['modo %s plano %s' % (s['modo'], s['plano'])],
        'planomaximo': lambda: [] if s['plano'] not in (EQUILIBRADO, '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c') else ['plano %s' % s['plano']],
        'hibernacao': lambda: ['hiberfil.sys existe'] if s['hibernacao'] else [],
        'memoria': lambda: [] if s['memoria'].startswith('automatica=False') and '16384-32768' in s['memoria'] else [s['memoria']],
        'trim': lambda: [] if s['trim'] and (e['tarefas'].get('\\Microsoft\\Windows\\Defrag\\ScheduledDefrag') or {}).get('ligada') else ['trim %s tarefa %s' % (s['trim'], e['tarefas'].get('\\Microsoft\\Windows\\Defrag\\ScheduledDefrag'))],
        'prioridade': lambda: ['modo de servidor'] if achar_reg(e, 'HKLM\\SYSTEM\\CurrentControlSet\\Control\\PriorityControl|Win32PrioritySeparation') == 'DWord:24' else [],
        'edgeatalhos': lambda: ['atalhos em %s' % s['atalhos_edge']] if L(s['atalhos_edge']) else [],
        'classico': lambda: [] if s['menu_classico'] else ['menu do Windows 11'],
        'vacinas': lambda: [] if s['vacinas'].startswith('MMPC') and s['vacinas'].endswith(' 4') else [s['vacinas']],
        'assinaturas': lambda: [] if e['servicos']['CryptSvc']['inicio'] == 2 else ['CryptSvc %s' % e['servicos']['CryptSvc']],
        'placarede': lambda: None if not [x for x in L(s['placa_rede']) if x in ('Enabled', 'Disabled')] else (['economia ligada'] if 'Enabled' in L(s['placa_rede']) else []),
    }[t]
    return r()


def partes(uid, win):
    """Quais pedacos do estado pertencem a este item: usado para ver se voltou e se nao mexeu em mais nada."""
    if uid.startswith('inicio:'): return {('inicio', inicio_do(uid, None))}
    i = ITENS[uid]
    p = {('registro', chave(v).lower()) for v in valores(i, win)}
    p |= {('servicos', x['Nome'].lower()) for x in L(i.get('Servicos'))}
    p |= {('tarefas', (x['Pasta'] + x['Nome']).lower()) for x in L(i.get('Tarefas'))}
    p |= {('pacotes', x.lower()) for x in L(i.get('Pacotes'))}
    esp = {'onedrive': ['onedrive'], 'energia': ['modo', 'plano', 'planos'], 'planomaximo': ['modo', 'plano', 'planos'], 'hibernacao': ['hibernacao'], 'memoria': ['memoria', 'memoria_em_uso'], 'trim': ['trim'], 'edgeatalhos': ['atalhos_edge'], 'classico': ['menu_classico'],
           'vacinas': ['vacinas'], 'placarede': ['placa_rede'], 'sysmain': ['compressao'], 'semsysmain': ['compressao']}.get(i['Tipo'], [])
    p |= {('especiais', x) for x in esp}
    if i['Tipo'] in ('sysmain', 'semsysmain'): p.add(('servicos', 'sysmain'))
    if i['Tipo'] == 'assinaturas': p.add(('servicos', 'cryptsvc'))
    if i['Tipo'] == 'trim': p.add(('tarefas', '\\microsoft\\windows\\defrag\\scheduleddefrag'))
    if i['Tipo'] == 'janela': p.add(('registro', 'hkcu\\software\\microsoft\\directx\\usergpupreferences|directxuserglobalsettings'))
    if i['Tipo'] == 'prioridade': p.add(('registro', 'hklm\\system\\currentcontrolset\\control\\prioritycontrol|win32priorityseparation'))
    if uid == 'apps:xbox': p.add(('especiais', 'links_gamebar'))
    if uid == 'apps:onedrive': p.add(('inicio', 'HKCU OneDrive'))
    if uid in ('apps:office', 'apps:copilot'): p |= {('especiais', 'copilot'), ('pacotes', 'microsoft.microsoftofficehub'), ('inicio', 'loja Microsoft.MicrosoftOfficeHub')}
    if i['Tipo'] == 'app': p |= {('inicio', 'loja ' + x) for x in L(i.get('Pacotes'))}
    return p


def achatar(e):
    r = {}
    for k, v in e['registro'].items(): r[('registro', k.lower())] = v
    for k, v in e['servicos'].items(): r[('servicos', k.lower())] = None if not v else (v['inicio'], v['atraso'] if v['inicio'] == 2 else 0, v['acesso'])
    for k, v in e['tarefas'].items(): r[('tarefas', k.lower())] = None if not v else v['ligada']
    for k, v in (e.get('pacotes') or {}).items(): r[('pacotes', k.lower())] = v == 'instalado'
    for k, v in e['especiais'].items():
        if k == 'inicio':
            for a, b in v.items(): r[('inicio', a)] = b
        else: r[('especiais', k)] = json.dumps(v)
    return r


RUIDO = {('especiais', 'memoria_em_uso'), ('servicos', 'bits')}  # o proprio Windows troca o BITS entre Automatico e Manual


def de_fabrica(uid, win):
    r = {}
    for v in valores(ITENS.get(uid, {}), win):
        x = v.get('P' + win)
        r[('registro', chave(v).lower())] = None if x is None else 'DWord:%d' % (int(x) & 0xffffffff) if v['Tipo'] == 'DWord' else '%s:%s' % (v['Tipo'], x)
    return r


def voltou(uid, e, original, win, exato=True):
    """exato = DESFAZER TUDO. Item por item, o programa pode deixar como o Windows vem de fabrica quando o valor antigo ja era o desligado."""
    a, o = achatar(e), achatar(original)
    f = []
    padrao = {} if exato or uid.startswith('inicio:') else de_fabrica(uid, win)
    for k in partes(uid, win):
        if k in RUIDO or (k[0] == 'inicio' and not uid.startswith('inicio:')): continue
        if k in padrao and a.get(k) == padrao[k]: continue
        if 'MicrosoftEdgeAutoLaunch' in k[1] and a.get(k) is None: continue  # o proprio Edge apaga e recria esta entrada
        if uid == 'apps:copilot' and k == ('pacotes', 'microsoft.copilot') and a.get(k): continue  # com a Loja aberta, o Windows 10 instala este sozinho. A pessoa pediu o Copilot de volta
        if a.get(k) != o.get(k): f.append('%s: agora %s, antes de tudo %s' % (k[1], str(a.get(k))[:130], str(o.get(k))[:130]))
    i = ITENS.get(uid, {})
    for x in L(i.get('Servicos')):
        d, b = e['servicos'].get(x['Nome']), original['servicos'].get(x['Nome'])
        if d and b and b['inicio'] == 2 and b['estado'] == 'Running' and d['estado'] != 'Running': f.append('%s não ligou de novo (%s)' % (x['Nome'], d['estado']))
    return f


def mexeu_a_mais(antes, depois, uids, win):
    a, d = achatar(antes), achatar(depois)
    dele = set().union(*[partes(u, win) for u in uids]) if uids else set()
    da_loja = tuple('loja ' + x[1][5:].lower() for x in dele if x[0] == 'inicio' and x[1].startswith('loja '))
    fora = lambda k: k in dele or k in RUIDO or (k[0] == 'inicio' and da_loja and k[1].lower().startswith(da_loja))
    return ['%s %s: %s -> %s' % (k[0], k[1], str(a.get(k))[:100], str(d.get(k))[:100]) for k in sorted(set(a) | set(d)) if a.get(k) != d.get(k) and not fora(k)]
