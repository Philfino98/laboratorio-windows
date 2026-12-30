import base64
import json
import os
import re
import subprocess
import sys
import time
import traceback

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lab import VM, copiar, derivar

win, base, trab, saida, fases = sys.argv[1:6]
raiz = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.makedirs(saida, exist_ok=True)
os.makedirs(trab, exist_ok=True)
t0 = time.time()
R = {'win': win, 'inicio': time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime()), 'passos': [], 'falhas': []}
EXE = r'C:\Program Files\Arranque\Arranque.exe'
conta = [0]


def diz(t):
    print('[%6.0fs] %s' % (time.time() - t0, t), flush=True)


def salvar():
    json.dump(R, open(saida + '/resultado.json', 'w'), indent=1, ensure_ascii=False)


def anotar(nome, valor, certo=None):
    R['passos'].append([nome, valor, certo])
    if certo is False: R['falhas'].append([nome, valor])
    diz('%s %s: %s' % ({True: 'OK   ', False: 'FALHA', None: '     '}[certo], nome, str(valor)[:700]))
    salvar()


class Teste:
    def __init__(self, nome, origem=None):
        self.nome = nome
        self.disco, self.vars, self.pasta = '%s/%s.qcow2' % (trab, nome), '%s/%s.fd' % (trab, nome), '%s/%s' % (trab, nome)
        derivar(origem.disco if origem else base + '/base.qcow2', self.disco)
        copiar(origem.vars if origem else base + '/vars.fd', self.vars)
        self.cpu = None
        self.vm = None

    def ligar(self, limite=420):
        for vez in range(4):
            self.vm = VM(self.disco, self.vars, self.pasta, [trab + '/ferr.iso'], rede='on', cpu=self.cpu)
            self.vm.ligar()
            try:
                self.vm.agente(limite)
                return self.vm
            except TimeoutError:
                diz('%s: parou antes de entrar no Windows; ligando de novo' % self.nome)
                self.vm.matar()
                if 'AMD' in R['host']: self.cpu = 'EPYC-Milan'
        raise TimeoutError('a máquina não passou da inicialização')

    def desligar(self):
        s, forcado = self.vm.desligar(600)
        diz('desligou em %.0f s%s' % (s, ' (forçado)' if forcado else ''))

    def ps(self, codigo, limite=120):
        c, o, e = self.vm.ps(codigo, limite)
        if e.strip(): diz('   stderr: ' + e.strip()[:400])
        return o.strip()

    def explorer(self, limite=240):
        fim = time.time() + limite
        while time.time() < fim:
            try:
                o = self.vm.ps("@(Get-Process explorer -ErrorAction SilentlyContinue).Count", 60)[1].strip()
                if o and int(o) > 0: return True
            except (TimeoutError, ConnectionError, OSError, ValueError):
                try: self.vm.agente(120)
                except Exception: pass
            time.sleep(2)
        return False

    def usuario(self, comando, marca=None, limite=120, elevado=False):
        cod = ("$m='%s'; if($m){Remove-Item $m -Force -ErrorAction SilentlyContinue}; schtasks /delete /tn LAB_T /f 2>$null | Out-Null; "
               "schtasks /create /tn LAB_T /tr '%s' /sc once /st 00:00 /sd 01/01/2030 /ru lab /it /rl %s /f | Out-Null; schtasks /run /tn LAB_T") % (marca or '', comando.replace("'", "''"), 'highest' if elevado else 'limited')
        o = self.ps(cod, 90)
        if 'SUCCESS' not in o: diz('   tarefa: ' + o[:300])
        if not marca: return True
        fim = time.time() + limite
        while time.time() < fim:
            time.sleep(1.5)
            if 'True' in self.vm.ps("Test-Path '%s'" % marca, 60)[1]:
                time.sleep(0.5)
                return True
        return False

    def foto(self, nome):
        conta[0] += 1
        self.vm.foto('f')
        subprocess.run(['convert', self.pasta + '/f.png', '-quality', '82', '%s/%02d_%s_%s.jpg' % (saida, conta[0], self.nome, nome)])

    def alvos(self, processos='Arranque'):
        if not self.usuario('powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File C:\\trat\\alvos.ps1 C:\\lab\\alvos.json %s' % processos, 'C:\\lab\\alvos.json', 90, True): return []
        try:
            x = json.loads(self.vm.ler('C:\\lab\\alvos.json').decode('utf-8-sig', 'replace'))
            return x if isinstance(x, list) else [x]
        except Exception as e:
            diz('   alvos: %s' % e)
            return []

    def achar(self, padrao, l=None, depois=None):
        l = self.alvos() if l is None else l
        n = 0
        if depois:
            n = next((i for i, a in enumerate(l) if re.search(depois, a.get('nome') or '')), 0)
        for a in l[n:]:
            if re.search(padrao, a.get('nome') or '') and a['w'] > 0 and a['h'] > 0 and not a.get('fora'): return a

    def clicar(self, padrao, espera=1.5, l=None, depois=None):
        a = self.achar(padrao, l, depois)
        if not a:
            anotar('clicar em ' + padrao, 'não achei', False)
            return False
        self.vm.clicar(a['x'] + a['w'] / 2, a['y'] + a['h'] / 2)
        time.sleep(espera)
        return True

    def cartao(self, nome, texto=None, espera=1.2, passo=0, l=None):
        l = self.alvos() if l is None else l
        i = next((k for k, a in enumerate(l) if a['nome'] == nome), None)
        a = None
        if i is not None:
            if texto is None: a = l[i + passo] if 0 <= i + passo < len(l) else None
            else: a = next((x for x in l[i + 1:i + 32] if x['nome'] == texto), None)
        if not a or a['w'] <= 0:
            anotar('clicar em %s de %s' % (texto or passo, nome), 'não achei', False)
            return False
        self.vm.clicar(a['x'] + a['w'] / 2, a['y'] + a['h'] / 2)
        time.sleep(espera)
        return True

    def abrir(self, comando):
        self.vm.gravar('C:\\lab\\abrir.cmd', '@start "" %s\r\n' % comando)
        self.usuario('C:\\lab\\abrir.cmd')

    def erros(self):
        return self.ps("Get-WinEvent -FilterHashtable @{LogName='Application';Level=1,2;StartTime=(Get-Date).AddMinutes(-20)} -MaxEvents 6 -ErrorAction SilentlyContinue | Where-Object { $_.Message -match 'rranque' } | ForEach-Object { $_.Message.Substring(0,[math]::Min(1500,$_.Message.Length)) }")

    def aguardar(self, padrao, limite=60, processos='Arranque'):
        fim = time.time() + limite
        while time.time() < fim:
            l = self.alvos(processos)
            a = self.achar(padrao, l)
            if a: return l
            time.sleep(1)
        return None

    def escrever(self, texto):
        mapa = {' ': 'spc', '.': 'dot', '-': 'minus', '/': 'slash', ':': ('shift', 'semicolon')}
        for c in texto:
            k = mapa.get(c, c.lower())
            if isinstance(k, tuple): self.vm.tecla_junto(list(k))
            elif c.isupper(): self.vm.tecla_junto(['shift', k])
            else: self.vm.tecla(k)
            time.sleep(0.06)

    def sonda(self):
        if not self.usuario('C:\\trat\\bin\\sonda.exe C:\\lab\\sonda.json', 'C:\\lab\\sonda.json', 60, True): return {'janelas': [], 'arranque': []}
        return json.loads(self.vm.ler('C:\\lab\\sonda.json').decode('utf-8-sig', 'replace'))

    def lista(self):
        return self.ps("if(Test-Path C:\\ProgramData\\Arranque\\programas.xml){Get-Content C:\\ProgramData\\Arranque\\programas.xml -Raw -Encoding UTF8}else{'sem lista'}")

    def diario(self, nome):
        o = self.ps("Get-Content C:\\ProgramData\\Arranque\\registro.txt -Raw -Encoding UTF8")
        open('%s/%s_registro.txt' % (saida, nome), 'w').write(o)
        p = self.ps("Get-Content C:\\lab\\programas.log -Raw -Encoding UTF8")
        open('%s/%s_programas.txt' % (saida, nome), 'w').write(p)
        return o, p

    def tarefas(self):
        return self.ps("Get-ScheduledTask -TaskPath '\\Arranque\\' -ErrorAction SilentlyContinue | ForEach-Object { \"$($_.TaskName) $($_.State) $($_.Principal.GroupId) $($_.Principal.RunLevel) prioridade $($_.Settings.Priority) ligada $($_.Settings.Enabled)\" }")


def defender(t):
    o = t.ps("Get-MpThreatDetection -ErrorAction SilentlyContinue | ForEach-Object { \"$($_.InitialDetectionTime) $($_.ProcessName) $($_.Resources -join ',')\" }; Get-MpThreat -ErrorAction SilentlyContinue | ForEach-Object { $_.ThreatName }; Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-Windows Defender/Operational';Id=1006,1007,1015,1116,1117,1121,1123} -MaxEvents 8 -ErrorAction SilentlyContinue | ForEach-Object { \"$($_.Id) $($_.Message.Substring(0,[math]::Min(400,$_.Message.Length)))\" }")
    anotar('Defender não acusou nada', o, o == '')


def programa(id, nome, caminho, parametros='', admin='nao', abrir='inicio', tela='janela', tipo='arquivo', pasta='', atalho=''):
    e = lambda s: s.replace('&', '&amp;').replace('"', '&quot;').replace('<', '&lt;')
    return '<programa id="%s" nome="%s" tipo="%s" caminho="%s" parametros="%s" pasta="%s" admin="%s" abrir="%s" tela="%s" atalho="%s" />' % tuple(e(x) for x in (id, nome, tipo, caminho, parametros, pasta, admin, abrir, tela, atalho))


def gravar_lista(t, itens):
    t.vm.gravar('C:\\ProgramData\\Arranque\\programas.xml', '\ufeff<?xml version="1.0" encoding="utf-8"?>\n<arranque versao="1">\n' + '\n'.join(itens) + '\n</arranque>')


def janela_de(s, titulo=None, exe=None):
    for j in s['janelas']:
        if titulo and not re.search(titulo, j['titulo']): continue
        if exe and not j['exe'].lower().endswith(exe.lower()): continue
        if j['classe'] in ('IME', 'MSCTFIME UI', 'tooltips_class32') or (not titulo and not j['visivel'] and j['area'][2] - j['area'][0] < 50): continue
        yield j


def cobre(j):
    return all(abs(a - b) <= 2 for a, b in zip(j['area'], j['tela'])) and not j['moldura']


def conferir(s, nome, modo, admin, titulo=None, exe=None):
    l = list(janela_de(s, titulo, exe))
    vis = [j for j in l if j['visivel'] and not j['camuflada']]
    if modo == 'fundo':
        anotar('%s em segundo plano' % nome, [[j['titulo'], j['visivel']] for j in l], bool(l) and not vis)
    elif not vis:
        anotar('%s na tela' % nome, 'sem janela visível: %s' % [[j['titulo'], j['classe'], j['visivel'], j['camuflada']] for j in l][:6], False)
        return
    else:
        j = vis[0]
        certo = {'cheia': j['maximizada'] == 1, 'full': cobre(j), 'janela': not j['maximizada'] and not cobre(j), 'qualquer': True}[modo]
        anotar('%s: tela %s' % (nome, modo), {k: j[k] for k in ('titulo', 'classe', 'maximizada', 'moldura', 'area', 'tela', 'trabalho', 'frente')}, certo)
    if admin is not None and l:
        j = (vis or l)[0]
        anotar('%s: administrador %s' % (nome, 'sim' if admin else 'não'), {'elevado': j['elevado'], 'exe': j['exe'], 'prioridade': j['prioridade']}, j['elevado'] == (1 if admin else 0))


def ferramentas():
    p = trab + '/ferr'
    os.makedirs(p + '/bin', exist_ok=True)
    sh = lambda c: subprocess.run(c, shell=True, check=True)
    t = raiz + '/arranque/testes'
    sh('mcs -langversion:5 -target:winexe -platform:x64 -r:System.Windows.Forms.dll -r:System.Drawing.dll -out:%s/bin/erp.exe %s/erp.cs' % (p, t))
    sh('mcs -langversion:5 -target:exe -platform:x64 -out:%s/bin/sonda.exe %s/sonda.cs' % (p, t))
    sh('cp %s/alvos.ps1 %s/' % (t, p))
    sh('cp %s/arranque/Arranque.exe %s/bin/' % (raiz, p))
    sh('cp -r %s/arranque/codigo %s/codigo' % (raiz, p))
    sh('curl -sSfL --retry 4 -o %s/bin/7z.msi https://github.com/ip7z/7zip/releases/download/25.01/7z2501-x64.msi' % p)
    sh('curl -sSfL --retry 4 -o /tmp/npp.zip https://github.com/notepad-plus-plus/notepad-plus-plus/releases/download/v8.8.8/npp.8.8.8.portable.x64.zip && mkdir -p %s/npp && cd %s/npp && unzip -q /tmp/npp.zip' % (p, p))
    sh('cd %s && rm -f ../ferrz/f.zip && mkdir -p ../ferrz && zip -q -r -1 ../ferrz/f.zip .' % p)
    sh('xorriso -as mkisofs -quiet -J -R -iso-level 3 -V FERR -o %s/ferr.iso %s/ferrz' % (trab, trab))


def preparar():
    t = Teste('preparo')
    t.ligar()
    t.explorer()
    time.sleep(20)
    o = t.ps("$d=(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=5'|Where-Object VolumeName -like 'FERR*'|Select-Object -First 1).DeviceID; New-Item -ItemType Directory -Force C:\\lab|Out-Null; icacls C:\\lab /grant 'Everyone:(OI)(CI)F' | Out-Null; "
             "Add-Type -AssemblyName System.IO.Compression.FileSystem; [IO.Compression.ZipFile]::ExtractToDirectory(\"$d\\f.zip\",'C:\\trat'); (Get-ChildItem C:\\trat -Recurse -File).Count; "
             "$p=Start-Process msiexec.exe '/i C:\\trat\\bin\\7z.msi /qn /norestart' -PassThru -Wait; \"msi $($p.ExitCode)\"; "
             "New-Item -ItemType Directory -Force 'C:\\Program Files\\ERP Teste','C:\\Portateis' | Out-Null; Copy-Item C:\\trat\\bin\\erp.exe 'C:\\Program Files\\ERP Teste\\erp.exe'; Move-Item C:\\trat\\npp C:\\Portateis\\npp; "
             "New-Item -ItemType Directory -Force C:\\compartilhada\\erp | Out-Null; Copy-Item C:\\trat\\bin\\erp.exe C:\\compartilhada\\erp\\erp.exe; New-SmbShare -Name sistemas -Path C:\\compartilhada -FullAccess Everyone | Out-Null; "
             "'relatorio de teste' | Set-Content C:\\lab\\planilha.txt; '@echo off','title Lote de teste','echo rodando > C:\\lab\\lote.ok','ping -n 900 127.0.0.1 > nul' | Set-Content C:\\lab\\lote.bat -Encoding ASCII; "
             "New-Item -Path 'HKLM:\\SOFTWARE\\Policies\\Microsoft\\Edge' -Force | Set-ItemProperty -Name HideFirstRunExperience -Value 1; 'versao ' + [Environment]::OSVersion.Version; (Get-ItemProperty 'HKLM:\\SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\Policies\\System' | Select-Object EnableLUA,ConsentPromptBehaviorAdmin,PromptOnSecureDesktop,TypeOfAdminApprovalMode | Format-List | Out-String).Trim(); (Get-Culture).Name", 600)
    anotar('preparo', o)
    o = t.ps("Get-MpComputerStatus | Select-Object RealTimeProtectionEnabled,AntivirusSignatureVersion | Format-List | Out-String")
    anotar('defender', o.strip())
    t.desligar()
    return t


def interface(t):
    t.ligar()
    t.explorer()
    time.sleep(25)
    vm = t.vm
    t.usuario('explorer.exe C:\\trat\\bin\\Arranque.exe')
    l = t.aguardar('^Instalar$', 60)
    t.foto('instalar')
    if not anotar_se('janela de instalar', l): return False
    t.clicar('^Instalar$', 4, l)
    t.foto('pergunta_do_windows')
    vm.tecla_junto(['alt', 'y'])
    l = t.aguardar('Adicionar programa', 90)
    time.sleep(1)
    t.foto('janela_vazia')
    if not anotar_se('janela principal depois de instalar', l): return False
    R['alvos_vazia'] = l
    anotar('tarefas criadas', t.tarefas(), 'Iniciar' in t.tarefas())
    anotar('pastas', t.ps("(Get-Acl C:\\ProgramData\\Arranque).Access | ForEach-Object { \"$($_.IdentityReference) $($_.FileSystemRights)\" }; (Get-Acl C:\\ProgramData\\Arranque).Owner; Get-ItemProperty 'HKLM:\\SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\Arranque' | Select-Object DisplayName,DisplayVersion,UninstallString | Format-List | Out-String"))
    t.clicar('^Adicionar programa$', 1.5, l)
    l = t.aguardar('Escolha o programa', 60)
    time.sleep(6)
    t.foto('adicionar')
    t.escrever('7-zip')
    time.sleep(2)
    t.foto('adicionar_busca')
    vm.tecla('ret')
    time.sleep(3)
    t.foto('com_um')
    t.cartao('7-Zip File Manager', 'Administrador')
    t.cartao('7-Zip File Manager', 'Tela cheia')
    t.cartao('7-Zip File Manager', 'Prioridade máxima')
    t.foto('com_um_mudado')
    anotar('erros do programa no Windows', t.erros(), t.erros() == '')
    x = t.lista()
    anotar('escolhas pela janela', x, all(k in x for k in ('7zFM.exe', 'admin="sim"', 'abrir="maxima"', 'tela="cheia"')))
    t.clicar('^Adicionar site$', 2)
    t.foto('site')
    t.escrever('example.com')
    time.sleep(1)
    t.foto('site_escrito')
    vm.tecla('ret')
    time.sleep(3)
    t.foto('com_dois')
    x = t.lista()
    anotar('site na lista', x, 'https://example.com/' in x and 'msedge.exe' in x)
    t.cartao('7-Zip File Manager', 'Abrir agora', 8)
    s = t.sonda()
    conferir(s, '7-Zip aberto pela janela', 'cheia', True, exe='7zFM.exe')
    t.foto('abriu_o_primeiro')
    vm.tecla_junto(['alt', 'f4'])
    time.sleep(2)
    t.cartao('example.com', 'Manual', 1.5)
    t.cartao('example.com', 'Criar atalho na área de trabalho', 3)
    t.foto('atalho_criado')
    x = t.ps("Get-ChildItem C:\\Users\\Public\\Desktop -Filter *.lnk | ForEach-Object Name")
    anotar('atalho', x, 'example.com.lnk' in x)
    return True


def ligada(t):
    a = re.search(r'Iniciar .*ligada (True|False)', t.tarefas())
    return a.group(1) == 'True' if a else None


def anotar_se(nome, l):
    anotar(nome, 'apareceu' if l else 'não apareceu', bool(l))
    return bool(l)


def lista_grande():
    return [
        programa('p0000001', 'ERP', r'C:\Program Files\ERP Teste\erp.exe', '/login ERP', 'sim', 'maxima', 'full'),
        programa('p0000002', 'Portatil', r'C:\Portateis\npp\notepad++.exe', '', 'nao', 'inicio', 'cheia'),
        programa('p0000003', '7-Zip', r'C:\Program Files\7-Zip\7zFM.exe', '', 'sim', 'inicio', 'janela'),
        programa('p0000004', 'Site', r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe', '--new-window "https://example.com/"', 'nao', 'inicio', 'full'),
        programa('p0000005', 'Fundo', r'C:\Program Files\ERP Teste\erp.exe', 'Fundo', 'nao', 'inicio', 'fundo'),
        programa('p0000006', 'Documento', r'C:\lab\planilha.txt', '', 'nao', 'inicio', 'cheia'),
        programa('p0000007', 'Calculadora', 'Microsoft.WindowsCalculator_8wekyb3d8bbwe!App', '', 'nao', 'inicio', 'janela', 'loja'),
        programa('p0000008', 'Manual', r'C:\Program Files\ERP Teste\erp.exe', 'Manual', 'sim', 'manual', 'janela', atalho=r'C:\Users\Public\Desktop\Manual.lnk'),
        programa('p0000009', 'Antigo', r'C:\Program Files\ERP Teste\erp.exe', '/dono Antigo', 'nao', 'inicio', 'cheia'),
        programa('p0000010', 'Fixa', r'C:\Program Files\ERP Teste\erp.exe', '/fixa Fixa', 'nao', 'inicio', 'full'),
        programa('p0000011', 'Lote', r'C:\lab\lote.bat', '', 'nao', 'inicio', 'fundo'),
        programa('p0000012', 'Atrasado', r'C:\lab\tarde\erp.exe', 'Atrasado', 'nao', 'inicio', 'janela'),
        programa('p0000013', 'Rede', r'Z:\erp\erp.exe', 'Rede', 'sim', 'inicio', 'janela'),
        programa('p0000017', 'Script', r'Y:\erp\erp.exe', 'Script', 'nao', 'inicio', 'janela'),
        programa('p0000014', 'Livre', r'C:\Program Files\ERP Teste\erp.exe', '/login /livre Livre', 'nao', 'inicio', 'full'),
        programa('p0000015', 'Junto', r'C:\Program Files\ERP Teste\erp.exe', '/junto Junto', 'nao', 'inicio', 'cheia'),
        programa('p0000016', 'Filha', r'C:\Program Files\ERP Teste\erp.exe', '/filha Filha', 'nao', 'inicio', 'full'),
    ]


def arranque(t):
    vm = t.vm
    t.ps("Stop-Process -Name Arranque -Force -ErrorAction SilentlyContinue; Remove-Item C:\\ProgramData\\Arranque\\registro.txt,C:\\lab\\programas.log,C:\\lab\\tarde,C:\\lab\\lote.ok -Recurse -Force -ErrorAction SilentlyContinue")
    gravar_lista(t, lista_grande())
    t.vm.gravar('C:\\lab\\mapear.cmd', '@net use Z: \\\\localhost\\sistemas /persistent:yes > C:\\lab\\mapear.log 2>&1\r\n@reg add HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\Run /v mapa /d "cmd /c net use Y: \\\\localhost\\sistemas /persistent:no" /f >> C:\\lab\\mapear.log 2>&1\r\n@echo ok > C:\\lab\\mapear.ok\r\n')
    t.usuario('C:\\lab\\mapear.cmd', 'C:\\lab\\mapear.ok', 60)
    anotar('unidade de rede', t.ps("Get-Content C:\\lab\\mapear.log"))
    c, o, e = vm.rodar(EXE, ['/instalar', '/silencioso'], 120)
    anotar('reinstalar por cima com a lista cheia', [c, o, e], c == 0)
    time.sleep(5)
    anotar('tarefa de arranque ligada', t.tarefas(), ligada(t))
    anotar('atalho refeito', t.ps("Test-Path C:\\Users\\Public\\Desktop\\Manual.lnk"), 'True' in t.ps("Test-Path C:\\Users\\Public\\Desktop\\Manual.lnk"))
    t.desligar()
    t.ligar()
    t.vm.mover(1000, 560)
    for i in range(14):
        t.foto('entrada_%02d' % i)
        time.sleep(2.5)
    t.explorer()
    time.sleep(35)
    t.ps("New-Item -ItemType Directory -Force C:\\lab\\tarde | Out-Null; Copy-Item C:\\trat\\bin\\erp.exe C:\\lab\\tarde\\erp.exe")
    time.sleep(45)
    t.foto('tudo_aberto')
    s = t.sonda()
    R['sonda_arranque'] = s
    d, p = t.diario('arranque')
    anotar('registro', d[-6000:])
    anotar('programas de teste', p)
    anotar('Arranque na memória', s['arranque'], len(s['arranque']) == 1 and s['arranque'][0]['elevado'] == 1)
    conferir(s, 'ERP', 'full', True, titulo='^Janela de ERP')
    conferir(s, 'Portátil', 'cheia', False, exe='notepad++.exe')
    conferir(s, '7-Zip', 'janela', True, exe='7zFM.exe')
    conferir(s, 'Site', 'full', False, titulo='Example Domain|example')
    conferir(s, 'Fundo', 'fundo', False, titulo='^Janela de Fundo')
    conferir(s, 'Documento', 'cheia', False, titulo='planilha')
    conferir(s, 'Calculadora', 'janela', None, titulo='^Calculator')
    conferir(s, 'Antigo', 'cheia', False, titulo='^Janela de Antigo')
    conferir(s, 'Fixa', 'janela', False, titulo='^Janela de Fixa')
    conferir(s, 'Lote', 'fundo', False, titulo='Lote de teste')
    conferir(s, 'Atrasado', 'janela', False, titulo='^Janela de Atrasado')
    conferir(s, 'Rede', 'janela', True, titulo='^Janela de Rede')
    conferir(s, 'Unidade criada por script ao entrar', 'janela', False, titulo='^Janela de Script')
    conferir(s, 'Livre, depois do login', 'full', False, titulo='^Janela de Livre')
    conferir(s, 'Junto, depois da tela de carregar', 'cheia', False, titulo='^Janela de Junto')
    conferir(s, 'Filha', 'full', False, titulo='^Janela de Filha')
    conferir(s, 'Relatório da Filha fica livre', 'janela', False, titulo='^Relatorio de Filha')
    anotar('F11 no navegador', re.findall(r'Site: (.*(?:F11|tela).*)', d), len(re.findall(r'Site: F11', d)) == 1 and 'Site: tela inteira' in d)
    anotar('manual não abriu sozinho', 'Manual' in p, not re.search(r'\tManual\t', p))
    ordem_z = [j['titulo'] for j in s['janelas'] if j['visivel'] and re.search('^Janela de|7-Zip|Notepad|Example|Calculator', j['titulo'])]
    anotar('ordem das janelas, da frente para trás', ordem_z)
    ordem = re.findall(r'\t(\w+)\tcomecou\t', p)
    anotar('ordem em que os programas de teste começaram', ordem, ordem[:1] == ['ERP'])
    anotar('prioridade do ERP ao começar', re.findall(r'ERP\tcomecou.*', p), bool(re.search(r'ERP\tcomecou.*prioridade=High', p)))
    anotar('erros do programa no Windows', t.erros(), t.erros() == '')
    anotar('janelas pretas', [j for j in s['janelas'] if re.search('conhost|cmd.exe', j['exe'])][:6])
    defender(t)
    anotar('lote rodou', t.ps("Test-Path C:\\lab\\lote.ok"), 'True' in t.ps("Test-Path C:\\lab\\lote.ok"))


def bandeja(t):
    vm = t.vm
    vm.ps("Get-Process erp,7zFM,msedge,CalculatorApp,Calculator,notepad,Notepad -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -notlike '*Fundo*' -and $_.MainWindowTitle -ne '' } | Stop-Process -Force", 60)
    time.sleep(4)
    t.abrir('C:\\Users\\Public\\Desktop\\Manual.lnk')
    time.sleep(9)
    t.foto('atalho_abriu')
    s = t.sonda()
    conferir(s, 'Manual pelo atalho, sem pergunta', 'janela', True, titulo='^Janela de Manual')
    t.abrir('"%s"' % EXE)
    l = t.aguardar('Desfazer tudo', 60)
    time.sleep(1.5)
    t.foto('janela_cheia')
    anotar_se('janela pelo menu Iniciar, sem pergunta', l)
    R['alvos_cheia'] = l
    l = t.alvos('explorer')
    chevron = t.achar('(?i)hidden icons|Notification Chevron', l)

    def setinha():
        if chevron and t.achar('^(Fundo|Arranque)$', t.alvos('explorer')): return
        vm.tecla('esc')
        time.sleep(0.6)
        if chevron: vm.clicar(chevron['x'] + chevron['w'] / 2, chevron['y'] + chevron['h'] / 2)
        else:
            vm.tecla_junto(['meta_l', 'b'])
            time.sleep(0.8)
            vm.tecla('ret')
        time.sleep(1.6)

    def icone(padrao, k, botao):
        a = casas.get(padrao)
        if not a: return False
        vm.clicar(a['x'] + a['w'] / 2, a['y'] + a['h'] / 2, botao=botao)
        time.sleep(3)
        return True

    setinha()
    t.foto('setinha')
    l = t.alvos('explorer')
    R['alvos_setinha'] = [a for a in l if a['nome'] and a['tipo'] in ('Button', 'ListItem', 'Pane')][:80]
    grade = t.achar('^Overflow Notification Area', l)
    casas = {}
    if grade:
        for k, n in ((3, 'Arranque'), (4, 'Fundo'), (5, 'Lote')): casas[n] = {'x': grade['x'] + 40 * (k % 3), 'y': grade['y'] + 40 * (k // 3), 'w': 40, 'h': 40}
        anotar('ícones na setinha, pela foto', [grade['x'], grade['y'], grade['w'], grade['h']])
    else:
        for n in ('Arranque', 'Fundo', 'Lote'):
            a = t.achar('^%s$' % n, l)
            if a: casas[n] = a
        anotar('ícones na setinha', list(casas), 'Fundo' in casas and 'Arranque' in casas)
    setinha()
    if not icone('Fundo', 4, 'left'): pass
    t.foto('fundo_mostrado')
    conferir(t.sonda(), 'Fundo depois de clicar no ícone', 'janela', False, titulo='^Janela de Fundo')
    setinha()
    icone('Fundo', 4, 'left')
    t.foto('fundo_escondido')
    conferir(t.sonda(), 'Fundo depois do segundo clique', 'fundo', False, titulo='^Janela de Fundo')
    setinha()
    icone('Arranque', 3, 'right')
    t.foto('menu_do_arranque')
    anotar('menu do Arranque na setinha', 'ver a foto')
    vm.tecla('esc')


def desfazer(t):
    vm = t.vm
    t.abrir('"%s"' % EXE)
    t.aguardar('Desfazer tudo', 60)
    for nome in ('ERP', 'Portatil'): t.cartao(nome, None, 0.8, -2)
    t.foto('dois_marcados')
    t.clicar(r'^Desfazer selecionados \(2\)', 3)
    t.foto('dois_desfeitos')
    x = t.lista()
    anotar('desfazer selecionados', re.findall(r'nome="([^"]*)"', x), 'nome="ERP"' not in x and 'nome="Portatil"' not in x and 'nome="7-Zip"' in x)
    t.clicar('^Voltar atrás$', 3)
    t.foto('voltou_atras')
    x = t.lista()
    anotar('voltar atrás', re.findall(r'nome="([^"]*)"', x), 'nome="ERP"' in x and 'nome="Portatil"' in x)
    t.clicar('^Desfazer tudo$', 2)
    t.foto('pergunta_desfazer_tudo')
    vm.tecla('ret')
    time.sleep(4)
    t.foto('tudo_desfeito')
    x = t.lista()
    anotar('desfazer tudo', x, '<programa ' not in x)
    anotar('tarefa de arranque desligada', t.tarefas(), ligada(t) is False)
    anotar('atalho apagado', t.ps("Test-Path C:\\Users\\Public\\Desktop\\Manual.lnk"), 'False' in t.ps("Test-Path C:\\Users\\Public\\Desktop\\Manual.lnk"))
    t.desligar()
    t.ligar()
    t.explorer()
    time.sleep(60)
    s = t.sonda()
    t.foto('depois_de_desfazer')
    anotar('nada abre depois de desfazer tudo', [j['titulo'] for j in s['janelas'] if j['visivel'] and re.search('Janela de|Example|7-Zip|Notepad|planilha', j['titulo'])], not any(j['visivel'] and re.search('Janela de|Example|7-Zip|Notepad|planilha', j['titulo']) for j in s['janelas']))


def desinstalar(t):
    vm = t.vm
    gravar_lista(t, [programa('p0000001', 'ERP', r'C:\Program Files\ERP Teste\erp.exe', 'ERP', 'sim', 'maxima', 'full', atalho=r'C:\Users\Public\Desktop\ERP.lnk'), programa('p0000002', 'Portatil', r'C:\Portateis\npp\notepad++.exe', '', 'nao', 'inicio', 'cheia')])
    c, o, e = vm.rodar(EXE, ['/instalar', '/silencioso'], 120)
    time.sleep(4)
    t.abrir('"%s" /desinstalar' % EXE)
    l = t.aguardar('^Desinstalar$', 60)
    t.foto('desinstalar')
    if anotar_se('janela de desinstalar', l):
        t.clicar('^Desinstalar$', 3, l)
        t.foto('desinstalar_pergunta')
        vm.tecla_junto(['alt', 'y'])
        time.sleep(12)
    t.foto('desinstalado')
    resto = t.ps("\"pasta $(Test-Path 'C:\\Program Files\\Arranque')\"; \"lista $(Test-Path C:\\ProgramData\\Arranque\\programas.xml)\"; \"atalho $(Test-Path C:\\Users\\Public\\Desktop\\ERP.lnk)\"; \"menu $(Test-Path 'C:\\ProgramData\\Microsoft\\Windows\\Start Menu\\Programs\\Arranque.lnk')\"; \"registro $(Test-Path 'HKLM:\\SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\Arranque')\"; \"tarefas $(@(Get-ScheduledTask -TaskPath '\\Arranque\\' -ErrorAction SilentlyContinue).Count)\"; \"processos $(@(Get-Process Arranque -ErrorAction SilentlyContinue).Count)\"")
    anotar('desinstalar tira tudo e guarda a lista', resto, resto.split() == 'pasta False lista True atalho False menu False registro False tarefas 0 processos 0'.split())
    t.usuario('C:\\trat\\bin\\Arranque.exe')
    l = t.aguardar('^Instalar$', 60)
    t.foto('instalar_de_novo')
    if l:
        t.clicar('^Instalar$', 3, l)
        vm.tecla_junto(['alt', 'y'])
        t.aguardar('Desfazer tudo', 90)
        time.sleep(1)
        t.foto('lista_de_volta')
    x = t.lista()
    anotar('instalar de novo traz a lista', re.findall(r'nome="([^"]*)"', x), 'nome="ERP"' in x and 'nome="Portatil"' in x)
    anotar('tarefa ligada de novo', t.tarefas(), ligada(t))
    anotar('atalho de volta', t.ps("Test-Path C:\\Users\\Public\\Desktop\\ERP.lnk"), 'True' in t.ps("Test-Path C:\\Users\\Public\\Desktop\\ERP.lnk"))
    c, o, e = vm.rodar(EXE, ['/desinstalar', '/silencioso', '/apagar-lista'], 120)
    time.sleep(6)
    anotar('desinstalar apagando a lista', t.ps("(Test-Path 'C:\\Program Files\\Arranque'),(Test-Path C:\\ProgramData\\Arranque) -join ' '"), 'False False' in t.ps("(Test-Path 'C:\\Program Files\\Arranque'),(Test-Path C:\\ProgramData\\Arranque) -join ' '"))


def compilar(t):
    o = t.ps("Set-Location C:\\trat\\codigo; cmd /c compilar.bat /silencioso 2>&1 | Out-String; Get-Item C:\\trat\\codigo\\Arranque.exe -ErrorAction SilentlyContinue | ForEach-Object Length", 180)
    anotar('compilar no próprio Windows', o, bool(re.search(r'\d{5,}\s*$', o)))


def instalar_direto(t, itens):
    t.ps("New-Item -ItemType Directory -Force C:\\ProgramData\\Arranque | Out-Null")
    gravar_lista(t, itens)
    c, o, e = t.vm.rodar('C:\\trat\\bin\\Arranque.exe', ['/instalar', '/silencioso'], 120)
    anotar('instalar', [c, o, e], c == 0)
    time.sleep(4)


def tempo(p):
    pasta = "$i=[Environment]::GetFolderPath('CommonStartup')"
    modos = {
        'pasta': "%s; $w=New-Object -ComObject WScript.Shell; $l=$w.CreateShortcut(\"$i\\ERP.lnk\"); $l.TargetPath='C:\\Program Files\\ERP Teste\\erp.exe'; $l.Arguments='pasta'; $l.Save()" % pasta,
        'inicio': [programa('p0000001', 'ERP', r'C:\Program Files\ERP Teste\erp.exe', 'inicio', 'nao', 'inicio', 'janela')],
        'maxima': [programa('p0000001', 'ERP', r'C:\Program Files\ERP Teste\erp.exe', 'maxima', 'nao', 'maxima', 'janela')],
        'admin': [programa('p0000001', 'ERP', r'C:\Program Files\ERP Teste\erp.exe', 'admin', 'sim', 'maxima', 'janela')],
    }
    modos = {k: modos[k] for k in ('pasta', 'maxima')}
    bracos = {}
    for nome, m in modos.items():
        t = Teste('t_' + nome, p)
        t.ligar()
        t.explorer()
        time.sleep(15)
        if isinstance(m, str): anotar('preparar ' + nome, t.ps(m))
        else: instalar_direto(t, m)
        t.desligar()
        bracos[nome] = t
    R['tempo'] = {k: [] for k in modos}
    for rodada in range(6):
        ordem = list(modos)
        ordem = ordem[rodada % len(ordem):] + ordem[:rodada % len(ordem)]
        for nome in ordem:
            t = bracos[nome]
            try:
                t.ligar()
                t.explorer()
                time.sleep(50)
                o = t.ps("Get-Content C:\\lab\\programas.log -Raw -Encoding UTF8; Remove-Item C:\\lab\\programas.log")
                a = re.search(r'\tcomecou\t([\d.,]+)', o)
                b = re.search(r'\tjanela na tela\t([\d.,]+)', o)
                g = t.ps("Get-Content C:\\ProgramData\\Arranque\\registro.txt -Tail 6 -Encoding UTF8 -ErrorAction SilentlyContinue") if nome != 'pasta' else ''
                r = re.findall(r'junto com o Windows, ([\d.,]+) s', g)
                v = [float(x.group(1).replace(',', '.')) if x else None for x in (a, b)] + [float(r[-1].replace(',', '.')) if r else None]
                R['tempo'][nome].append(v)
                anotar('%s rodada %d: prioridade' % (nome, rodada), re.findall(r'prioridade=(\w+)', o), None if nome == 'pasta' else 'prioridade=High' in o)
                diz('%s rodada %d: comecou %s, janela %s, arranque %s' % (nome, rodada, *v))
                salvar()
                t.desligar()
            except Exception as e:
                anotar('tempo ' + nome, '%s: %s' % (type(e).__name__, e), None)
                t.vm.matar()
    for nome, l in R['tempo'].items():
        x = sorted(v[1] for v in l if v[1] is not None)
        anotar('tempo até a janela, ' + nome, x)


def protecao(p):
    t = Teste('protecao', p)
    t.ligar()
    t.explorer()
    time.sleep(15)
    instalar_direto(t, [
        programa('p0000001', 'ERP', r'C:\Program Files\ERP Teste\erp.exe', 'ERP', 'sim', 'maxima', 'full'),
        programa('p0000002', 'Portatil', r'C:\Portateis\npp\notepad++.exe', '', 'nao', 'inicio', 'cheia'),
        programa('p0000005', 'Fundo', r'C:\Program Files\ERP Teste\erp.exe', 'Fundo', 'nao', 'inicio', 'fundo')])
    anotar('ligar a proteção', t.ps("$k='HKLM:\\SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\Policies\\System'; Set-ItemProperty $k TypeOfAdminApprovalMode 2 -Type DWord; Set-ItemProperty $k ConsentPromptBehaviorEnhancedAdmin 2 -Type DWord; (Get-ItemProperty $k | Select-Object TypeOfAdminApprovalMode,ConsentPromptBehaviorEnhancedAdmin | Format-List | Out-String).Trim()"))
    t.desligar()
    t.ligar()
    for i in range(16):
        t.foto('entrada_%02d' % i)
        time.sleep(3)
    t.explorer()
    time.sleep(30)
    t.foto('depois')
    for nome, corpo in (('quem1', '@whoami /all > C:\\lab\\quem1.txt 2>&1'), ('quem2', '@powershell -NoProfile -Command "Start-Process C:\\lab\\quem3.cmd -Verb RunAs"'), ('quem3', '@whoami /all > C:\\lab\\quem3.txt 2>&1')):
        t.vm.gravar('C:\\lab\\%s.cmd' % nome, corpo + '\r\n@echo ok > C:\\lab\\%s.ok\r\n' % nome)
    anotar('tarefa com privilégio alto', t.usuario('C:\\lab\\quem1.cmd', 'C:\\lab\\quem1.ok', 60, True))
    anotar('conta da tarefa com privilégio alto', t.ps("Get-Content C:\\lab\\quem1.txt | Select-Object -First 9; Select-String -Path C:\\lab\\quem1.txt -Pattern 'Mandatory' | ForEach-Object Line"))
    t.usuario('C:\\lab\\quem2.cmd')
    time.sleep(9)
    t.foto('pergunta_do_windows')
    t.vm.tecla_junto(['alt', 'y'])
    time.sleep(8)
    t.foto('depois_da_pergunta')
    anotar('conta depois de autorizar', t.ps("Get-Content C:\\lab\\quem3.txt -ErrorAction SilentlyContinue | Select-Object -First 9; Select-String -Path C:\\lab\\quem3.txt -Pattern 'Mandatory' -ErrorAction SilentlyContinue | ForEach-Object Line"))
    anotar('usuário de cada programa', t.ps("Get-Process -Name Arranque,erp,notepad++,explorer -IncludeUserName -ErrorAction SilentlyContinue | ForEach-Object { \"$($_.Name) $($_.Id) $($_.UserName)\" }"))
    anotar('perfis', t.ps("Get-ChildItem C:\\Users -Force | ForEach-Object Name; Get-ItemProperty 'HKLM:\\SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\Policies\\System' | Format-List TypeOfAdminApprovalMode,ConsentPromptBehaviorEnhancedAdmin | Out-String"))
    d, g = t.diario('protecao')
    anotar('registro com a proteção', d[-3000:])
    anotar('programas de teste com a proteção', g)
    anotar('tarefas', t.ps("Get-ScheduledTask -TaskPath '\\Arranque\\' | ForEach-Object { $i=Get-ScheduledTaskInfo $_; \"$($_.TaskName) $($_.State) ultimo $($i.LastRunTime) resultado $('{0:X}' -f $i.LastTaskResult)\" }"))
    anotar('quem roda', t.ps("Get-CimInstance Win32_Process | Where-Object { $_.Name -match 'Arranque|erp|notepad|consent' } | ForEach-Object { $o=Invoke-CimMethod $_ GetOwner; \"$($_.Name) $($_.ProcessId) sessao $($_.SessionId) $($o.Domain)\\$($o.User)\" }"))
    anotar('contas', t.ps("Get-LocalUser | ForEach-Object { \"$($_.Name) $($_.Enabled) $($_.Description)\" }"))
    t.abrir('"%s"' % EXE)
    for i in range(4):
        time.sleep(4)
        t.foto('abrir_%d' % i)
    t.vm.tecla_junto(['alt', 'y'])
    time.sleep(6)
    t.foto('abrir_depois')
    anotar('quem roda depois', t.ps("Get-CimInstance Win32_Process | Where-Object { $_.Name -match 'Arranque|erp|notepad|consent' } | ForEach-Object { $o=Invoke-CimMethod $_ GetOwner; \"$($_.Name) $($_.ProcessId) sessao $($_.SessionId) $($o.Domain)\\$($o.User)\" }"))
    anotar('registro no fim', t.diario('protecao_fim')[0][-2500:])
    t.desligar()


def escala(p):
    t = Teste('escala', p)
    t.ligar()
    t.explorer()
    time.sleep(15)
    itens = lista_grande()
    instalar_direto(t, [i.replace('abrir="inicio"', 'abrir="manual"').replace('abrir="maxima"', 'abrir="manual"') if 'ERP' not in i or 'nome="ERP"' not in i else i for i in itens])
    for pontos, nome in ((120, '125'), (144, '150'), (96, '100')):
        t.ps("$s=(New-Object Security.Principal.NTAccount 'lab').Translate([Security.Principal.SecurityIdentifier]).Value; $k=\"Registry::HKEY_USERS\\$s\\Control Panel\\Desktop\"; Set-ItemProperty $k LogPixels %d -Type DWord; Set-ItemProperty $k Win8DpiScaling 1 -Type DWord" % pontos)
        t.desligar()
        t.ligar()
        t.vm.mover(1000, 560)
        t.explorer()
        time.sleep(45)
        t.foto('entrada_' + nome)
        t.abrir('"%s"' % EXE)
        l = t.aguardar('Desfazer tudo', 60)
        time.sleep(2)
        t.foto('janela_' + nome)
        anotar_se('janela com escala de %s%%' % nome, l)
        conferir(t.sonda(), 'ERP com escala de %s%%' % nome, 'full', True, titulo='^Janela de ERP')
        t.clicar('^Adicionar programa$', 7)
        t.foto('adicionar_' + nome)
        t.vm.tecla('esc')
        time.sleep(1.5)
        t.clicar('^Adicionar site$', 2)
        t.foto('site_' + nome)
        t.vm.tecla('esc')
        time.sleep(1.5)
        t.clicar('^Desfazer tudo$', 2)
        t.foto('pergunta_' + nome)
        t.vm.tecla('esc')
        time.sleep(1.5)
        t.abrir('"%s" /desinstalar' % EXE)
        t.aguardar('^Desinstalar$', 40)
        t.foto('desinstalar_' + nome)
        t.vm.tecla('esc')
    d, g = t.diario('escala')
    anotar('registro com escalas', d[-3000:])
    t.desligar()


def preta(p):
    t = Teste('preta', p)
    vm = t.ligar()
    vm.mover(1000, 560)
    t.explorer()
    time.sleep(20)
    for n in range(1, 6): vm.gravar('C:\\lab\\lote%d.bat' % n, '@echo off\r\ntitle Lote %d\r\necho rodando> C:\\lab\\lote%d.ok\r\necho Lote %d na tela\r\nping -n 900 127.0.0.1 > nul\r\n' % (n, n, n))
    instalar_direto(t, [
        programa('b0000001', 'Lote 1', r'C:\lab\lote1.bat', '', 'nao', 'inicio', 'fundo'),
        programa('b0000002', 'Lote 2', r'C:\lab\lote2.bat', '', 'sim', 'inicio', 'fundo'),
        programa('b0000003', 'Lote 3', r'C:\lab\lote3.bat', '', 'nao', 'inicio', 'janela'),
        programa('b0000004', 'Lote 4', r'C:\lab\lote4.bat', '', 'nao', 'inicio', 'cheia'),
        programa('b0000005', 'Lote 5', r'C:\lab\lote5.bat', '', 'sim', 'inicio', 'full'),
        programa('b0000006', 'Ping', r'C:\Windows\System32\ping.exe', '-n 900 127.0.0.1', 'nao', 'inicio', 'janela')])
    t.desligar()
    vm = t.ligar()
    vm.mover(1000, 560)
    t.explorer()
    for i in range(7):
        time.sleep(10)
        t.foto('entrada_%02d' % i)
    s = t.sonda()
    R['janelas_pretas'] = [j for j in s['janelas'] if re.search('conhost|cmd.exe|ping|Terminal|OpenConsole', j['exe'])]
    for n, modo, adm in ((1, 'fundo', False), (2, 'fundo', True), (3, 'janela', False), (4, 'cheia', False), (5, 'full', True)):
        anotar('lote %d rodou' % n, t.ps("Test-Path C:\\lab\\lote%d.ok" % n), 'True' in t.ps("Test-Path C:\\lab\\lote%d.ok" % n))
        conferir(s, 'Lote %d' % n, modo, adm, titulo='Lote %d' % n)
    conferir(s, 'Ping', 'janela', False, titulo='(?i)ping')
    anotar('janelas pretas', [[j['titulo'], j['classe'], j['exe'], j['visivel'], j['area']] for j in R['janelas_pretas']])
    anotar('processos', t.ps("Get-CimInstance Win32_Process | Where-Object { $_.Name -match 'conhost|cmd|OpenConsole|WindowsTerminal|ping' } | ForEach-Object { \"$($_.ProcessId) pai $($_.ParentProcessId) $($_.Name) $($_.CommandLine)\" }"))
    defender(t)
    d, g = t.diario('preta')
    anotar('registro', d[-3500:])
    t.abrir('"%s"' % EXE)
    l = t.aguardar('Desfazer tudo', 60)
    time.sleep(1.5)
    t.foto('janela')
    t.cartao('Lote 1', 'Mostrar', 4)
    t.foto('lote_mostrado')
    conferir(t.sonda(), 'Lote 1 depois de Mostrar', 'janela', False, titulo='Lote 1')
    t.abrir('"%s"' % EXE)
    time.sleep(4)
    t.cartao('Lote 1', 'Full screen', 5)
    conferir(t.sonda(), 'Lote 1 mudado para full screen', 'full', False, titulo='Lote 1')
    t.abrir('"%s"' % EXE)
    time.sleep(4)
    t.foto('lote_full')
    t.cartao('Lote 1', 'Janela', 5)
    conferir(t.sonda(), 'Lote 1 de volta para janela', 'janela', False, titulo='Lote 1')
    t.desligar()


def seguranca(p):
    t = Teste('seg', p)
    vm = t.ligar()
    vm.mover(1000, 560)
    t.explorer()
    time.sleep(20)
    itens = [programa('s0000001', 'ERP', r'C:\Program Files\ERP Teste\erp.exe', 'ERP', 'sim', 'maxima', 'full', atalho=r'C:\lab\nao_apagar.txt'),
             programa('s0000002', 'Fornecedor', r'C:\Program Files\ERP Teste\erp.exe', 'Fornecedor', 'sim', 'manual', 'janela', atalho=r'C:\Users\Public\Desktop\Fornecedor.lnk')]
    xml = '\ufeff<?xml version="1.0" encoding="utf-8"?>\n<arranque versao="1">\n' + '\n'.join(itens) + '\n</arranque>'
    vm.gravar('C:\\lab\\lista.xml', xml)
    vm.gravar('C:\\lab\\nao_apagar.txt', 'arquivo que tem que continuar aqui')
    t.ps("$w=New-Object -ComObject WScript.Shell; $l=$w.CreateShortcut('C:\\Users\\Public\\Desktop\\Fornecedor.lnk'); $l.TargetPath='C:\\Windows\\System32\\notepad.exe'; $l.Save()")
    vm.gravar('C:\\lab\\plantar.cmd', '@mkdir C:\\ProgramData\\Arranque\r\n@copy C:\\lab\\lista.xml C:\\ProgramData\\Arranque\\programas.xml\r\n@echo ok > C:\\lab\\plantar.ok\r\n')
    t.usuario('C:\\lab\\plantar.cmd', 'C:\\lab\\plantar.ok', 60)
    anotar('dono da pasta plantada', t.ps("(Get-Acl C:\\ProgramData\\Arranque).Owner"))
    c, o, e = vm.rodar('C:\\trat\\bin\\Arranque.exe', ['/instalar', '/silencioso'], 120)
    x = t.lista()
    anotar('lista plantada por conta comum volta sem administrador', [c, x], c == 0 and 'admin="sim"' not in x and x.count('<programa ') == 2)
    vm.gravar('C:\\lab\\mexer.cmd', '@echo x>> C:\\ProgramData\\Arranque\\programas.xml\r\n@echo x> C:\\ProgramData\\Arranque\\novo.xml\r\n@echo x> "C:\\Program Files\\Arranque\\version.dll"\r\n@schtasks /change /tn \\Arranque\\Iniciar /disable\r\n@echo ok > C:\\lab\\mexer.ok\r\n')
    antes = t.ps("(Get-FileHash C:\\ProgramData\\Arranque\\programas.xml).Hash")
    t.usuario('C:\\lab\\mexer.cmd', 'C:\\lab\\mexer.ok', 60)
    depois = t.ps("(Get-FileHash C:\\ProgramData\\Arranque\\programas.xml).Hash; (Test-Path C:\\ProgramData\\Arranque\\novo.xml); (Test-Path 'C:\\Program Files\\Arranque\\version.dll')").split()
    anotar('conta comum não consegue mexer na lista, no programa nem na tarefa', [antes, depois, t.tarefas()], depois == [antes, 'False', 'False'] and ligada(t) is True)
    c, o, e = vm.rodar('C:\\trat\\bin\\Arranque.exe', ['/desinstalar', '/silencioso', '/apagar-lista'], 120)
    time.sleep(5)
    o = t.ps("(Test-Path C:\\lab\\nao_apagar.txt),(Test-Path C:\\Users\\Public\\Desktop\\Fornecedor.lnk),(Test-Path C:\\ProgramData\\Arranque),(Test-Path 'C:\\Program Files\\Arranque') -join ' '; Get-ChildItem C:\\Users\\Public\\Desktop | ForEach-Object Name")
    anotar('desinstalar não apaga o que não é dele', [c, o], o.startswith('True True False False') and 'Fornecedor (2).lnk' not in o)
    c, o, e = vm.rodar('C:\\trat\\bin\\Arranque.exe', ['/instalar', '/silencioso', '/lista', 'C:\\lab\\lista.xml'], 120)
    x = t.lista()
    anotar('instalar com a lista de outro computador', [c, x, t.tarefas()], c == 0 and x.count('admin="sim"') == 2 and ligada(t) is True)
    c, o, e = vm.rodar('C:\\trat\\bin\\Arranque.exe', ['/instalar', '/silencioso', '/lista', 'C:\\lab\\nao_existe.xml'], 120)
    anotar('lista que não existe', [c, o, e, t.lista() == x], c == 1 and t.lista() == x)
    vm.rodar('C:\\trat\\bin\\Arranque.exe', ['/desinstalar', '/silencioso', '/apagar-lista'], 120)
    time.sleep(5)
    anotar('controle de aplicativos', t.ps("Get-MpComputerStatus | Select-Object SmartAppControlState,RealTimeProtectionEnabled | Format-List | Out-String; Get-ItemProperty 'HKLM:\\SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\Explorer' | Select-Object SmartScreenEnabled | Format-List | Out-String"))
    t.ps("Copy-Item C:\\trat\\bin\\Arranque.exe C:\\Users\\lab\\Downloads\\Arranque.exe; Set-Content C:\\Users\\lab\\Downloads\\Arranque.exe -Stream Zone.Identifier -Value '[ZoneTransfer]','ZoneId=3','HostUrl=https://claude.ai/'")
    t.usuario('explorer.exe C:\\Users\\lab\\Downloads\\Arranque.exe')
    time.sleep(14)
    t.foto('aviso_do_smartscreen')
    l = t.alvos('smartscreen,explorer,Arranque')
    R['alvos_smartscreen'] = [a for a in l if a['nome']][:60]
    anotar('aviso do SmartScreen', [a['nome'] for a in l if a['nome'] and a['origem'] != 'janela'][:20])
    a = t.achar('(?i)^More info', l)
    if a:
        vm.clicar(a['x'] + a['w'] / 2, a['y'] + a['h'] / 2)
        time.sleep(2)
        t.foto('mais_informacoes')
        a = t.achar('(?i)^Run anyway', t.alvos('smartscreen,explorer'))
        if a: vm.clicar(a['x'] + a['w'] / 2, a['y'] + a['h'] / 2)
        time.sleep(5)
    l = t.aguardar('^Instalar$', 40)
    t.foto('instalar_baixado')
    if anotar_se('janela de instalar do arquivo baixado', l):
        t.clicar('^Instalar$', 5, l)
        t.foto('pergunta_do_windows')
        vm.tecla_junto(['alt', 'y'])
        anotar_se('janela principal do arquivo baixado', t.aguardar('Adicionar programa', 90))
        t.foto('principal')
        anotar('marca de internet na cópia instalada', t.ps("(Get-Item 'C:\\Program Files\\Arranque\\Arranque.exe' -Stream * | ForEach-Object Stream) -join ' '"), 'Zone' not in t.ps("(Get-Item 'C:\\Program Files\\Arranque\\Arranque.exe' -Stream * | ForEach-Object Stream) -join ' '"))
        t.desligar()
        vm = t.ligar()
        t.explorer()
        time.sleep(25)
        t.abrir('"C:\\ProgramData\\Microsoft\\Windows\\Start Menu\\Programs\\Arranque.lnk"')
        l = t.aguardar('Adicionar programa', 60)
        t.foto('pelo_menu_iniciar')
        anotar_se('abrir pelo atalho do menu Iniciar, sem aviso', l)
    defender(t)
    d, g = t.diario('seguranca')
    anotar('registro', d[-2500:])
    t.desligar()


def sac(p):
    t = Teste('sac', p)
    vm = t.ligar()
    t.explorer()
    time.sleep(20)
    t.ps("Set-ItemProperty 'HKLM:\\SYSTEM\\CurrentControlSet\\Control\\CI\\Policy' VerifiedAndReputablePolicyState 1 -Type DWord; Copy-Item C:\\trat\\bin\\Arranque.exe C:\\Users\\lab\\Downloads\\Arranque.exe; Set-Content C:\\Users\\lab\\Downloads\\Arranque.exe -Stream Zone.Identifier -Value '[ZoneTransfer]','ZoneId=3','HostUrl=https://claude.ai/'")
    t.desligar()
    vm = t.ligar()
    vm.mover(1000, 560)
    t.explorer()
    time.sleep(25)
    anotar('estado do controle', t.ps("(Get-MpComputerStatus).SmartAppControlState; (Get-ItemProperty 'HKLM:\\SYSTEM\\CurrentControlSet\\Control\\CI\\Policy').VerifiedAndReputablePolicyState"))
    for nome, arq in (('baixado', 'C:\\Users\\lab\\Downloads\\Arranque.exe'), ('sem_marca', 'C:\\trat\\bin\\Arranque.exe'), ('sete_zip', '"C:\\Program Files\\7-Zip\\7zFM.exe"')):
        t.abrir(arq)
        time.sleep(14)
        t.foto('abrir_' + nome)
        l = t.alvos('smartscreen,explorer,Arranque,7zFM')
        anotar('abrir ' + nome, [a['nome'] for a in l if a['nome'] and a['origem'] not in ('janela', 'Program Manager')][:16])
        vm.tecla('esc')
        time.sleep(2)
    anotar('eventos do controle', t.ps("Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-CodeIntegrity/Operational';Id=3076,3077,3033,3034} -MaxEvents 6 -ErrorAction SilentlyContinue | ForEach-Object { \"$($_.Id) $($_.Message.Substring(0,[math]::Min(300,$_.Message.Length)))\" }"))
    t.desligar()


CHROME, FIREFOX, SOFFICE = r'C:\Program Files\Google\Chrome\Application\chrome.exe', r'C:\Program Files\Mozilla Firefox\firefox.exe', r'C:\Program Files\LibreOffice\program\soffice.exe'


def navegadores(p):
    t = Teste('nav', p)
    vm = t.ligar()
    vm.mover(1000, 560)
    t.explorer()
    time.sleep(30)
    ids = ['Google.Chrome', 'Mozilla.Firefox', 'TheDocumentFoundation.LibreOffice']
    vm.gravar('C:\\lab\\instala.cmd', ''.join('@winget install --id %s --exact --source winget --silent --scope machine --accept-source-agreements --accept-package-agreements > C:\\lab\\winget%d.txt 2>&1\r\n' % (x, k) for k, x in enumerate(ids)) + '@echo ok > C:\\lab\\instala.ok\r\n')
    anotar('instalar Chrome, Firefox e LibreOffice', t.usuario('C:\\lab\\instala.cmd', 'C:\\lab\\instala.ok', 1500, True))
    anotar('saída do winget', t.ps("0..2 | ForEach-Object { Get-Content C:\\lab\\winget$_.txt -Tail 2 }"))
    o = t.ps("'%s','%s','%s' | ForEach-Object { \"$(Test-Path $_) $((Get-Item $_ -ErrorAction SilentlyContinue).VersionInfo.ProductVersion) $_\" }" % (CHROME, FIREFOX, SOFFICE))
    anotar('programas instalados', o, o.count('True') == 3)
    t.ps("$k='HKLM:\\SOFTWARE\\Policies\\Google\\Chrome'; New-Item $k -Force | Out-Null; 'DefaultBrowserSettingEnabled','PromotionalTabsEnabled','BrowserSignin','PrivacySandboxPromptEnabled' | ForEach-Object { Set-ItemProperty $k $_ 0 -Type DWord }; New-Item -ItemType Directory -Force 'C:\\Program Files\\Mozilla Firefox\\distribution' | Out-Null; '{\"policies\":{\"OverrideFirstRunPage\":\"\",\"OverridePostUpdatePage\":\"\",\"SkipTermsOfUse\":true,\"DontCheckDefaultBrowser\":true}}' | Set-Content 'C:\\Program Files\\Mozilla Firefox\\distribution\\policies.json' -Encoding ASCII; 'produto;valor','caneta;2','papel;30' | Set-Content C:\\lab\\dados.csv,C:\\lab\\metas.csv -Encoding ASCII")
    vm.gravar('C:\\lab\\planilha.cmd', '@"%s" --headless --convert-to xlsx --outdir C:\\lab C:\\lab\\dados.csv C:\\lab\\metas.csv > C:\\lab\\planilha.log 2>&1\r\n@echo ok > C:\\lab\\planilha.ok\r\n' % SOFFICE)
    t.usuario('C:\\lab\\planilha.cmd', 'C:\\lab\\planilha.ok', 180)
    xcu = ''.join('<item oor:path="%s"><prop oor:name="%s" oor:op="fuse"><value>%s</value></prop></item>' % x for x in (('/org.openoffice.Office.Common/Misc', 'FirstRun', 'false'), ('/org.openoffice.Office.Common/Misc', 'ShowTipOfTheDay', 'false'), ('/org.openoffice.Setup/Product', 'ooSetupLastVersion', '26.8'), ('/org.openoffice.Office.Recovery/RecoveryInfo', 'Enabled', 'false'), ('/org.openoffice.Office.Recovery/AutoSave', 'Enabled', 'false')))
    t.ps("$f=Get-ChildItem C:\\Users\\lab\\AppData\\Roaming\\LibreOffice -Recurse -Filter registrymodifications.xcu | Select-Object -First 1; $c=[IO.File]::ReadAllText($f.FullName); [IO.File]::WriteAllText($f.FullName, $c.Replace('</oor:items>', '%s</oor:items>'))" % xcu)
    t.abrir('"%s" --calc' % SOFFICE)
    time.sleep(35)
    t.foto('libreoffice_primeira_vez')
    t.ps("taskkill /im soffice.bin; Start-Sleep 6; taskkill /im soffice.bin; Start-Sleep 4; Get-Process soffice* | Stop-Process -Force")
    anotar('planilha criada', t.ps("Test-Path C:\\lab\\dados.xlsx,C:\\lab\\metas.xlsx; cmd /c assoc .xlsx"))
    instalar_direto(t, [
        programa('n0000001', 'Chrome', CHROME, '--new-window "https://example.com/"', 'nao', 'maxima', 'full'),
        programa('n0000002', 'Firefox', FIREFOX, '-new-window "https://example.org/"', 'nao', 'inicio', 'full'),
        programa('n0000003', 'Planilha', r'C:\lab\dados.xlsx', '', 'nao', 'inicio', 'cheia'),
        programa('n0000004', 'Metas', r'C:\lab\metas.xlsx', '', 'nao', 'inicio', 'janela'),
        programa('n0000005', 'Sistema', CHROME, '--app="https://example.net/"', 'nao', 'inicio', 'janela')])
    for vez in ('primeira', 'segunda'):
        t.ps("taskkill /im soffice.bin; Start-Sleep 6")
        t.desligar()
        vm = t.ligar()
        vm.mover(1000, 560)
        t.explorer()
        for i in range(8):
            time.sleep(12)
            t.foto('%s_%02d' % (vez, i))
        s = t.sonda()
        R['sonda_' + vez] = [j for j in s['janelas'] if j['visivel']]
        conferir(s, vez + ': Chrome', 'full', False, titulo='Example.*Chrome', exe='chrome.exe')
        conferir(s, vez + ': Firefox', 'full', False, titulo='Firefox', exe='firefox.exe')
        conferir(s, vez + ': Planilha', 'cheia', False, titulo='dados')
        conferir(s, vez + ': Metas', 'janela', False, titulo='metas')
        conferir(s, vez + ': site em janela própria', 'janela', False, titulo='^(?!.*Chrome).*(Example|example)', exe='chrome.exe')
        anotar(vez + ': quem ficou na frente', [j['titulo'] for j in s['janelas'] if j['visivel'] and not j['camuflada']][:8])
        d, g = t.diario('nav_' + vez)
        anotar(vez + ': registro', d[-3500:])
    t.abrir('"%s"' % EXE)
    l = t.aguardar('Desfazer tudo', 60)
    time.sleep(1.5)
    t.foto('janela')
    t.cartao('Chrome', 'Janela', 5)
    s = t.sonda()
    conferir(s, 'Chrome mudado para janela', 'janela', False, titulo='Example.*Chrome', exe='chrome.exe')
    t.foto('chrome_em_janela')
    t.abrir('"%s"' % EXE)
    time.sleep(3)
    t.cartao('Chrome', 'Full screen', 9)
    s = t.sonda()
    conferir(s, 'Chrome de volta para full screen', 'full', False, titulo='Example.*Chrome', exe='chrome.exe')
    t.foto('chrome_full_de_novo')
    t.abrir('"%s"' % EXE)
    time.sleep(3)
    t.clicar('^Adicionar site$', 3)
    t.foto('site_com_navegadores')
    vm.tecla('esc')
    d, g = t.diario('nav_fim')
    anotar('registro no fim', d[-3000:])
    t.desligar()


def principal():
    R['host'] = subprocess.run("lscpu | sed -n 's/^Model name: *//p'", shell=True, capture_output=True, text=True).stdout.strip()
    diz(R['host'])
    ferramentas()
    p = preparar()
    if fases != 'uso':
        try: {'tempo': tempo, 'protecao': protecao, 'escala': escala, 'navegadores': navegadores, 'preta': preta, 'seguranca': seguranca, 'sac': sac}[fases](p)
        except Exception as e:
            anotar(fases, '%s: %s' % (type(e).__name__, e), False)
            traceback.print_exc()
        R['fim'] = time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime())
        salvar()
        return
    t = Teste('uso', p)
    try:
        if interface(t):
            compilar(t)
            arranque(t)
            for f in (bandeja, desfazer, desinstalar):
                try: f(t)
                except Exception as e:
                    anotar(f.__name__, '%s: %s' % (type(e).__name__, e), False)
                    traceback.print_exc()
                    try: t.vm.agente(120)
                    except Exception: pass
        else:
            t.diario('interface')
            anotar('eventos', t.ps("Get-WinEvent -FilterHashtable @{LogName='Application';Level=1,2} -MaxEvents 8 -ErrorAction SilentlyContinue | ForEach-Object { $_.Message.Substring(0,[math]::Min(900,$_.Message.Length)) }"))
    except Exception as e:
        anotar('teste', '%s: %s' % (type(e).__name__, e), False)
        traceback.print_exc()
        t.foto('parou')
    try: t.desligar()
    except Exception: t.vm.matar()
    R['fim'] = time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime())
    salvar()
    diz('%d passos, %d falhas' % (len(R['passos']), len(R['falhas'])))


principal()
