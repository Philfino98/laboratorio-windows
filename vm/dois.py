import random
import shutil

import julga
import robo
from robo import *
from robo import Teste as Base

T = 'C:\\trat\\'


class Teste(Base):
    def script(self, arquivo, args='', limite=1800, elevado=True, nome=None, mostrar=60):
        n = nome or arquivo.split('.')[0]
        self.vm.gravar('C:\\lab\\envelope.ps1', "\ufeff[Console]::OutputEncoding=[Text.UTF8Encoding]::new($false)\n& 'C:\\trat\\%s' %s *>&1 | Out-String -Stream -Width 4000 | Set-Content C:\\lab\\saida.txt -Encoding UTF8\n'fim' | Set-Content C:\\lab\\saida.fim\n" % (arquivo, args))
        ok = self.usuario('powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File C:\\lab\\envelope.ps1', 'C:\\lab\\saida.fim', limite, elevado)
        try: o = self.vm.ler('C:\\lab\\saida.txt').decode('utf-8-sig', 'replace').replace('\r', '')
        except Exception as e: o = 'sem saída: %s' % e
        conta[0] += 1
        open('%s/%02d_%s_%s.txt' % (saida, conta[0], self.nome, n), 'w').write(o)
        diz('--- %s %s (terminou=%s)\n%s' % (arquivo, args, ok, '\n'.join(o.split('\n')[:mostrar])))
        return o if ok else o + '\nNAO TERMINOU'

    def reiniciar(self, depois=60):
        self.desligar()
        self.ligar()
        self.explorer()
        time.sleep(depois)

    def prova(self, nome, tentar=False, sem_apps=False):
        self.usuario('powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File C:\\trat\\prova.ps1 C:\\lab\\prova.json%s%s' % (' -Tentar' if tentar else '', ' -SemApps' if sem_apps else ''), 'C:\\lab\\prova.json', 420, True)
        b = self.vm.ler('C:\\lab\\prova.json').decode('utf-8-sig', 'replace')
        open('%s/estado_%s_%s.json' % (saida, self.nome, nome), 'w').write(b)
        return json.loads(b)

    def bat(self, arquivo, acao, itens=None, limite=3600, nome=None):
        ambiente = "$env:OTIM_ACAO='%s'; $env:OTIM_ITENS='%s'; " % (acao, ';;'.join(itens or []).replace("'", "''"))
        self.vm.gravar('C:\\lab\\envelope.ps1', "\ufeff[Console]::OutputEncoding=[Text.UTF8Encoding]::new($false)\n%s& cmd.exe /d /c 'C:\\trat\\%s' 2>&1 | ForEach-Object { \"$_\" } | Set-Content C:\\lab\\saida.txt -Encoding UTF8\n'fim' | Set-Content C:\\lab\\saida.fim\n" % (ambiente, arquivo))
        ini = time.time()
        ok = self.usuario('powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File C:\\lab\\envelope.ps1', 'C:\\lab\\saida.fim', limite, True)
        o = self.vm.ler('C:\\lab\\saida.txt').decode('utf-8-sig', 'replace').replace('\r', '')
        if nome: open('%s/%s_%s.txt' % (saida, self.nome, nome), 'w').write(o)
        return ok, o, time.time() - ini

    def janelas(self):
        return self.ps("Get-Process | Where-Object { $_.MainWindowHandle -ne 0 } | ForEach-Object { \"$($_.ProcessName): $($_.MainWindowTitle)\" }")


def ferramentas(arquivos):
    p = trab + '/ferr'
    os.makedirs(p + '/bin', exist_ok=True)
    sh = lambda c: subprocess.run(c, shell=True, check=True)
    for a in arquivos:
        o = raiz + '/' + a
        d = p + '/' + os.path.basename(a)
        b = open(o, 'rb').read()
        if a.endswith('.ps1') and not b.startswith(b'\xef\xbb\xbf'): b = b'\xef\xbb\xbf' + b
        open(d, 'wb').write(b)
    sh('mkdir -p %s/ferrz && cd %s && rm -f ../ferrz/f.zip && zip -q -r -1 ../ferrz/f.zip .' % (trab, p))
    sh('xorriso -as mkisofs -quiet -J -R -iso-level 3 -V FERR -o %s/ferr.iso %s/ferrz' % (trab, trab))


def preparar():
    t = Teste('preparo')
    t.ligar()
    t.explorer()
    time.sleep(20)
    o = t.ps("$d=(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=5'|Where-Object VolumeName -like 'FERR*'|Select-Object -First 1).DeviceID; New-Item -ItemType Directory -Force C:\\lab|Out-Null; icacls C:\\lab /grant 'Everyone:(OI)(CI)F' | Out-Null; "
             "Add-Type -AssemblyName System.IO.Compression.FileSystem; [IO.Compression.ZipFile]::ExtractToDirectory(\"$d\\f.zip\",'C:\\trat'); (Get-ChildItem C:\\trat -Recurse -File).Count; $v=Get-ItemProperty 'HKLM:\\SOFTWARE\\Microsoft\\Windows NT\\CurrentVersion'; \"$($v.DisplayVersion) $($v.CurrentBuild).$($v.UBR)\"", 600)
    anotar('preparo', o)
    return t


def explora():
    t = preparar()
    vm = t.vm
    x = lambda f, l=1800: t.script('explora.ps1', f, l, nome=f, mostrar=400)
    x('antes')
    t.foto('antes')
    x('tirar')
    t.foto('tirou')
    t.reiniciar(150)
    vm = t.vm
    x('olhar')
    vm.tecla_junto(['meta_l', 'g']); time.sleep(8); t.foto('win_g')
    diz(t.janelas())
    vm.tecla('esc'); time.sleep(2)
    vm.tecla_junto(['alt', 'f4']); time.sleep(3)
    t.foto('win_g_fechou')
    t.ps("& \"$env:SystemRoot\\Microsoft.NET\\Framework64\\v4.0.30319\\csc.exe\" /nologo /target:winexe /out:C:\\lab\\animacao.exe C:\\trat\\quadros_d3d11.cs")
    t.usuario('C:\\lab\\animacao.exe 1')
    time.sleep(6); t.foto('jogo_sem_gamebar_6s'); time.sleep(12); t.foto('jogo_sem_gamebar_18s')
    diz(t.janelas())
    vm.tecla_junto(['meta_l', 'g']); time.sleep(6); t.foto('win_g_no_jogo'); vm.tecla('esc')
    vm.tecla_junto(['meta_l', 'alt', 'r']); time.sleep(6); t.foto('win_alt_r_no_jogo'); vm.tecla('esc')
    t.ps("Get-Process animacao | Stop-Process -Force")
    vm.tecla_junto(['meta_l', 'w']); time.sleep(6); t.foto('win_w')
    vm.tecla('esc')
    x('chave', 900)
    t.reiniciar(120)
    vm = t.vm
    x('olhar')
    x('voltar')
    t.foto('voltou')
    vm.tecla('meta_l'); time.sleep(6); t.foto('iniciar_depois_de_voltar'); vm.tecla('esc')
    x('rede'); x('servico'); x('travou'); x('temas')
    t.reiniciar(90)
    vm = t.vm
    x('rede2')
    t.foto('sem_temas_area_de_trabalho')
    vm.tecla('meta_l'); time.sleep(6); t.foto('sem_temas_iniciar'); vm.tecla('esc'); time.sleep(1)
    for c, n in (('explorer.exe C:\\', 'explorador'), ('control.exe', 'painel'), ('notepad.exe', 'bloco'), ('regedit.exe', 'regedit'), ('taskmgr.exe', 'gerenciador'), ('explorer.exe ms-settings:personalization', 'configuracoes'), ('explorer.exe ms-settings:themes', 'temas'), ('mmsys.cpl', 'som')):
        t.abrir(c); time.sleep(7); t.foto('sem_temas_' + n)
        t.ps("Get-Process control,notepad,regedit,taskmgr,SystemSettings,rundll32,mmc -ErrorAction SilentlyContinue | Stop-Process -Force")
    t.desligar()



ARQ = ['dois7/prova.ps1', 'dois7/explora7.ps1', 'dois7/acoes.json', 'dois7/itens.json', 'dois7/efeitos.ps1', 'dois7/aviso.ps1', 'arranque/testes/alvos.ps1', 'testes/quadros_d3d11.cs', 'tratamentos/1-aplicar.bat', 'tratamentos/2-desfazer.bat']
VERSAO = ('Windows ' + win, {'11': '26H2', '10': '22H2'}[win])
PLANTADOS = [('Steam', 'HKCU:\\Software\\Microsoft\\Windows\\CurrentVersion\\Run'), ('Discord', 'HKCU:\\Software\\Microsoft\\Windows\\CurrentVersion\\Run'), ('MeuPrograma', 'HKCU:\\Software\\Microsoft\\Windows\\CurrentVersion\\Run'),
             ('EpicGamesLauncher', 'HKLM:\\Software\\Microsoft\\Windows\\CurrentVersion\\Run'), ('ProgramaDe32', 'HKLM:\\SOFTWARE\\WOW6432Node\\Microsoft\\Windows\\CurrentVersion\\Run'), ('RtkAudUService', 'HKLM:\\Software\\Microsoft\\Windows\\CurrentVersion\\Run')]


def plantar(t):
    c = "$f=(Get-Item C:\\lab).FullName; "
    for n, k in PLANTADOS: c += "New-ItemProperty '%s' -Name '%s' -Value 'cmd.exe /c echo ligou>>C:\\lab\\ligou_%s.txt' -Force | Out-Null; " % (k.replace('HKCU:', 'Registry::HKEY_USERS\\$sid'), n, n) if 'HKLM' in k else "New-ItemProperty \"%s\" -Name '%s' -Value 'cmd.exe /c echo ligou>>C:\\lab\\ligou_%s.txt' -Force | Out-Null; " % (k.replace('HKCU:', 'Registry::HKEY_USERS\\$sid'), n, n)
    c += "$w=New-Object -ComObject WScript.Shell; foreach($p in @('C:\\Users\\lab\\AppData\\Roaming\\Microsoft\\Windows\\Start Menu\\Programs\\Startup\\Atalho da conta.lnk','conta'),@('C:\\ProgramData\\Microsoft\\Windows\\Start Menu\\Programs\\StartUp\\Atalho de todos.lnk','todos')){ $a=$w.CreateShortcut($p[0]); $a.TargetPath='C:\\Windows\\System32\\cmd.exe'; $a.Arguments=\"/c echo ligou>>C:\\lab\\ligou_$($p[1]).txt\"; $a.Save() }"
    return t.ps("$sid=(Get-CimInstance Win32_UserAccount -Filter \"Name='lab'\").SID; " + c)


def ligaram(t):
    o = t.ps("Get-ChildItem C:\\lab\\ligou_*.txt -ErrorAction SilentlyContinue | ForEach-Object { $_.BaseName.Substring(6) }; Remove-Item C:\\lab\\ligou_*.txt -Force -ErrorAction SilentlyContinue")
    return sorted(o.replace('\r', '').split('\n')) if o else []


def lista_do_programa(t, arquivo='2-desfazer.bat'):
    ok, o, s = t.bat(arquivo, 'ler', nome='ler_%d' % conta[0])
    l = [x.split(' | ') for x in o.split('\n') if x.count(' | ') == 2]
    return [(a.strip(), b.strip(), c.strip() == 'True') for a, b, c in l]


def tudo_desligado(t, e, uids, quando, reiniciou=True):
    faltam, nao, sim = [], [], 0
    for u in uids:
        if u in ('servicos:sysmain', 'desempenho:plano_maximo'): continue
        f = julga.desligado(u, e, win, VERSAO, reiniciou)
        if f is None: nao.append(u)
        elif f: faltam.append([u, f])
        else: sim += 1
    anotar('%s: %d itens desligados, %d não existem neste Windows, %d faltando' % (quando, sim, len(nao), len(faltam)), faltam or 'nenhum', not faltam)
    if any(u.startswith('fundo:widgets') for u, f in faltam): t.script('explora7.ps1', 'eventos', 300, nome='eventos_widgets', mostrar=5)
    R.setdefault('nao_existem', {})[quando] = nao
    return faltam


def comeco():
    t = preparar()
    plantar(t)
    t.reiniciar(150)
    anotar('programas que abriram com o Windows antes', ligaram(t))
    return t


def itens(parte, de):
    t = comeco()
    s0 = t.prova('original')
    ok, o, s = t.bat('1-aplicar.bat', 'aplicar', nome='aplicar')
    ruins = [l.strip() for l in o.split('\n') if 'CONSEGUI' in l or 'inesperado' in l]
    anotar('1-aplicar.bat levou %.0f s' % s, ruins or 'nenhuma falha relatada', ok and not ruins)
    prog = lista_do_programa(t)
    uids = [u for u, e, r in prog]
    s1 = t.prova('aplicado')
    tudo_desligado(t, s1, uids, 'logo depois de aplicar', False)
    t.reiniciar(120)
    anotar('programas que abriram com o Windows depois de aplicar', ligaram(t))
    s2 = t.prova('aplicado_reiniciado', tentar=True)
    tudo_desligado(t, s2, uids, 'depois de reiniciar')
    prog = lista_do_programa(t)
    estranhos = [(u, e) for u, e, r in prog if e in ('ligado', 'parcial', 'solto', 'erro') and u not in ('servicos:sysmain', 'desempenho:plano_maximo')]
    anotar('o próprio 2-desfazer.bat vê tudo desligado', estranhos or 'sim', not estranhos)
    s2 = t.prova('antes_do_ciclo')
    quadro = R.setdefault('quadro', {})
    minhas = [u for u, e, r in prog if u.split(':')[0] in de]
    diz('%d itens nesta parte' % len(minhas))
    ligou = s2['ligado']
    for n, u in enumerate(minhas, 1):
        if julga.desligado(u, s2, win, VERSAO) is None:
            quadro[u] = {'existe': False}
            continue
        pac = julga.L(julga.ITENS.get(u, {}).get('Pacotes'))
        if pac and not any(s0['pacotes'].get(x) == 'instalado' for x in pac) and not (u == 'apps:copilot' and s0['especiais'].get('copilot')):
            quadro[u] = {'existe': False, 'porque': 'nenhum pacote dele vem neste Windows'}
            continue
        q = quadro[u] = {'existe': True}
        juntos = [u] + julga.L(julga.ITENS.get(u, {}).get('Libera'))
        opcional = u in ('servicos:sysmain', 'desempenho:plano_maximo')
        par = {'servicos:sysmain': 'desempenho:sysmain', 'desempenho:plano_maximo': 'desempenho:energia', 'desempenho:energia': 'desempenho:plano_maximo'}.get(u)
        if par: juntos.append(par)
        passos = [('aplicar-itens', 'desligou'), ('desfazer-itens', 'voltou')] if opcional else [('desfazer-itens', 'voltou'), ('aplicar-itens', 'desligou')]
        antes = s2
        for acao, oque in passos:
            ok, o, s = t.bat('2-desfazer.bat', acao, [u], 1800)
            relato = [l.strip() for l in o.split('\n') if re.search(r'\[(PRONTO|JÁ ESTAVA|NÃO|PULEI)', l) or 'inesperado' in l][:4]
            e = t.prova('ultimo')
            if e['ligado'] != ligou:
                anotar('o Windows reiniciou sozinho em ' + u, t.ps("Get-WinEvent -FilterHashtable @{LogName='System'; Id=41,1001,6008} -MaxEvents 4 | ForEach-Object { \"$($_.TimeCreated.ToString('s')) $($_.Id) $(($_.Message -replace '\\s+',' '))\" }"), False)
                ligou = e['ligado']
            if oque == 'desligou': f = julga.desligado(u, e, win, VERSAO, False)
            elif opcional: f = julga.desligado(par, e, win, VERSAO, False)
            else: f = julga.voltou(u, e, s0, win, False)
            mais = julga.mexeu_a_mais(antes, e, juntos, win)
            q[oque] = {'faltou': f, 'a_mais': mais, 's': round(s), 'relato': relato}
            if acao == 'aplicar-itens' and not opcional and len(juntos) > 1 and not par:
                for x in juntos[1:]: t.bat('2-desfazer.bat', 'aplicar-itens', [x], 900)
                e = t.prova('ultimo')
            antes = e
        ruim = q['voltou']['faltou'] or q['desligou']['faltou'] or q['voltou']['a_mais'] or q['desligou']['a_mais']
        anotar('%d de %d %s' % (n, len(minhas), u), {k: v for k, v in q.items() if k != 'existe'} if ruim else 'volta e desliga (%d s e %d s)' % (q['voltou']['s'], q['desligou']['s']), not ruim)
        s2 = antes
    t.reiniciar(120)
    s3 = t.prova('fim', tentar=True)
    tudo_desligado(t, s3, uids, 'no fim, depois de reiniciar de novo')
    t.desligar()


ABAS = ['Desempenho', 'Segundo plano', 'Abre com o Windows', 'Propaganda', 'Avisos e janelas', 'Telemetria', 'Permissões', 'Serviços', 'Aplicativos', 'Edge', 'Conta e nuvem', 'Barra e menus', 'Sistema', 'Atualizações e segurança']
IDS = ['desempenho', 'fundo', 'inicio', 'propaganda', 'avisos', 'telemetria', 'permissoes', 'servicos', 'apps', 'edge', 'conta', 'barra', 'sistema', 'seguranca']
OPCIONAIS = ('servicos:sysmain', 'desempenho:plano_maximo')


def ligado_em(t): return t.ps("(Get-CimInstance Win32_OperatingSystem).LastBootUpTime.ToString('s')", 60)


def esperar_reinicio(t, antes, limite=900):
    fim = time.time() + limite
    trocou = False
    while time.time() < fim:
        time.sleep(6)
        try:
            t.vm.agente(90)
            x = ligado_em(t)
            if x and x != antes:
                t.explorer()
                time.sleep(120)
                return True
        except (TimeoutError, ConnectionError, OSError, RuntimeError):
            if not trocou and time.time() > fim - limite + 420 and win == '10' and 'AMD' in R['host']:
                diz('a máquina virtual parou na partida, defeito conhecido do Windows 10 neste servidor AMD: ligo de novo com outro modelo de processador')
                t.vm.matar(); t.cpu = 'EPYC-Milan'; t.ligar(); trocou = True
    return False


def abrir_bat(t, arquivo, espera, limite, foto=None):
    """Como a pessoa faz: dois cliques no arquivo, Sim na pergunta de administrador."""
    t.usuario('explorer.exe C:\\trat\\' + arquivo)
    fim = time.time() + 40
    while time.time() < fim and t.ps("@(Get-Process consent -ErrorAction SilentlyContinue).Count", 60) in ('', '0'): time.sleep(1.5)
    time.sleep(3)
    if foto: t.foto(foto + '_pergunta_de_administrador')
    t.vm.tecla_junto(['alt', 'y'])
    l = t.aguardar(espera, limite, 'powershell')
    if foto: t.foto(foto)
    return l


def clicar(t, padrao, espera=1.5):
    l = t.alvos('powershell')
    a = t.achar(padrao, l)
    if not a:
        anotar('clicar em ' + padrao, 'não achei: %s' % [x['nome'] for x in l if x['tipo'] == 'Button'][:40], False)
        return None
    t.vm.clicar(a['x'] + a['w'] / 2, a['y'] + a['h'] / 2)
    time.sleep(espera)
    return a


def marcar_linha(t, uid, prog):
    ordem = [u for u, e, r in prog if u.split(':')[0] == uid.split(':')[0]]
    l = t.alvos('powershell')
    a = next((x for x in l if not x.get('nome') and x['w'] > 900 and 100 < x['h'] < 460 and x['y'] > 200 and not x.get('fora')), None)
    if uid not in ordem or not a:
        anotar('marcar a linha ' + uid, 'não achei a lista ou o item', False)
        return False
    t.vm.clicar(a['x'] + 200, a['y'] + 12); time.sleep(0.5)
    t.vm.tecla('home'); time.sleep(0.4)
    for _ in range(ordem.index(uid)): t.vm.tecla('down'); time.sleep(0.09)
    t.vm.tecla('spc'); time.sleep(0.8)
    nome = julga.ITENS[uid]['Nome'].upper()
    certo = any((x.get('nome') or '').upper().startswith(nome + '\r') or (x.get('nome') or '').upper().startswith(nome + '\n') for x in t.alvos('powershell'))
    anotar('marquei a linha ' + uid, nome, certo)
    return certo


def fechar_desfazer(t):
    t.vm.tecla_junto(['alt', 'f4'])
    time.sleep(3)
    t.vm.tecla('n')
    time.sleep(4)


def relatorios(t):
    o = t.ps("(Get-ChildItem C:\\backup-jogos\\relatorio-*.txt | Sort-Object LastWriteTime | ForEach-Object { \"##### $($_.Name)\"; Get-Content $_.FullName -Encoding UTF8 }) -join \"`n\"; '##### erros internos'; Get-Content C:\\backup-jogos\\erros-internos.txt -ErrorAction SilentlyContinue; '##### pasta'; Get-ChildItem C:\\backup-jogos -Recurse | ForEach-Object { \"$($_.Length) $($_.FullName)\" }", 240)
    open('%s/%s_relatorios.txt' % (saida, t.nome), 'w').write(o)
    e = o.split('##### erros internos')[1].split('##### pasta')[0].strip()
    anotar('erros internos do programa', e or 'nenhum', not e)
    ruins = sorted({l.strip() for l in o.split('\n') if 'CONSEGUI' in l or 'inesperado' in l})
    anotar('falhas nos relatórios', ruins or 'nenhuma', not ruins)


def efeitos(t, q):
    vm = t.vm
    t.ps("Get-Process msedge,SystemSettings,notepad -ErrorAction SilentlyContinue | Stop-Process -Force")
    t.usuario('powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File C:\\trat\\efeitos.ps1 C:\\lab\\efeitos.json', 'C:\\lab\\efeitos.json', 240)
    try: x = json.loads(vm.ler('C:\\lab\\efeitos.json').decode('utf-8-sig', 'replace'))
    except Exception as e: x = {'erro': str(e)}
    R.setdefault('efeitos', {})[q] = x
    anotar('efeitos ' + q, {k: v for k, v in x.items() if k != 'no_menu_iniciar'})
    vm.tecla_junto(['meta_l', 'm']); time.sleep(2)
    t.foto(q + '_area_de_trabalho')
    t.ps("Remove-Item C:\\lab\\aviso.fim -ErrorAction SilentlyContinue")
    t.usuario('powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File C:\\trat\\aviso.ps1', 'C:\\lab\\aviso.fim', 60)
    t.foto(q + '_aviso_na_tela')
    time.sleep(6)
    for teclas, nome, espera in ((['meta_l', 'g'], 'win_g', 7), (['meta_l', 'w'], 'win_w', 9), (['meta_l'], 'iniciar', 6)):
        vm.tecla_junto(teclas); time.sleep(espera); t.foto(q + '_' + nome); vm.tecla('esc'); time.sleep(1.5)
        if nome == 'win_g': t.ps("Get-Process OpenWith -ErrorAction SilentlyContinue | Stop-Process -Force")
    vm.tecla('meta_l'); time.sleep(3)
    t.escrever('weather'); time.sleep(9); t.foto(q + '_pesquisa'); vm.tecla('esc'); time.sleep(1); vm.tecla('esc'); time.sleep(1)
    for _ in range(5): vm.tecla('shift'); time.sleep(0.12)
    time.sleep(3); t.foto(q + '_shift_cinco_vezes'); vm.tecla('esc'); time.sleep(1)
    vm.clicar(640, 380, botao='right'); time.sleep(4); t.foto(q + '_botao_direito'); vm.tecla('esc'); time.sleep(1)
    for c, nome, espera in (('explorer.exe', 'explorador', 6), ('explorer.exe ms-settings:themes', 'config_temas', 9), ('explorer.exe ms-settings:windowsupdate', 'config_update', 10), ('explorer.exe ms-settings:storagepolicies', 'config_sensor', 9), ('explorer.exe ms-settings:privacy-location', 'config_local', 9)):
        t.usuario(c); time.sleep(espera); t.foto(q + '_' + nome)
        t.ps("Get-Process SystemSettings -ErrorAction SilentlyContinue | Stop-Process -Force; (New-Object -ComObject Shell.Application).Windows() | ForEach-Object { $_.Quit() }")
    vm.tecla_junto(['meta_l', 'm']); time.sleep(1)


def janela():
    t = comeco()
    vm = t.vm
    efeitos(t, 'antes')
    s0 = t.prova('original')
    ini = time.time()
    l = abrir_bat(t, '1-aplicar.bat', '^Deixando o Windows pronto', 90, 'aplicar')
    if not l: return anotar('abrir o 1-aplicar.bat', 'não abriu', False)
    time.sleep(45); t.foto('aplicar_no_meio')
    l = t.aguardar('^Terminei', 2400, 'powershell')
    anotar('1-aplicar.bat terminou sozinho em %.0f s' % (time.time() - ini), bool(l), bool(l))
    t.foto('aplicar_terminou')
    antes = ligado_em(t)
    clicar(t, '^Reiniciar agora')
    anotar('o botão Reiniciar agora reiniciou o PC', '', esperar_reinicio(t, antes))
    vm = t.vm
    anotar('programas que abriram com o Windows depois de aplicar', ligaram(t))
    prog = lista_do_programa(t); uids = [u for u, e, r in prog]
    s1 = t.prova('aplicado', tentar=True)
    tudo_desligado(t, s1, uids, 'depois do 1-aplicar.bat pela janela')
    efeitos(t, 'depois')
    l = abrir_bat(t, '2-desfazer.bat', '^Marque o que você quer de volta', 240, 'desfazer')
    if not l: return anotar('abrir o 2-desfazer.bat', 'não abriu', False)
    s = t.prova('antes_das_abas')
    for n, (nome, idd) in enumerate(zip(ABAS, IDS), 1):
        daqui = [u for u in uids if u.split(':')[0] == idd and u not in OPCIONAIS and julga.desligado(u, s1, win, VERSAO) is not None]
        juntos = sorted({x for u in daqui for x in [u] + julga.L(julga.ITENS.get(u, {}).get('Libera'))})
        ini = time.time()
        if not clicar(t, '^%d\\. %s' % (n, nome)): continue
        if n % 3 == 0: clicar(t, '^DESFAZER A ABA %d TODA' % n, 2.5)
        else:
            clicar(t, '^Marcar todos$', 1.5)
            t.foto('aba_%02d_marcada' % n)
            clicar(t, '^DESFAZER MARCADOS', 2.5)
        t.foto('aba_%02d_pergunta' % n)
        vm.tecla('ret')
        ok = t.aguardar('^Voltei ao normal', 1500, 'powershell')
        time.sleep(2); t.foto('aba_%02d_desfeita' % n)
        e = t.prova('aba_%02d_desfeita' % n)
        ruins = [[u, f] for u in daqui for f in [julga.voltou(u, e, s0, win, False)] if f]
        mais = julga.mexeu_a_mais(s, e, juntos, win)
        anotar('aba %d: %d itens voltaram ao que eram (%.0f s)' % (n, len(daqui) - len(ruins), time.time() - ini), {'não voltou': ruins, 'mexeu a mais': mais} if ruins or mais else 'todos', bool(ok) and not ruins and not mais)
        ini = time.time()
        clicar(t, '^Marcar todos$', 1.5)
        clicar(t, '^APLICAR MARCADOS', 2.5)
        vm.tecla('ret')
        ok = t.aguardar('^Mudei agora', 1500, 'powershell')
        time.sleep(2); t.foto('aba_%02d_aplicada' % n)
        s = t.prova('aba_%02d_aplicada' % n)
        ruins = [[u, f] for u in daqui for f in [julga.desligado(u, s, win, VERSAO, False)] if f]
        anotar('aba %d: %d itens desligados de novo (%.0f s)' % (n, len(daqui) - len(ruins), time.time() - ini), ruins or 'todos', bool(ok) and not ruins)
        extras = [x for x in juntos if x not in daqui]
        if extras: s = t.prova('aba_%02d_aplicada2' % n)
    for n, uid in ((8, 'servicos:temas'), (8, 'servicos:telefonia'), (9, 'apps:xbox'), (5, 'avisos:telinhas'), (13, 'sistema:compat')):
        clicar(t, '^%d\\. ' % n)
        marcar_linha(t, uid, prog)
    t.foto('cinco_marcados')
    clicar(t, '^DESFAZER MARCADOS', 2.5); t.foto('cinco_pergunta'); vm.tecla('ret')
    t.aguardar('^Voltei ao normal', 900, 'powershell'); time.sleep(2); t.foto('cinco_desfeitos')
    e = t.prova('cinco_desfeitos')
    ruins = [[u, f] for u in ('servicos:temas', 'servicos:telefonia', 'apps:xbox', 'avisos:telinhas', 'sistema:compat') for f in [julga.voltou(u, e, s0, win, False)] if f]
    anotar('cinco itens de abas diferentes desfeitos juntos', ruins or 'os cinco voltaram', not ruins)
    fechar_desfazer(t)
    ini = time.time()
    l = abrir_bat(t, '1-aplicar.bat', '^Terminei', 2400)
    t.foto('aplicar_de_novo')
    anotar('1-aplicar.bat de novo, em %.0f s' % (time.time() - ini), bool(l), bool(l))
    clicar(t, '^Fechar$', 4)
    e = t.prova('aplicado_de_novo')
    tudo_desligado(t, e, uids, 'depois de rodar o 1-aplicar.bat de novo', False)
    l = abrir_bat(t, '2-desfazer.bat', '^Marque o que você quer de volta', 240)
    ini = time.time()
    clicar(t, '^DESFAZER TUDO$', 2.5); t.foto('pergunta_desfazer_tudo'); vm.tecla('ret')
    l = t.aguardar('^Voltou ao que era antes', 2400, 'powershell')
    time.sleep(2); t.foto('desfez_tudo')
    anotar('DESFAZER TUDO terminou em %.0f s' % (time.time() - ini), bool(l), bool(l))
    vm.tecla_junto(['alt', 'f4']); time.sleep(3); t.foto('pergunta_reiniciar')
    antes = ligado_em(t)
    vm.tecla('ret')
    anotar('reiniciou ao fechar', '', esperar_reinicio(t, antes))
    vm = t.vm
    anotar('programas que abriram com o Windows depois de desfazer tudo', ligaram(t))
    e = t.prova('desfeito')
    comparar_com_o_original(t, s0, e, uids)
    efeitos(t, 'volta')
    relatorios(t)
    t.desligar()


def comparar_com_o_original(t, s0, e, uids):
    ruins = [[u, f] for u in uids if u not in OPCIONAIS for f in [julga.voltou(u, e, s0, win)] if f]
    anotar('depois de desfazer tudo e reiniciar: %d itens iguais ao Windows de antes' % (len([u for u in uids if u not in OPCIONAIS]) - len(ruins)), ruins or 'todos', not ruins)
    a, d = julga.achatar(s0), julga.achatar(e)
    outros = ['%s %s: %s -> %s' % (k[0], k[1], str(a.get(k))[:100], str(d.get(k))[:100]) for k in sorted(set(a) | set(d)) if a.get(k) != d.get(k) and k not in julga.RUIDO]
    anotar('diferenças em relação ao começo', outros or 'nenhuma')


def clicar_em(t, processos, padrao, limite=60, espera=3):
    fim = time.time() + limite
    while time.time() < fim:
        l = t.alvos(processos)
        a = t.achar(padrao, l)
        if a and a['ativo']:
            t.vm.clicar(a['x'] + a['w'] / 2, a['y'] + a['h'] / 2)
            time.sleep(espera)
            return a
        time.sleep(3)
    anotar('clicar em %s de %s' % (padrao, processos), 'não achei: %s' % [x['nome'][:40] for x in l if x['tipo'] in ('Button', 'Hyperlink', 'ListItem')][:30], False)


def versoes(t, nome):
    t.usuario('powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File C:\\trat\\loja.ps1 C:\\lab\\loja.json', 'C:\\lab\\loja.json', 120, True)
    x = json.loads(t.vm.ler('C:\\lab\\loja.json').decode('utf-8-sig', 'replace'))
    R.setdefault('versoes', {})[nome] = x
    anotar('versões ' + nome, {k: v for k, v in x.items() if k != 'apps'})
    return x


def faltando(t, s0, e, quando, reiniciou=True):
    uids = [u for u, a, b in lista_do_programa(t)]
    return tudo_desligado(t, e, uids, quando, reiniciou), uids


def caminho():
    """O PC de quem usou o arquivo antigo, depois a versao 6 e agora a nova."""
    t = comeco()
    vm = t.vm
    efeitos(t, 'antes')
    s0 = t.prova('original')
    ini = time.time()
    abrir_bat(t, '1-otimizar-tudo.bat', '^(Tudo pronto|Terminou):', 3600, 'v5')
    l = t.aguardar('^(Tudo pronto|Terminou):', 60, 'powershell') or []
    anotar('arquivo antigo (1-otimizar-tudo.bat) terminou em %.0f s' % (time.time() - ini), [x['nome'] for x in l if re.search('^(Tudo pronto|Terminou):', x['nome'])][:1], bool(l))
    t.reiniciar(120); vm = t.vm
    anotar('programas que abriram depois do arquivo antigo', ligaram(t))
    t.prova('v5')
    l = abrir_bat(t, 'v6-1-aplicar.bat', '^Terminei', 3000, 'v6')
    anotar('versão 6 terminou', bool(l), bool(l))
    clicar(t, '^Fechar$', 4)
    t.reiniciar(120); vm = t.vm
    t.prova('v6')
    anotar('programas que abriram depois da versão 6', ligaram(t))
    prog6 = lista_do_programa(t, 'v6-2-desfazer.bat')
    l = abrir_bat(t, 'v6-2-desfazer.bat', '^Marque o que você quer de volta', 240)
    for n, uid in ((4, 'propaganda:identidade'), (5, 'avisos:aderencia'), (8, 'servicos:impressao'), (13, 'sistema:mapas')):
        clicar(t, '^%d\\. ' % n)
        marcar_linha(t, uid, prog6)
    clicar(t, '^DESFAZER MARCADOS', 2.5); vm.tecla('ret')
    l = t.aguardar('^Voltei ao normal', 900, 'powershell'); time.sleep(2); t.foto('v6_religados')
    fechar_desfazer(t)
    t.prova('v6_com_itens_religados')
    ini = time.time()
    l = abrir_bat(t, '1-aplicar.bat', '^Terminei', 3000, 'v7')
    anotar('versão nova terminou em %.0f s' % (time.time() - ini), bool(l), bool(l))
    antes = ligado_em(t)
    clicar(t, '^Reiniciar agora')
    anotar('reiniciou pelo botão', '', esperar_reinicio(t, antes)); vm = t.vm
    anotar('programas que abriram com o Windows depois da versão nova', ligaram(t))
    e = t.prova('v7', tentar=True)
    f, uids = faltando(t, s0, e, 'arquivo antigo, depois versão 6 com 4 itens religados, depois a nova')
    efeitos(t, 'depois_dos_tres')
    l = abrir_bat(t, '2-desfazer.bat', '^Marque o que você quer de volta', 240, 'desfazer')
    ini = time.time()
    clicar(t, '^DESFAZER TUDO$', 2.5); t.foto('pergunta_desfazer_tudo'); vm.tecla('ret')
    l = t.aguardar('^Voltou ao que era antes', 5400, 'powershell'); time.sleep(2); t.foto('desfez_tudo')
    anotar('DESFAZER TUDO terminou em %.0f s' % (time.time() - ini), [x['nome'] for x in l or [] if x['nome'].startswith('Voltou ao que')][:1], bool(l))
    vm.tecla_junto(['alt', 'f4']); time.sleep(3)
    antes = ligado_em(t)
    vm.tecla('ret')
    anotar('reiniciou ao fechar', '', esperar_reinicio(t, antes)); vm = t.vm
    anotar('programas que abriram com o Windows depois de desfazer tudo', ligaram(t))
    comparar_com_o_original(t, s0, t.prova('desfeito'), uids)
    relatorios(t)
    t.desligar()


TELA = 'ApplicationFrameHost,SystemSettings'
LOJA = 'ApplicationFrameHost,WinStore.App'


def clicar_se_houver(t, processos, padrao, limite=20, espera=3):
    fim = time.time() + limite
    while time.time() < fim:
        a = t.achar(padrao, t.alvos(processos))
        if a and a['ativo']:
            t.vm.clicar(a['x'] + a['w'] / 2, a['y'] + a['h'] / 2)
            time.sleep(espera)
            return a['nome']
        time.sleep(3)
    return None


def voltar_para_o_programa(t):
    """A tela do Windows Update abre por cima da janela do programa. A pessoa fecha essa tela e clica na janela."""
    t.ps("Get-Process SystemSettings, WinStore.App -ErrorAction SilentlyContinue | Stop-Process -Force"); time.sleep(3)
    j = next((x for x in t.alvos('powershell') if x['tipo'] == 'Window' and x['w'] > 600), None)
    if j: t.vm.clicar(j['x'] + 300, j['y'] + 14); time.sleep(1)
    return bool(j)


def atualizar_pela_tela(t):
    """Verificar se ha atualizacoes, na tela que o programa abriu."""
    t.foto('tela_de_atualizacao')
    anotar('cliquei em retomar as atualizações', clicar_se_houver(t, TELA, '^Resume updates', 25, 8) or 'não apareceu')
    a = clicar_se_houver(t, TELA, '^(Check for updates|Retry|Download)', 90, 8)
    anotar('cliquei em verificar se há atualizações', a or 'não achei o botão', bool(a))
    if not a: anotar('textos da tela', [x['nome'][:90] for x in t.alvos(TELA) if x.get('nome')][:40])
    achou = []
    for k in range(75):
        time.sleep(40)
        if k % 6 == 0: t.foto('procurando_%02d' % k)
        l = [x['nome'][:150].replace('\r', ' ').replace('\n', ' ') for x in t.alvos(TELA) if x.get('nome')]
        achou = [x for x in l if re.search(r'(?i)KB\d|download|install|pending|up to date|error|restart|checking|something went', x)]
        andando = any(re.search(r'(?i)^(downloading|installing|pending (install|download)|preparing|checking)', x) or re.search(r'(?i)(downloading|installing) - \d', x) for x in achou)
        if not andando and any(re.search(r'(?i)restart now|restart required|pending restart|you.re up to date', x) for x in achou): break
    t.foto('procurou')
    bom = any(re.search(r'(?i)KB\d|restart now|restart required|pending restart|up to date', x) for x in achou) and not any(re.search(r'(?i)managed by your org.*block|error', x) for x in achou)
    anotar('o Windows Update pela tela, em %d s' % (40 * (k + 1)), achou[:16], bom)


def atualizar_a_loja(t, v0):
    """Procurar as atualizacoes dentro da Loja, com a regra do 1-aplicar.bat ligada."""
    for vez in range(3):
        t.usuario('explorer.exe ms-windows-store://downloadsandupdates'); time.sleep(45); t.foto('loja_abriu_%d' % vez)
        a = clicar_se_houver(t, LOJA, '^Update now$', 15, 5)
        if a:
            anotar('a Loja pediu para se atualizar primeiro', a)
            time.sleep(200); t.foto('loja_se_atualizou_%d' % vez)
            t.ps("Get-Process WinStore.App -ErrorAction SilentlyContinue | Stop-Process -Force"); time.sleep(5)
            continue
        a = clicar_se_houver(t, LOJA, '^(Get updates|Check for updates)', 60, 5)
        if a: break
        t.ps("Get-Process WinStore.App -ErrorAction SilentlyContinue | Stop-Process -Force"); time.sleep(20)
    anotar('cliquei em procurar atualizações na Loja', a or [x['nome'][:60] for x in t.alvos(LOJA) if x.get('nome')][:40], bool(a))
    time.sleep(75); t.foto('loja_procurou')
    b = clicar_se_houver(t, LOJA, '^Update all', 30, 5)
    anotar('cliquei em atualizar tudo na Loja', b or 'não apareceu: a Loja começou sozinha')
    antes = None
    for k in range(10):
        time.sleep(80)
        if k % 3 == 0: t.foto('loja_baixando_%d' % k)
        agora = versoes(t, 'loja_%d' % k)
        if k > 3 and antes == agora['apps']: break
        antes = agora['apps']
    t.foto('loja_terminou')
    mudou = {k: '%s -> %s' % (v0['apps'][k], v) for k, v in agora['apps'].items() if k in v0['apps'] and v0['apps'][k] != v}
    anotar('aplicativos atualizados pela Loja com o que o 1-aplicar.bat deixa', mudou or 'nenhum', bool(mudou))
    anotar('aplicativos novos depois da Loja', sorted(set(agora['apps']) - set(v0['apps'])) or 'nenhum')
    t.script('explora2.ps1', 'eventos Microsoft.Copilot', 300, nome='eventos_copilot_loja', mostrar=5)
    t.ps("Get-Process WinStore.App -ErrorAction SilentlyContinue | Stop-Process -Force")


def reiniciar_pela_tela(t, limite=3600):
    """A pessoa clica em Reiniciar agora na tela do Windows Update. Fotografo ate o Windows voltar."""
    antes = ligado_em(t)
    t.ps("Get-Process SystemSettings -ErrorAction SilentlyContinue | Stop-Process -Force"); time.sleep(3)
    t.usuario('explorer.exe ms-settings:windowsupdate'); time.sleep(15)
    a = clicar_se_houver(t, TELA, '^Restart now', 90, 1)
    anotar('cliquei em reiniciar agora na tela do Windows Update', a or [x['nome'][:80] for x in t.alvos(TELA) if x.get('nome')][:30], bool(a))
    ini = time.time(); prox = 0; n = 0
    while a and time.time() - ini < limite:
        if time.time() - ini >= prox and n < 40:
            try: t.foto('reiniciando_%04ds' % (time.time() - ini)); n += 1
            except Exception as e: diz('foto: %s' % e)
            prox += 30 if prox < 300 else 120
        try:
            t.vm.agente(15)
            x = ligado_em(t)
            if x and x != antes:
                s = time.time() - ini
                t.explorer(1800); time.sleep(180); t.foto('voltou')
                anotar('o Windows reiniciou com a atualização em %.0f s' % s, x, True)
                return True
        except (TimeoutError, ConnectionError, OSError, RuntimeError): pass
        time.sleep(3)
    anotar('o Windows reiniciou com a atualização', 'não voltou em %d s' % limite, False)
    return False


def religar_vendo(t):
    s, preso = desligar_vendo(t, 1800)
    anotar('desligou em %.0f s' % s, 'PRESO, tive que cortar' if preso else 'sozinho', not preso)
    for vez in range(3):
        s = ligar_vendo(t, 2700)
        anotar('ligou', s and 'em %.0f s' % s, bool(s))
        if not s: raise TimeoutError('não ligou depois da atualização')
        fim = time.time() + 600
        while time.time() < fim and t.vm.vivo(): time.sleep(2)
        if t.vm.vivo(): break
        anotar('o Windows desligou sozinho ao terminar a atualização', 'é o Atualizar e desligar do próprio Windows 11, acontece também sem os meus arquivos; liguei de novo')
    t.explorer(1800); time.sleep(30)


def atualizacao():
    t = comeco()
    s0 = t.prova('original')
    ok, o, s = t.bat('1-aplicar.bat', 'aplicar', nome='aplicar')
    t.ps("$k='HKLM:\\SOFTWARE\\Microsoft\\WindowsUpdate\\UX\\Settings'; foreach($n in (Get-Item $k).Property){ if($n -like 'Pause*'){ Remove-ItemProperty $k $n -ErrorAction SilentlyContinue } }")
    t.reiniciar(150); vm = t.vm
    e = t.prova('aplicado')
    f, uids = faltando(t, s0, e, 'antes de atualizar')
    v0 = versoes(t, 'antes')
    l = abrir_bat(t, '2-desfazer.bat', '^Marque o que você quer de volta', 240, 'travado')
    clicar(t, '^LIGAR ATUALIZAÇÕES$', 2.5); t.foto('pergunta_ligar'); vm.tecla('ret')
    l = t.aguardar('^Atualizações ligadas', 300, 'powershell'); time.sleep(12); t.foto('ligou')
    anotar('LIGAR ATUALIZAÇÕES', bool(l), bool(l))
    atualizar_pela_tela(t)
    anotar('voltei para a janela do programa', '', voltar_para_o_programa(t))
    fechar_desfazer(t)
    atualizar_a_loja(t, v0)
    reiniciar_pela_tela(t)
    x = versoes(t, 'depois_da_tela')
    anotar('aplicativos novos depois de atualizar pela tela', sorted(set(x['apps']) - set(v0['apps'])) or 'nenhum')
    vazio = 0
    for n in range(5):
        o = t.script('atualizar.ps1', 'instalar', 5400, nome='atualizar_%d' % n)
        anotar('Windows Update, vez %d' % (n + 1), [x[:170] for x in o.split('\n') if x.strip()])
        vazio = vazio + 1 if 'NADA' in o else 0
        if vazio: break
        religar_vendo(t)
        x = versoes(t, 'vez_%d' % (n + 1))
        anotar('aplicativos novos depois da vez %d' % (n + 1), sorted(set(x['apps']) - set(v0['apps'])) or 'nenhum')
    vm = t.vm
    v2 = versoes(t, 'depois_do_windows_update')
    e = t.prova('atualizado')
    voltaram = [u for u in uids if u not in OPCIONAIS and julga.desligado(u, e, win, VERSAO) and not julga.desligado(u, json.load(open('%s/estado_%s_aplicado.json' % (saida, t.nome))), win, VERSAO)]
    anotar('o que a atualização trouxe de volta', voltaram)
    t.script('explora2.ps1', 'eventos Microsoft.Copilot', 300, nome='eventos_copilot_fim', mostrar=5)
    l = abrir_bat(t, '2-desfazer.bat', '^Marque o que você quer de volta', 300)
    t.foto('ligado')
    clicar(t, '^TRAVAR ATUALIZAÇÕES$', 2.5); t.foto('pergunta_travar'); vm.tecla('ret')
    l = t.aguardar('^Atualizações travadas', 600, 'powershell'); time.sleep(3); t.foto('travou')
    anotar('TRAVAR ATUALIZAÇÕES', bool(l), bool(l))
    if l and t.achar('^Voltou com a atualização', t.alvos('powershell')):
        vm.tecla('ret')
        l = t.aguardar('^Mudei agora', 1800, 'powershell'); time.sleep(2); t.foto('aplicou_o_que_voltou')
        anotar('aplicou de novo o que voltou', bool(l), bool(l))
    fechar_desfazer(t)
    for vez in 1, 2:
        t.reiniciar(150); vm = t.vm
        e = t.prova('travado_reiniciado' if vez == 1 else 'travado_reiniciado_2', tentar=vez == 1)
        tudo_desligado(t, e, uids, 'depois de atualizar, travar e reiniciar %d vez%s' % (vez, 'es' if vez > 1 else ''))
    efeitos(t, 'atualizado')
    relatorios(t)
    ok, o, s = t.bat('2-desfazer.bat', 'desfazer-tudo', nome='desfazer_tudo')
    t.reiniciar(150)
    comparar_com_o_original(t, s0, t.prova('desfeito'), uids)
    t.desligar()


def novo_teste(nome):
    t = Teste(nome)
    t.ligar(); t.explorer(); time.sleep(5)
    t.ps("$d=(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=5'|Where-Object VolumeName -like 'FERR*'|Select-Object -First 1).DeviceID; New-Item -ItemType Directory -Force C:\\lab|Out-Null; icacls C:\\lab /grant 'Everyone:(OI)(CI)F' | Out-Null; "
         "Add-Type -AssemblyName System.IO.Compression.FileSystem; [IO.Compression.ZipFile]::ExtractToDirectory(\"$d\\f.zip\",'C:\\trat')", 600)
    return t


def explora2():
    """Teams volta sozinho? E como guardar uma copia do motor dos Widgets, que nao vem guardado."""
    x = lambda t, f, l=900: t.script('explora2.ps1', f, l, nome=re.sub(r'[^a-z0-9]+', '_', f.lower())[:50], mostrar=60)
    for modo in ('conta', 'chave', 'tudo'):
        t = novo_teste(modo)
        x(t, 'estado MSTeams')
        x(t, 'tirar MSTeams %s' % modo)
        for _ in range(4): time.sleep(90); x(t, 'estado MSTeams')
        x(t, 'manutencao'); time.sleep(60)
        t.reiniciar(120)
        for _ in range(6): x(t, 'estado MSTeams'); time.sleep(100)
        x(t, 'quem MSTeams')
        if modo == 'tudo':
            w = 'Microsoft.WidgetsPlatformRuntime'
            x(t, 'estado ' + w)
            x(t, 'provisionar ' + w)
            x(t, "tirar 'MicrosoftWindows.Client.WebExperience,%s' conta" % w)
            x(t, 'estado ' + w)
            t.reiniciar(120)
            x(t, 'estado ' + w)
            x(t, 'manutencao'); time.sleep(60)
            x(t, "voltar 'MicrosoftWindows.Client.WebExperience,%s'" % w)
            t.vm.tecla_junto(['meta_l', 'w']); time.sleep(10); t.foto('win_w_de_volta'); t.vm.tecla('esc')
            x(t, 'desprovisionar ' + w)
            x(t, 'estado ' + w)
            x(t, "winget '9N3RK8ZV2ZR8,9MSSGKG348SP,9NRX63209R7B,9NMPJ99VJBWV'")
            x(t, 'tirar %s conta' % w)
            x(t, 'instalar 9N3RK8ZV2ZR8', 700)
            x(t, 'estado ' + w)
        t.desligar()


def explora3():
    t = preparar()
    x = lambda f, l=900, a='explora3.ps1': t.script(a, f, l, nome=re.sub(r'[^a-z0-9]+', '_', f.lower())[:50], mostrar=80)
    y = lambda f, l=900: x(f, l, 'explora2.ps1')
    x('sozinhos')
    if win == '10': x('onenote')
    else:
        w = 'Microsoft.WidgetsPlatformRuntime'
        y('estado ' + w)
        y('provisionar ' + w)
        y("tirar 'MicrosoftWindows.Client.WebExperience,%s' conta" % w)
        y('estado ' + w)
        t.reiniciar(150)
        y('estado ' + w)
        t.vm.tecla_junto(['meta_l', 'w']); time.sleep(8); t.foto('win_w_sem_widgets'); t.vm.tecla('esc')
        y("voltar 'MicrosoftWindows.Client.WebExperience,%s'" % w)
        time.sleep(10); t.vm.tecla_junto(['meta_l', 'w']); time.sleep(12); t.foto('win_w_de_volta'); t.vm.tecla('esc')
        y('desprovisionar ' + w)
        y('estado ' + w)
    x('temas')
    t.reiniciar(100)
    x('tema'); t.foto('antes_do_tema')
    t.usuario('explorer.exe C:\\Windows\\Resources\\Themes\\dark.theme' if win == '11' else 'explorer.exe C:\\Windows\\Resources\\Themes\\Light.theme')
    time.sleep(20); t.foto('tema_trocado'); x('tema')
    t.usuario('explorer.exe ms-settings:colors'); time.sleep(8); t.foto('cores')
    t.ps("Get-Process SystemSettings -ErrorAction SilentlyContinue | Stop-Process -Force")
    x('winget', 1200)
    t.desligar()


def office():
    """Depois da atualizacao de verdade, quem traz o Office Hub de volta, e como tirar de vez."""
    pac = 'Microsoft.MicrosoftOfficeHub'
    x = lambda t, f, l=900: t.script('explora2.ps1', f, l, nome=re.sub(r'[^a-z0-9]+', '_', f.lower())[:50], mostrar=30)
    t = preparar()
    x(t, 'estado ' + pac)
    for n in range(5):
        o = t.script('atualizar.ps1', 'instalar', 5400, nome='atualizar_%d' % n)
        if 'NADA' in o: break
        t.vm.desligar(3600); t.ligar(2700); t.explorer(1800); time.sleep(240)
    x(t, 'estado ' + pac); x(t, 'eventos MicrosoftOfficeHub')
    t.desligar()
    for modo in ('conta', 'chave', 'tudo'):
        c = Teste(modo, t)
        c.ligar(); c.explorer(); time.sleep(60)
        x(c, 'estado ' + pac); x(c, 'tirar %s %s' % (pac, modo))
        for _ in range(2): time.sleep(60); x(c, 'estado ' + pac)
        for vez in range(2):
            c.reiniciar(150); x(c, 'estado ' + pac); time.sleep(150); x(c, 'estado ' + pac)
        x(c, 'eventos MicrosoftOfficeHub')
        c.desligar()


def explora4():
    """Quem traz o Teams de volta, e se ele volta pela Loja quando a pessoa pede."""
    x = lambda t, f, l=900: t.script('explora2.ps1', f, l, nome=re.sub(r'[^a-z0-9]+', '_', f.lower())[:50], mostrar=30)
    t = novo_teste('livre')
    x(t, 'agenda')
    x(t, 'tirar MSTeams conta')
    for _ in range(9):
        time.sleep(45)
        if 'Installed' in x(t, 'estado MSTeams'): break
    x(t, 'eventos MSTeams'); x(t, 'agenda')
    t.desligar()
    t = novo_teste('sem_agenda')
    x(t, 'semagenda MSTeams'); x(t, 'tirar MSTeams conta')
    for _ in range(7): time.sleep(60); x(t, 'estado MSTeams')
    t.desligar()
    t = novo_teste('programa')
    time.sleep(120)
    t.bat('1-aplicar.bat', 'aplicar', nome='aplicar')
    for _ in range(3): time.sleep(50); x(t, 'estado MSTeams')
    t.reiniciar(120)
    x(t, 'estado MSTeams')
    ok, o, s = t.bat('2-desfazer.bat', 'desfazer-itens', ['apps:teams'], 1800, nome='voltar_teams')
    anotar('voltar o Teams em %.0f s' % s, [l.strip()[:300] for l in o.split('\n') if l.strip()][-14:])
    for _ in range(8): x(t, 'estado MSTeams'); time.sleep(60)
    x(t, 'eventos MSTeams')
    t.foto('teams')
    ok, o, s = t.bat('2-desfazer.bat', 'aplicar-itens', ['apps:teams'], 1800, nome='tirar_teams')
    x(t, 'estado MSTeams')
    t.desligar()


def explora5():
    """O Copilot de verdade e um programa a parte, que registra de novo o Office Hub."""
    x = lambda t, f, l=900: t.script('explora5.ps1', f, l, nome=f, mostrar=120)
    y = lambda t, f, l=900: t.script('explora2.ps1', f, l, nome=re.sub(r'[^a-z0-9]+', '_', f.lower())[:50], mostrar=20)
    t = novo_teste('copilot')
    time.sleep(60)
    x(t, 'olhar')
    if win == '11': x(t, 'instalar', 1200); time.sleep(60); x(t, 'olhar')
    y(t, "tirar 'Microsoft.Copilot,Microsoft.MicrosoftOfficeHub' conta")
    x(t, 'tirar'); time.sleep(20); x(t, 'olhar')
    t.reiniciar(150); x(t, 'olhar'); y(t, "estado 'Microsoft.Copilot,Microsoft.MicrosoftOfficeHub'")
    if win == '11': x(t, 'instalar', 1200); time.sleep(60); x(t, 'olhar')
    t.desligar()


def explora6():
    """Windows 10: quem instala o aplicativo Microsoft.Copilot quando o Windows Update volta a funcionar, e se a marca de nao reinstalar segura."""
    x = lambda t, f, l=900: t.script('explora2.ps1', f, l, nome=re.sub(r'[^a-z0-9]+', '_', f.lower())[:50], mostrar=30)
    for nome, marca in (('sem_marca', False), ('com_marca', True)):
        t = novo_teste(nome)
        time.sleep(90)
        t.bat('1-aplicar.bat', 'aplicar', nome='aplicar')
        if marca: t.ps("New-Item -Force 'HKLM:\\SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\Appx\\AppxAllUserStore\\Deprovisioned\\Microsoft.Copilot_8wekyb3d8bbwe' | Out-Null")
        t.reiniciar(120)
        x(t, 'eventos Copilot')
        t.bat('2-desfazer.bat', 'ligar-atualizacoes', nome='ligar')
        veio = False
        for k in range(16):
            time.sleep(55)
            if 'Installed' in x(t, 'estado Microsoft.Copilot'): veio = True; break
        if not veio:
            t.usuario('explorer.exe ms-windows-store://downloadsandupdates')
            for k in range(8):
                time.sleep(55)
                if 'Installed' in x(t, 'estado Microsoft.Copilot'): veio = True; break
        anotar(nome + ': o aplicativo Copilot apareceu', veio)
        x(t, 'eventos Copilot')
        t.foto('fim')
        t.desligar()


def explora7(casos):
    """Windows 11: o motor dos Widgets voltou sozinho em um de uns trinta testes. Tiro, reinicio varias vezes, trago de volta sem internet e tiro de novo."""
    x = lambda t, f, l=600: t.script('explora7.ps1', f, l, nome=f, mostrar=30)
    for caso in casos:
        t = novo_teste(caso.replace('+', '_'))
        time.sleep(100)
        x(t, 'mostrar'); x(t, 'inbox')
        s0 = t.prova('original')
        if caso.startswith('bat'): t.bat('1-aplicar.bat', 'aplicar', nome='aplicar'); x(t, 'mostrar')
        else: x(t, caso)
        for vez in (1, 2, 3):
            t.reiniciar(170)
            o = x(t, 'mostrar')
            anotar('%s: fora depois do reinício %d' % (caso, vez), [l[:200] for l in o.split('\n') if l.startswith('PACOTE')] or 'fora', '=Installed' not in o)
        x(t, 'eventos')
        if caso.startswith('bat'):
            x(t, 'semrede')
            ok, o, s = t.bat('2-desfazer.bat', 'desfazer-itens', ['fundo:widgets'], 900, nome='voltar')
            e = t.prova('voltou'); f = julga.voltou('fundo:widgets', e, s0, win, False)
            anotar('%s: Widgets de volta sem internet em %.0f s' % (caso, s), f or 'voltou', not f)
            x(t, 'comrede')
            ok, o, s = t.bat('2-desfazer.bat', 'aplicar-itens', ['fundo:widgets'], 900, nome='tirar')
            t.reiniciar(170)
            o = x(t, 'mostrar')
            anotar('%s: fora depois de tirar de novo e reiniciar' % caso, [l[:200] for l in o.split('\n') if l.startswith('PACOTE')] or 'fora', '=Installed' not in o)
        t.desligar()


def explora8():
    """Windows 11: o botao oficial Continuar (Configuracoes > Aplicativos) tira o processo CrossDeviceResume?"""
    x = lambda t, f, l=300: t.script('explora8.ps1', f, l, nome=f, mostrar=12)
    t = novo_teste('continuar')
    time.sleep(120)
    x(t, 'ver'); x(t, 'desligar')
    for vez in (1, 2):
        t.reiniciar(200)
        o = x(t, 'ver')
        anotar('desligado: processo depois do reinício %d' % vez, [l[:200] for l in o.split('\n') if l.startswith(('PROCESSO', 'VALORES'))], 'PROCESSO nenhum' in o)
    t.usuario('explorer.exe ms-settings:crossdeviceresume'); time.sleep(12); t.foto('pagina')
    x(t, 'ligar')
    t.reiniciar(200)
    o = x(t, 'ver')
    anotar('ligado de novo: processo depois de reiniciar', [l[:200] for l in o.split('\n') if l.startswith(('PROCESSO', 'VALORES'))], 'pai=' in o)
    t.desligar()


def desligar_vendo(t, limite=900, passo=30):
    """Desliga o Windows e fotografa a tela, para eu ver se a atualizacao trava no desligamento."""
    ini = time.time(); prox = 0; n = 0
    try: t.vm.ga.s.sendall(json.dumps({'execute': 'guest-shutdown', 'arguments': {'mode': 'powerdown'}}).encode() + b'\n')
    except Exception: t.vm.mon('system_powerdown')
    while t.vm.vivo() and time.time() - ini < limite:
        if time.time() - ini >= prox and n < 26:
            try: t.foto('desligando_%03ds' % (time.time() - ini)); n += 1
            except Exception as e: diz('foto: %s' % e)
            prox += passo if prox < 240 else 60
        time.sleep(0.5)
    preso = t.vm.vivo()
    s = time.time() - ini
    if preso: t.vm.matar()
    else: t.vm.p.wait()
    return s, preso


def ligar_vendo(t, limite=1500):
    t.vm = VM(t.disco, t.vars, t.pasta, [trab + '/ferr.iso'], rede='on', cpu=t.cpu)
    t.vm.ligar()
    ini = time.time(); prox = 45; n = 0
    while time.time() - ini < limite:
        try:
            t.vm.agente(20)
            return time.time() - ini
        except (TimeoutError, OSError, ConnectionError): pass
        except RuntimeError:
            diz('a máquina desligou sozinha ao ligar; ligo de novo')
            t.vm = VM(t.disco, t.vars, t.pasta, [trab + '/ferr.iso'], rede='on', cpu=t.cpu); t.vm.ligar(); time.sleep(20)
        if time.time() - ini > prox and n < 20:
            try: t.foto('ligando_%04ds' % (time.time() - ini)); n += 1
            except Exception as e: diz('foto: %s' % e)
            prox += 75
    return None


GRUPOS = {'servicos': ('servicos',), 'seguranca': ('seguranca',), 'sistema': ('sistema',), 'desempenho': ('desempenho', 'avisos', 'telemetria', 'permissoes'), 'resto': ('barra', 'conta', 'edge', 'apps'), 'todos': None}


def atualiza(caso):
    """No Windows 11, a atualizacao de dezembro travou o desligamento com a versao nova. O que trava?"""
    novos = json.load(open(raiz + '/dois7/novos.json'))
    t = preparar()
    if caso != 'controle':
        arquivo = 'v6-1-aplicar.bat' if caso == 'v6' else '1-aplicar.bat'
        ok, o, s = t.bat(arquivo, 'aplicar', nome='aplicar')
        anotar('%s aplicou em %.0f s' % (arquivo, s), ok, ok)
        if caso.startswith('sem_'):
            g = GRUPOS[caso[4:]]
            u = [x for x in novos if g is None or x.split(':')[0] in g]
            ok, o, s = t.bat('2-desfazer.bat', 'desfazer-itens', u, nome='desfazer_grupo')
            anotar('desfiz %d itens novos em %.0f s' % (len(u), s), u, ok)
        t.reiniciar(120)
        t.bat('v6-2-desfazer.bat' if caso == 'v6' else '2-desfazer.bat', 'ligar-atualizacoes', nome='ligar')
    o = t.script('atualizar.ps1', 'instalar', 5400, nome='instalar')
    anotar('instalou', [x[:120] for x in o.split('\n') if x.startswith(('INSTALOU', 'REINICIAR', 'VERSAO', 'NADA'))])
    s, preso = desligar_vendo(t)
    anotar(caso + ': desligou depois da atualização em %.0f s' % s, 'PRESO, tive que cortar' if preso else 'sozinho', not preso)
    s = ligar_vendo(t)
    anotar(caso + ': ligou', s and '%.0f s' % s, bool(s))
    if not s: return t.vm.matar()
    t.explorer(900); time.sleep(60); t.foto('ligou')
    o = t.script('explora9.ps1', 'olhar', 900, nome='olhar', mostrar=30)
    anotar('versão depois', [x for x in o.split('\n') if x.startswith('VERSAO')])
    s, preso = desligar_vendo(t, 600)
    anotar(caso + ': desligou de novo em %.0f s' % s, 'PRESO' if preso else 'sozinho', not preso)


def copilot():
    """Um Windows 11 com o programa Copilot instalado, como nos PCs de verdade."""
    t = preparar()
    x = lambda f, l=1200: t.script('explora5.ps1', f, l, nome=f, mostrar=6)
    x('instalar'); time.sleep(45)
    s0 = t.prova('original')
    anotar('programa Copilot instalado antes', s0['especiais'].get('copilot'), bool(s0['especiais'].get('copilot')))
    ok, o, s = t.bat('1-aplicar.bat', 'aplicar', nome='aplicar')
    ruins = [l.strip() for l in o.split('\n') if 'CONSEGUI' in l or 'inesperado' in l]
    anotar('1-aplicar.bat levou %.0f s' % s, ruins or 'nenhuma falha relatada', ok and not ruins)
    for vez in (1, 2):
        t.reiniciar(150)
        e = t.prova('reiniciado_%d' % vez)
        uids = [u for u, a, b in lista_do_programa(t)]
        tudo_desligado(t, e, uids, 'depois do reinício %d' % vez)
    t.bat('2-desfazer.bat', 'ligar-atualizacoes', nome='ligar')
    x('pacote')
    p = t.prova('pacote_instalado')['pacotes'].get('Microsoft.Copilot')
    anotar('instalei o aplicativo Copilot da Loja, como uma atualização do Windows faz', p, bool(p))
    ok, o, s = t.bat('2-desfazer.bat', 'travar-atualizacoes', nome='travar')
    v = [l.strip() for l in o.split('\n') if 'Voltaram:' in l]
    anotar('TRAVAR ATUALIZAÇÕES mostrou o que voltou', v, any('Copilot' in l for l in v))
    ok, o, s = t.bat('2-desfazer.bat', 'aplicar-itens', ['apps:copilot'], 1800, nome='tirar_o_que_voltou')
    f = julga.desligado('apps:copilot', t.prova('tirou_o_que_voltou'), win, VERSAO, False)
    anotar('e tirou de novo', f or 'fora', not f)
    for uid in ('apps:copilot', 'apps:office', 'apps:teams', 'apps:outlook', 'apps:celular', 'fundo:widgets'):
        ok, o, s = t.bat('2-desfazer.bat', 'desfazer-itens', [uid], 1800, nome='desfazer_' + uid.replace(':', '_'))
        e = t.prova('voltou_' + uid.replace(':', '_'))
        f = julga.voltou(uid, e, s0, win, False)
        anotar('voltar %s em %.0f s' % (uid, s), f or 'voltou', not f)
        ok, o, s = t.bat('2-desfazer.bat', 'aplicar-itens', [uid], 1800, nome='aplicar_' + uid.replace(':', '_'))
        time.sleep(90)
        e = t.prova('tirou_' + uid.replace(':', '_'))
        f = julga.desligado(uid, e, win, VERSAO, False)
        anotar('tirar %s de novo em %.0f s, 90 s depois' % (uid, s), f or 'fora', not f)
    t.reiniciar(150)
    e = t.prova('fim'); tudo_desligado(t, e, uids, 'no fim')
    ok, o, s = t.bat('2-desfazer.bat', 'desfazer-tudo', None, 5400, nome='desfazer_tudo')
    anotar('desfazer tudo em %.0f s' % s, [l.strip() for l in o.split('\n') if 'CONSEGUI' in l or 'não volta por aqui' in l] or 'sem falhas')
    t.reiniciar(150)
    comparar_com_o_original(t, s0, t.prova('desfeito'), uids)
    relatorios(t)
    t.desligar()


PARTES = {'a': ('desempenho', 'fundo', 'inicio', 'propaganda'), 'b': ('avisos', 'telemetria', 'permissoes', 'servicos'), 'c': ('apps', 'edge', 'conta', 'barra'), 'd': ('sistema', 'seguranca')}
FASES = {'explora': (explora, ['dois7/explora.ps1', 'arranque/testes/alvos.ps1', 'testes/quadros_d3d11.cs'])}
FASES['janela'] = (janela, ARQ)
FASES['copilot'] = (copilot, ARQ + ['dois7/explora5.ps1'])
FASES['explora3'] = (explora3, ['dois7/explora2.ps1', 'dois7/explora3.ps1', 'arranque/testes/alvos.ps1'])
FASES['office'] = (office, ['dois7/explora2.ps1', 'testes/atualizar.ps1'])
FASES['explora4'] = (explora4, ['dois7/explora2.ps1', 'tratamentos/1-aplicar.bat', 'tratamentos/2-desfazer.bat'])
for _n, _c in (('a', ('bat1', 'bat2')), ('b', ('bat3', 'bat4')), ('c', ('bat5', 'bat6'))): FASES['explora7' + _n] = ((lambda c: lambda: explora7(c))(_c), ARQ)
FASES['explora8'] = (explora8, ['dois7/explora8.ps1'])
for _c in ('controle', 'v6', 'v7') + tuple('sem_' + g for g in GRUPOS): FASES['atualiza_' + _c] = ((lambda c: lambda: atualiza(c))(_c), ARQ + ['testes/atualizar.ps1', 'dois7/explora9.ps1', 'dois7/novos.json', 'tratamentos/antigos/v6-1-aplicar.bat', 'tratamentos/antigos/v6-2-desfazer.bat'])
FASES['explora6'] = (explora6, ['dois7/explora2.ps1', 'tratamentos/1-aplicar.bat', 'tratamentos/2-desfazer.bat'])
FASES['explora5'] = (explora5, ['dois7/explora2.ps1', 'dois7/explora5.ps1'])
FASES['explora2'] = (explora2, ['dois7/explora2.ps1'])
FASES['caminho'] = (caminho, ARQ + ['tratamentos/antigos/1-otimizar-tudo.bat', 'tratamentos/antigos/v6-1-aplicar.bat', 'tratamentos/antigos/v6-2-desfazer.bat'])
FASES['atualizacao_b'] = FASES['atualizacao'] = (atualizacao, ARQ + ['testes/atualizar.ps1', 'dois7/loja.ps1', 'dois7/explora2.ps1'])
for _p, _de in PARTES.items(): FASES['itens_' + _p] = ((lambda p, de: lambda: itens(p, de))(_p, _de), ARQ)
if __name__ == '__main__':
    R['host'] = subprocess.run("lscpu | sed -n 's/^Model name: *//p'", shell=True, capture_output=True, text=True).stdout.strip()
    f, arqs = FASES[fase]
    ferramentas(arqs)
    try: f()
    except Exception as e:
        anotar('erro no teste', '%s: %s' % (type(e).__name__, str(e)[:900]), False)
        traceback.print_exc()
    R['fim'] = time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime())
    salvar()
    diz('FALHAS: %d' % len(R['falhas']))
