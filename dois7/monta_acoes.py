import json, sys, collections
J = sys.argv[1]
L = lambda x: [] if x is None else x if isinstance(x, list) else [x]
le = lambda n: json.load(open('%s/%s.json' % (J, n)))
v7, v5, jg = le('v7b'), le('v5b'), le('jogos')
cam = lambda c: c.replace(':', '')
reg = collections.OrderedDict(); srv, tar, pac = [], [], []
donos = collections.defaultdict(list)
JOGO = {'remoto': [('HKLM\\SYSTEM\\CurrentControlSet\\Control\\Terminal Server', 'fDenyTSConnections'), ('HKLM\\SYSTEM\\CurrentControlSet\\Control\\Remote Assistance', 'fAllowToGetHelp')],
        'visual': [('HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\Explorer\\VisualEffects', 'VisualFXSetting'), ('HKCU\\Software\\Microsoft\\Windows\\DWM', 'EnableAeroPeek'), ('HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\Explorer\\Advanced', 'ListviewAlphaSelect')],
        'modojogo': [('HKCU\\Software\\Microsoft\\GameBar', 'AutoGameModeEnabled'), ('HKCU\\Software\\Microsoft\\GameBar', 'AllowAutoGameMode')], 'hags': [('HKLM\\SYSTEM\\CurrentControlSet\\Control\\GraphicsDrivers', 'HwSchMode')],
        'gravacao': [('HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\GameDVR', 'HistoricalCaptureEnabled')], 'mouse': [('HKCU\\Control Panel\\Mouse', x) for x in ('MouseSpeed', 'MouseThreshold1', 'MouseThreshold2')]}
for nome, l in (('novo', v7), ('antigo', v5), ('pesquisa', jg)):
    for i in l:
        for v in L(i.get('Valores')):
            k = (cam(v['Caminho']), v['Nome'])
            kk = (k[0].lower(), k[1].lower())
            reg.setdefault(kk, k); donos[('registro',) + kk].append((nome, i['Uid'], v['Valor'], v.get('Win', 'Ambos')))
        for s in L(i.get('Servicos')):
            if s['Nome'].lower() not in [x.lower() for x in srv]: srv.append(s['Nome'])
            donos[('servico', s['Nome'].lower())].append((nome, i['Uid']))
        ts = [t['Pasta'] + t['Nome'] for t in L(i.get('Tarefas'))] + ([i['Pasta'] + i['Tarefa']] if i.get('Tarefa') else [])
        for t in ts:
            if t.lower() not in [x.lower() for x in tar]: tar.append(t)
            donos[('tarefa', t.lower())].append((nome, i['Uid']))
        for p in L(i.get('Pacotes')):
            if p.lower() not in [x.lower() for x in pac]: pac.append(p)
            donos[('pacote', p.lower())].append((nome, i['Uid']))
for k in (('HKLM\\SYSTEM\\CurrentControlSet\\Control\\PriorityControl', 'Win32PrioritySeparation'), ('HKCU\\Software\\Microsoft\\DirectX\\UserGpuPreferences', 'DirectXUserGlobalSettings')): reg.setdefault((k[0].lower(), k[1].lower()), k)
for s in ('SysMain', 'CryptSvc', 'WinDefend', 'mpssvc', 'BITS', 'DoSvc', 'UsoSvc', 'bthserv', 'XblAuthManager', 'Audiosrv'):
    if s not in srv: srv.append(s)
tar.append('\\Microsoft\\Windows\\Defrag\\ScheduledDefrag')
for idd, l in JOGO.items():
    for k in l: donos[('registro', k[0].lower(), k[1].lower())].append(('antigo', 'jogo:' + idd, None, 'Ambos'))
json.dump({'registro': list(reg.values()), 'servicos': srv, 'tarefas': tar, 'pacotes': pac}, open(sys.argv[2], 'w'), ensure_ascii=False)
itens = [{k: i.get(k) for k in ('Uid', 'Aba', 'Tipo', 'Nome', 'Rec', 'Win', 'Libera', 'Valores', 'Servicos', 'Tarefas', 'Pacotes', 'Loja', 'Estilo')} for i in v7]
json.dump({'itens': itens, 'donos': [[list(k), v] for k, v in donos.items()]}, open(sys.argv[3], 'w'), ensure_ascii=False)
sem = [k for k, v in donos.items() if not any(x[0] == 'novo' for x in v)]
print('registro %d, serviços %d, tarefas %d, pacotes %d; ações dos dois .bat antigos sem dono no novo: %s' % (len(reg), len(srv), len(tar), len(pac), sem))
for k, v in donos.items():
    if k[0] == 'registro':
        n = {str(x[2]) for x in v if x[0] == 'novo'}; o = {str(x[2]) for x in v if x[0] != 'novo' and x[2] is not None}
        if o - n: print('valor diferente:', k, 'antigo/pesquisa', o, 'novo', n)
