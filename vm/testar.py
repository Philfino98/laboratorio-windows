import json
import os
import re
import shutil
import statistics
import subprocess
import sys
import time
import traceback

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import estados
from lab import VM, copiar, derivar

AQUI = os.path.dirname(os.path.abspath(__file__))
plano = json.load(open(sys.argv[1]))
BASE, TRAB, SAIDA = sys.argv[2], sys.argv[3], sys.argv[4]
RODADAS = int(plano.get('rodadas', 6))
ESPERA = int(plano.get('espera_s', 300))
JANELA = int(plano.get('janela_s', 90))
IP = '10.99.0.1'
os.makedirs(TRAB, exist_ok=True)
os.makedirs(SAIDA, exist_ok=True)
t0 = time.time()
LIMITE = t0 + float(plano.get('limite_h', 5.4)) * 3600
NATURAIS = set()
R = {'plano': plano, 'inicio': time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime()), 'host': {}, 'bracos': {}, 'medidas': [], 'saude': {}, 'erros': []}


def diz(t):
    print('[%6.0fs] %s' % (time.time() - t0, t), flush=True)


def salvar():
    json.dump(R, open(SAIDA + '/resultado.json', 'w'), indent=1, ensure_ascii=False)


def erro(onde, e):
    diz('ERRO %s: %s' % (onde, e))
    R['erros'].append([onde, '%s: %s' % (type(e).__name__, str(e)[:600])])
    salvar()


def sh(c):
    return subprocess.run(c, shell=True, capture_output=True, text=True).stdout.strip()


R['host'] = {'cpu': sh("lscpu | sed -n 's/^Model name: *//p'"), 'nucleos': sh('nproc'), 'kernel': sh('uname -r'), 'qemu': sh('qemu-system-x86_64 --version | head -1')}
bracos = plano['bracos']
FERR = TRAB + '/ferramentas.iso'


class Braco:
    def __init__(self, b):
        self.n = b['nome']
        self.b = b
        self.disco = '%s/%s.qcow2' % (TRAB, self.n)
        self.vars = '%s/%s.fd' % (TRAB, self.n)
        self.pasta = '%s/%s' % (TRAB, self.n)

    def vm(self, rede):
        return VM(self.disco, self.vars, self.pasta, [FERR], rede=rede, cpu=R.get('cpu_da_vm'))


def bloco(vm):
    try:
        s = vm.mon('query-blockstats')['return']
        for x in s:
            if x.get('device') == 'd0' or 'd0' in str(x.get('qdev', '')) or x.get('node-name', '').startswith('#block'):
                st = x['stats']
                if st['rd_bytes'] > 1e6:
                    return {k: st[k] for k in ('rd_bytes', 'wr_bytes', 'rd_operations', 'wr_operations')}
    except Exception:
        pass
    return {}


def cpu_vm(vm):
    try:
        f = open('/proc/%d/stat' % vm.p.pid).read().rsplit(')', 1)[1].split()
        return (int(f[11]) + int(f[12])) / os.sysconf('SC_CLK_TCK')
    except Exception:
        return None


def json_do_guest(vm, arq):
    try:
        return json.loads(vm.ler(arq).decode('utf-8-sig', 'replace'))
    except Exception as e:
        return {'erro': str(e)[:300]}


def explorer(vm, limite=240):
    fim = time.time() + limite
    while time.time() < fim:
        try:
            c, o, e = vm.ps("$p=Get-Process explorer -ErrorAction SilentlyContinue|Sort-Object StartTime|Select-Object -First 1; if($p){$b=(Get-CimInstance Win32_OperatingSystem).LastBootUpTime; '{0:F2}' -f ($p.StartTime-$b).TotalSeconds}", 60)
            if o.strip():
                return float(o.strip().replace(',', '.'))
        except (TimeoutError, ConnectionError, OSError):
            if limite < 600 or not vm.vivo():
                raise
            diz('  Windows ocupado, esperando')
            try:
                vm.ga.s.close()
            except Exception:
                pass
            vm.agente(max(60, fim - time.time()))
        time.sleep(3)
    return None


def como_usuario(vm, comando, marca, limite, elevado=False):
    nivel = 'highest' if elevado else 'limited'
    cod = ("Remove-Item '%s' -Force -ErrorAction SilentlyContinue; schtasks /delete /tn LAB_T /f 2>$null | Out-Null; "
           "schtasks /create /tn LAB_T /tr '%s' /sc once /st 00:00 /sd 01/01/2030 /ru lab /it /rl %s /f; schtasks /run /tn LAB_T" % (marca, comando, nivel))
    c, o, e = vm.ps(cod, 90)
    if 'SUCCESS' not in o:
        diz('tarefa: %s %s' % (o.strip()[:300], e.strip()[:300]))
    fim = time.time() + limite
    while time.time() < fim:
        time.sleep(3)
        c, o, e = vm.ps("Test-Path '%s'" % marca, 60)
        if 'True' in o:
            time.sleep(1)
            return True
    return False


def copiar_ferramentas(vm):
    c, o, e = vm.ps("$d=(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=5'|Where-Object VolumeName -like 'FERR*'|Select-Object -First 1).DeviceID; New-Item -ItemType Directory -Force C:\\lab|Out-Null; Remove-Item C:\\trat -Recurse -Force -ErrorAction SilentlyContinue; "
                    "Add-Type -AssemblyName System.IO.Compression.FileSystem; [IO.Compression.ZipFile]::ExtractToDirectory(\"$d\\f.zip\",'C:\\trat'); (Get-ChildItem C:\\trat -Recurse -File).Count", 900)
    diz('ferramentas copiadas: %s %s' % (o.strip(), e.strip()[:300]))


def medir(vm, br, rodada):
    m = {'braco': br.n, 'rodada': rodada}
    m['agente_s'] = vm.agente(420)
    try:
        m['explorer_s'] = explorer(vm)
    except Exception as e:
        erro('explorer', e)
    while time.time() - vm.ini < ESPERA:
        time.sleep(1)
    m['cpu_host_ate_medir_s'] = cpu_vm(vm)
    m['disco_ate_medir'] = bloco(vm)
    c0, h0 = cpu_vm(vm), time.time()
    vm.rodar('C:\\trat\\bin\\medidor.exe', [str(JANELA), 'C:\\lab\\repouso.json'], JANELA + 120)
    m['cpu_host_repouso_pct'] = 100 * (cpu_vm(vm) - c0) / (time.time() - h0) / 4
    m['repouso'] = json_do_guest(vm, 'C:\\lab\\repouso.json')
    if plano.get('carga', 'tdmpqr'):
        ok = como_usuario(vm, 'C:\\trat\\bin\\carga.exe C:\\lab\\carga.json %s %s' % (IP, plano.get('carga', 'tdmpqr')), 'C:\\lab\\carga.json', 420)
        m['carga'] = json_do_guest(vm, 'C:\\lab\\carga.json') if ok else {'erro': 'nao terminou'}
        if rodada == 1:
            vm.foto('carga_%d' % rodada)
    if plano.get('pressao'):
        ok = como_usuario(vm, 'C:\\trat\\bin\\pressao.exe C:\\lab\\pressao.json ' + ' '.join(str(x) for x in plano['pressao']), 'C:\\lab\\pressao.json', 900)
        m['pressao'] = json_do_guest(vm, 'C:\\lab\\pressao.json') if ok else {'erro': 'nao terminou'}
        diz('  memoria cheia: %s' % json.dumps(m['pressao'])[:600])
    if plano.get('pesado', True):
        for nome, args in (('mt1', ['b', '1', '-mmt1', '-md22']), ('mt4', ['b', '1', '-mmt4', '-md22'])):
            try:
                c, o, e = vm.rodar('C:\\trat\\bin\\7za.exe', args, 300)
                x = re.findall(r'(?m)^Tot:\s+\d+\s+\d+\s+(\d+)', o)
                y = re.findall(r'(?m)^Avr:\s+\d+\s+\d+\s+\d+\s+(\d+)\s*\|\s+\d+\s+\d+\s+\d+\s+(\d+)', o)
                m['7zip_' + nome] = {'total_mips': int(x[0]) if x else None, 'comp': int(y[0][0]) if y else None, 'desc': int(y[0][1]) if y else None}
            except Exception as e:
                erro('7zip', e)
        for nome, args in (('4k_leitura_q1', '-b4K -r -o1 -t1 -w0'), ('4k_escrita_q1', '-b4K -r -o1 -t1 -w100'), ('4k_leitura_q32', '-b4K -r -o32 -t1 -w0'), ('seq_leitura', '-b1M -si -o8 -t1 -w0'), ('seq_escrita', '-b1M -si -o8 -t1 -w100')):
            try:
                c, o, e = vm.rodar('C:\\trat\\bin\\diskspd.exe', args.split() + ['-c1G', '-d8', '-W2', '-Sh', '-L', '-D', 'C:\\lab\\disco.dat'], 200)
                x = re.search(r'(?m)^total:\s+\d+ \|\s+\d+ \|\s+([\d.]+) \|\s+([\d.]+) \|\s+([\d.]+)', o)
                p = re.search(r'(?m)^\s*99th \|\s+([\d.N/A]+) \|\s+([\d.N/A]+)', o)
                m['disco_' + nome] = {'mibs': float(x.group(1)), 'iops': float(x.group(2)), 'lat_ms': float(x.group(3)), 'p99_ms': p.group(0).split('|')[-1].strip() if p else None} if x else {'erro': (o + e)[-300:]}
            except Exception as e:
                erro('diskspd', e)
        vm.ps("Remove-Item C:\\lab\\disco.dat -Force -ErrorAction SilentlyContinue", 60)
    c, o, e = vm.ps("""
$o=[ordered]@{}
$o.boot=@(Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-Diagnostics-Performance/Operational';Id=100} -MaxEvents 1 -ErrorAction SilentlyContinue|ForEach-Object{$x=[xml]$_.ToXml();$h=[ordered]@{quando=$_.TimeCreated.ToString('s')};$x.Event.EventData.Data|Where-Object{$_.Name -match 'BootTime|MainPath|PostBoot|UserProfile|ExplorerInit|NumStartupApps'}|ForEach-Object{$h[$_.Name]=$_.'#text'};$h})
$o.ligou=(Get-CimInstance Win32_OperatingSystem).LastBootUpTime.ToString('s')
$s=@(Get-Service);$o.servicos_ativos=@($s|Where-Object Status -eq Running).Count;$o.servicos_total=$s.Count
$o.servicos_ativos_nomes=@($s|Where-Object Status -eq Running|ForEach-Object Name)
$o.disco_livre_gb=[math]::Round((Get-PSDrive C).Free/1GB,3);$o.disco_usado_gb=[math]::Round((Get-PSDrive C).Used/1GB,3)
$o|ConvertTo-Json -Depth 5 -Compress""", 180)
    try:
        m['estado'] = json.loads(o.strip().split('\n')[-1])
    except ValueError:
        m['estado'] = {'erro': (o + e)[-400:]}
    m['desligar_s'], m['desligar_forcado'] = vm.desligar(300)
    R['medidas'].append(m)
    salvar()
    r = m.get('repouso', {})
    q = m.get('carga', {})
    diz('%s r%d: explorer %.1fs, RAM %.0f MB, commit %.0f, proc %.0f, threads %.0f, cpu %.2f%%, quadros %s/%s, desligar %.1fs%s' % (
        br.n, rodada, m.get('explorer_s') or -1, r.get('ram_uso_mb') or -1, r.get('commit_mb') or -1, r.get('processos') or -1, r.get('threads') or -1, r.get('cpu_pct') or -1,
        q.get('livre_fps_medio'), q.get('carga_fps_medio'), m['desligar_s'], ' forcado' if m['desligar_forcado'] else ''))


def estado(vm, br, nome):
    try:
        c, o, e = vm.rodar('powershell.exe', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', 'C:\\trat\\bin\\estado.ps1', 'C:\\lab\\estado.json'], 1200)
        open('%s/estado_%s_%s.json' % (SAIDA, br.n, nome), 'wb').write(vm.ler('C:\\lab\\estado.json'))
    except Exception as e:
        erro('estado ' + br.n, e)


def atualizar(vm, br, d):
    reg = d.setdefault('atualizacao', [])
    vazio = 0
    for i in range(5):
        vm.gravar('C:\\lab\\atualizar.ps1', open(AQUI + '/../testes/atualizar.ps1', encoding='utf-8').read())
        c, o, e = vm.rodar('powershell.exe', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', 'C:\\lab\\atualizar.ps1', 'instalar'], 5400)
        for l in (o + e).replace('\r', '').split('\n'):
            if l.strip():
                reg.append([i + 1, l.strip()[:300]])
                diz('  ' + l.strip()[:200])
        vazio = vazio + 1 if 'NADA' in o else 0
        if vazio >= 2:
            break
        t, f = vm.desligar(3600)
        ini = time.time()
        vm = br.vm('on')
        vm.ligar()
        vm.agente(2700)
        reg.append([i + 1, 'REINICIOU | desligar %.0f s, ligar %.0f s' % (t, time.time() - ini)])
        diz('  ' + reg[-1][1])
        explorer(vm, 1800)
        try:
            c, o, e = vm.ps("$f=(Get-Date).AddMinutes(20); $k=0; while((Get-Date) -lt $f -and $k -lt 5){ $c=(Get-CimInstance Win32_Processor|Measure-Object LoadPercentage -Average).Average; if($c -lt 25){$k++}else{$k=0}; Start-Sleep 8 }; \"processador em $c%\"", 1700)
            diz('  ' + o.strip()[:100])
        except Exception as x:
            erro('acalmar ' + br.n, x)
            vm.agente(600)
        d['disco_da_vm_gb'] = round(os.stat(br.disco).st_blocks * 512 / 1e9, 1)
        diz('  disco da copia %.1f GB, livre no servidor %.1f GB' % (d['disco_da_vm_gb'], shutil.disk_usage(br.pasta).free / 1e9))
        salvar()
    return vm


def trocar_cpu():
    # O Windows 10 trava na partida em parte dos servidores AMD mais novos (EPYC 9V45).
    # So troca em plano que nao mede desempenho, porque o modelo muda os numeros.
    if RODADAS == 0 and 'AMD' in str(R['host'].get('cpu')) and not R.get('cpu_da_vm'):
        R['cpu_da_vm'] = 'EPYC-Milan'
        diz('processador da maquina virtual: EPYC-Milan daqui em diante')


def ligar(br, limite=420):
    for vez in range(3):
        vm = br.vm('on')
        vm.ligar()
        try:
            vm.agente(limite)
            return vm
        except TimeoutError:
            R.setdefault('parou_ao_ligar', []).append(br.n)
            diz('%s: parou antes de entrar no Windows; ligando de novo' % br.n)
            vm.matar()
            trocar_cpu()
    raise TimeoutError('a máquina não passou da inicialização em 3 tentativas')


def aplicar(br):
    vm = None
    d = R['bracos'].setdefault(br.n, {})
    try:
        vm = ligar(br)
        explorer(vm)
        ini = time.time()
        for i, p in enumerate(br.b.get('passos', [])):
            diz('%s: passo %d %s' % (br.n, i + 1, p.get('script') or p.get('acao')))
            if p.get('acao') == 'reiniciar':
                vm.desligar(600)
                vm = ligar(br, 900)
                explorer(vm, 600)
                time.sleep(p.get('depois', 60))
                continue
            if p.get('acao') == 'atualizar':
                estado(vm, br, 'antes_da_atualizacao')
                vm = atualizar(vm, br, d)
                continue
            if p.get('acao') == 'janela':
                try:
                    (janelas if p.get('dois') else janela)(vm, br, d)
                except Exception as e:
                    erro('janela ' + br.n, e)
                    traceback.print_exc()
                continue
            if p.get('acao') == 'esperar':
                time.sleep(p['s'])
                continue
            a = '-File C:\\trat\\tratamentos\\%s%s' % (p['script'], (' ' + p['args']) if p.get('args') else '')
            envelope = ("Start-Transcript C:\\lab\\trat%d.log | Out-Null\n$ErrorActionPreference='Continue'\n$t=Get-Date\ntry { & 'C:\\trat\\tratamentos\\%s' %s } catch { \"FALHA: $_\"; $_.ScriptStackTrace }\n"
                        "\"codigo $LASTEXITCODE em $([int]((Get-Date)-$t).TotalSeconds)s\"\nStop-Transcript | Out-Null\n'fim' | Set-Content C:\\lab\\trat%d.fim\n") % (i, p['script'], p.get('args', ''), i)
            vm.gravar('C:\\lab\\envelope.ps1', '\ufeff' + envelope)
            if p.get('como') == 'sistema':
                vm.rodar('powershell.exe', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', 'C:\\lab\\envelope.ps1'], p.get('limite', 1800))
                ok = True
            else:
                ok = como_usuario(vm, 'powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\\lab\\envelope.ps1', 'C:\\lab\\trat%d.fim' % i, p.get('limite', 1800), True)
            vm.foto('trat%d' % i)
            shutil.copy('%s/trat%d.png' % (br.pasta, i), '%s/%s_passo%d.png' % (SAIDA, br.n, i + 1))
            d['passo%d_terminou' % (i + 1)] = ok
            try:
                b = vm.ler('C:\\lab\\trat%d.log' % i)
                open('%s/%s_passo%d.log' % (SAIDA, br.n, i + 1), 'wb').write(b[-2000000:])
                diz('  terminou=%s, fim do log: %s' % (ok, b[-350:].decode('utf-8', 'replace').replace('\r', '').replace('\n', ' / ')))
                falhas = [l for l in b.decode('utf-8', 'replace').splitlines() if l.startswith('FALHA')]
                if re.search(r'(?m)^HKEY_[^:]+ : .+ = ', b.decode('utf-8', 'replace')): d['conferido_no_registro'] = True
            except Exception as e:
                erro('log %s' % br.n, e)
                falhas = []
            if falhas:
                d['falhas'] = d.get('falhas', []) + falhas[:40]
                erro('%s passo %d' % (br.n, i + 1), RuntimeError('%d falhas, a primeira: %s' % (len(falhas), falhas[0][:300])))
                if p['script'] == 'micro.ps1': raise RuntimeError('o ajuste não foi aplicado')
        d['aplicar_s'] = round(time.time() - ini)
        if not br.b.get('passos'):
            time.sleep(plano.get('espera_controle_s', 300))
        vm.desligar(900)
        vm = ligar(br, 900)
        explorer(vm, 600)
        time.sleep(plano.get('assentar_s', 240))
        estado(vm, br, 'depois')
        antes, agora = estados.ler(SAIDA + '/estado_comum_original.json'), estados.ler('%s/estado_%s_depois.json' % (SAIDA, br.n))
        if antes and agora:
            x = estados.mudancas(antes, agora)
            if br is not lista[0]: x = {k: v for k, v in x.items() if (k, v[1]) not in NATURAIS}
            else: NATURAIS.update((k, v[1]) for k, v in x.items())
            d['mudou'] = len(x)
            diz('%s: %d mudanças em relação ao original' % (br.n, len(x)))
            if not x and not d.get('conferido_no_registro') and any(p.get('script') for p in br.b.get('passos', [])): raise RuntimeError('o tratamento não mudou nada')
        vm.foto('depois')
        shutil.copy(br.pasta + '/depois.png', '%s/%s_depois.png' % (SAIDA, br.n))
        d['desligar_s'] = vm.desligar(600)[0]
        d['ok'] = True
    except Exception as e:
        erro('aplicar ' + br.n, e)
        traceback.print_exc()
        try:
            vm.foto('falha')
            shutil.copy(br.pasta + '/falha.png', '%s/%s_falha.png' % (SAIDA, br.n))
        except Exception:
            pass
        if vm: vm.matar()
        d['ok'] = False
    salvar()


def jogos(br):
    vm = None
    r = R.setdefault('jogos', {}).setdefault(br.n, {})
    try:
        vm = ligar(br)
        explorer(vm)
        time.sleep(90)
        vm.rodar('powershell.exe', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', 'C:\\trat\\bin\\jogos.ps1', 'C:\\lab\\jogos1.json'], 600)
        r.update(json_do_guest(vm, 'C:\\lab\\jogos1.json'))
        ok = como_usuario(vm, 'powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\\trat\\bin\\jogos.ps1 C:\\lab\\jogos2.json -Janela', 'C:\\lab\\jogos2.json', 600)
        r.update(json_do_guest(vm, 'C:\\lab\\jogos2.json') if ok else {'erro_janela': 'nao terminou'})
        diz('jogos %s: %s' % (br.n, json.dumps(r, ensure_ascii=False)[:1500]))
        vm.foto('jogos')
        shutil.copy(br.pasta + '/jogos.png', '%s/%s_jogos.png' % (SAIDA, br.n))
        vm.desligar(600)
    except Exception as e:
        erro('jogos ' + br.n, e)
        if vm: vm.matar()
    salvar()


def loja(br):
    for vez in (1, 2):
        vm = None
        try:
            vm = ligar(br)
            explorer(vm)
            time.sleep(90)
            ok = como_usuario(vm, 'powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\\trat\\bin\\loja.ps1 C:\\lab\\loja.json', 'C:\\lab\\loja.json', 700)
            r = json_do_guest(vm, 'C:\\lab\\loja.json') if ok else 'nao terminou'
            R.setdefault('loja', {}).setdefault(br.n, []).append(r)
            diz('loja %s: %s' % (br.n, json.dumps(r, ensure_ascii=False)[:900]))
            vm.foto('loja')
            shutil.copy(br.pasta + '/loja.png', '%s/%s_loja_%d.png' % (SAIDA, br.n, vez))
            vm.desligar(600)
        except Exception as e:
            erro('loja ' + br.n, e)
            if vm: vm.matar()
        salvar()


def pesquisar(vm, br):
    for palavra in plano['busca']:
        vm.tecla('esc')
        time.sleep(2)
        vm.tecla('meta_l')
        time.sleep(6)
        for k in palavra:
            vm.tecla(k)
            time.sleep(0.4)
        time.sleep(12)
        vm.foto('busca')
        shutil.copy(br.pasta + '/busca.png', '%s/%s_busca_%s.png' % (SAIDA, br.n, palavra))
        c, o, e = vm.ps("@(Get-Process msedgewebview2 -ErrorAction SilentlyContinue).Count", 60)
        R['saude'][br.n]['webview_ao_buscar_' + palavra] = o.strip()
        vm.tecla('esc')
        time.sleep(2)
        vm.tecla('esc')


def alvos(vm):
    ok = como_usuario(vm, 'powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File C:\\trat\\bin\\alvos.ps1 C:\\lab\\alvos.json', 'C:\\lab\\alvos.json', 180, True)
    x = json_do_guest(vm, 'C:\\lab\\alvos.json') if ok else []
    return x if isinstance(x, list) else ([] if 'erro' in x else [x])


def janela(vm, br, d):
    reg = d.setdefault('janela', [])
    conta = [0]

    def foto(nome):
        conta[0] += 1
        vm.foto('j')
        shutil.copy(br.pasta + '/j.png', '%s/%s_janela_%02d_%s.png' % (SAIDA, br.n, conta[0], nome))

    def anotar(*t):
        reg.append(list(t))
        diz('  janela: %s' % ' | '.join(str(x)[:300] for x in t))
        salvar()

    def achar(padrao, l=None):
        for a in (alvos(vm) if l is None else l):
            if re.match(padrao, a.get('nome') or '') and a['w'] > 0 and a['h'] > 0 and not a.get('fora'): return a

    def clicar(padrao, espera=2.0):
        a = achar(padrao)
        anotar('clique', padrao, a and [a['nome'], a['tipo'], a['x'], a['y'], a['w'], a['h'], a['ativo']])
        if not a: return False
        vm.clicar(a['x'] + a['w'] / 2, a['y'] + a['h'] / 2)
        time.sleep(espera)
        return True

    def aguardar(prefixos, limite):
        ini = time.time()
        while time.time() - ini < limite:
            l = alvos(vm)
            for p in prefixos:
                a = achar(p, l)
                if a:
                    anotar('apareceu', a['nome'], '%.0f s' % (time.time() - ini))
                    return l
            time.sleep(5)
        anotar('NAO APARECEU', prefixos, limite)
        return None

    def servico(nome):
        c, o, e = vm.ps("$k='HKLM:\\SYSTEM\\CurrentControlSet\\Services\\%s'; $a=Get-Acl $k; \"Start $((Get-ItemProperty $k).Start) | $((Get-Service %s).Status) | protegida $($a.AreAccessRulesProtected)\"" % (nome, nome), 90)
        anotar('servico ' + nome, o.strip())

    como_usuario(vm, 'cmd.exe /c C:\\trat\\tratamentos\\3-so-jogos.bat', 'C:\\lab\\nao-existe.txt', 1, True)
    time.sleep(20)
    l = aguardar(['Já marquei'], 300)
    foto('inicio')
    if not l: return
    d['janela_alvos'] = [[a['nome'], a['tipo'], a['x'], a['y'], a['w'], a['h'], a.get('fora')] for a in l][:400]
    fim = r'( \(\d+\))?$'
    for nome in ('Segundo plano', 'Abre com o Windows', 'Propaganda', 'Avisos e janelas', 'Telemetria', 'Serviços', 'Aplicativos', 'Barra e menus', 'Atualizações e segurança', 'Desempenho'):
        clicar(nome + fim, 1.5)
        foto('aba_' + re.sub(r'\W+', '_', nome.lower()).strip('_'))
    clicar('APLICAR TUDO')
    foto('pergunta_aplicar')
    vm.tecla('ret')
    time.sleep(75)
    foto('aplicando')
    aguardar(['Mudei agora'], 2400)
    time.sleep(3)
    foto('aplicou')
    servico('wuauserv')
    clicar('LIGAR ATUALIZAÇÕES')
    foto('pergunta_ligar')
    vm.tecla('ret')
    aguardar(['Atualizações ligadas'], 120)
    time.sleep(8)
    foto('ligou')
    servico('wuauserv')
    vm.ps("Get-Process SystemSettings -ErrorAction SilentlyContinue | Stop-Process -Force", 60)
    do_usuario = "$s=(Get-CimInstance Win32_UserProfile | Where-Object { $_.LocalPath -like '*\\lab' }).SID; $k=\"Registry::HKEY_USERS\\$s\\Software\\Microsoft\\Windows\\CurrentVersion\\Explorer\\Advanced\"; "
    c, o, e = vm.ps(do_usuario + "\"antes: $((Get-ItemProperty $k).HideFileExt)\"; Set-ItemProperty $k HideFileExt 1; \"simulei a volta: $((Get-ItemProperty $k).HideFileExt)\"", 60)
    anotar('registro', o.strip())
    clicar('TRAVAR ATUALIZAÇÕES')
    foto('pergunta_travar')
    vm.tecla('ret')
    aguardar(['Atualizações travadas'], 120)
    time.sleep(3)
    foto('travou')
    servico('wuauserv')
    vm.tecla('ret')
    aguardar(['Mudei agora: 1'], 300)
    foto('aplicou_o_que_voltou')
    c, o, e = vm.ps(do_usuario + "\"depois: $((Get-ItemProperty $k).HideFileExt)\"", 60)
    anotar('registro', o.strip())
    clicar('Avisos e janelas' + fim)
    a = next((x for x in alvos(vm) if not x.get('nome') and x['w'] > 900 and 120 < x['h'] < 450 and x['y'] > 200), None)
    anotar('lista', a and [a['x'], a['y'], a['w'], a['h']])
    if a:
        vm.clicar(a['x'] + 11, a['y'] + 12 + 3 * 22)
        time.sleep(1)
        foto('marcou_uma')
        clicar('Reativar marcados')
        foto('pergunta_reativar')
        vm.tecla('ret')
        aguardar(['Voltei ao normal'], 120)
        foto('reativou')
        c, o, e = vm.ps("$s=(Get-CimInstance Win32_UserProfile | Where-Object { $_.LocalPath -like '*\\lab' }).SID; \"som: $((Get-ItemProperty \"Registry::HKEY_USERS\\$s\\Software\\Microsoft\\Multimedia\\Audio\").UserDuckingPreference)\"", 60)
        anotar('registro', o.strip())
    clicar('DESFAZER TUDO')
    foto('pergunta_desfazer')
    vm.tecla('n')
    aguardar(['Voltou ao que era'], 1200)
    time.sleep(3)
    foto('desfez')
    servico('wuauserv')
    vm.tecla_junto(['alt', 'f4'])
    time.sleep(3)
    foto('fechar')
    vm.tecla('n')
    time.sleep(5)
    foto('fechou')
    c, o, e = vm.ps("Get-ChildItem C:\\backup-so-jogos | ForEach-Object { $_.Name }; (Get-ChildItem C:\\backup-so-jogos\\relatorio-*.txt | Sort-Object LastWriteTime | ForEach-Object { \"##### $($_.Name)\"; Get-Content $_.FullName -Encoding UTF8 }) -join \"`n\"", 120)
    open('%s/%s_janela_relatorios.log' % (SAIDA, br.n), 'w').write(o)


def janelas(vm, br, d):
    reg = d.setdefault('janela', [])
    conta = [0]

    def foto(nome):
        conta[0] += 1
        vm.foto('j')
        shutil.copy(br.pasta + '/j.png', '%s/%s_janela_%02d_%s.png' % (SAIDA, br.n, conta[0], nome))

    def anotar(*t):
        reg.append(list(t))
        diz('  janela: %s' % ' | '.join(str(x)[:300] for x in t))
        salvar()

    def achar(padrao, l=None):
        for a in (alvos(vm) if l is None else l):
            if re.match(padrao, a.get('nome') or '') and a['w'] > 0 and a['h'] > 0 and not a.get('fora'): return a

    def clicar(padrao, espera=2.0):
        a = achar(padrao)
        anotar('clique', padrao, a and [a['nome'], a['tipo'], a['x'], a['y'], a['w'], a['h'], a['ativo']])
        if not a: return False
        vm.clicar(a['x'] + a['w'] / 2, a['y'] + a['h'] / 2)
        time.sleep(espera)
        return True

    def aguardar(prefixos, limite):
        ini = time.time()
        while time.time() - ini < limite:
            l = alvos(vm)
            for p in prefixos:
                a = achar(p, l)
                if a:
                    anotar('apareceu', a['nome'], '%.0f s' % (time.time() - ini))
                    return l
            time.sleep(5)
        anotar('NAO APARECEU', prefixos, limite)
        return None

    def servico(nome):
        c, o, e = vm.ps("$k='HKLM:\\SYSTEM\\CurrentControlSet\\Services\\%s'; $a=Get-Acl $k; \"Start $((Get-ItemProperty $k).Start) | $((Get-Service %s).Status) | protegida $($a.AreAccessRulesProtected)\"" % (nome, nome), 90)
        anotar('servico ' + nome, o.strip())

    do_usuario = "$s=(Get-CimInstance Win32_UserProfile | Where-Object { $_.LocalPath -like '*\\lab' }).SID; $u=\"Registry::HKEY_USERS\\$s\"; $k=\"$u\\Software\\Microsoft\\Windows\\CurrentVersion\\Explorer\\Advanced\"; "

    def registro(comando):
        c, o, e = vm.ps(do_usuario + comando, 90)
        anotar('registro', o.strip())

    def abrir(arquivo):
        como_usuario(vm, 'cmd.exe /c C:\\trat\\tratamentos\\' + arquivo, 'C:\\lab\\nao-existe.txt', 1, True)
        time.sleep(20)

    abrir('1-aplicar.bat')
    foto('aplicar_comeco')
    for i in range(6):
        time.sleep(18)
        foto('aplicar_%d' % i)
    l = aguardar(['Terminei'], 2400)
    time.sleep(3)
    foto('aplicar_fim')
    if l: d['janela_aplicar'] = [[a['nome'], a['tipo'], a['x'], a['y'], a['w'], a['h'], a.get('fora')] for a in l][:300]
    clicar('Fechar$', 5)
    foto('aplicar_fechou')
    abrir('2-desfazer.bat')
    l = aguardar(['Marque o que você quer de volta'], 300)
    foto('desfazer_comeco')
    if not l: return
    d['janela_desfazer'] = [[a['nome'], a['tipo'], a['x'], a['y'], a['w'], a['h'], a.get('fora')] for a in l][:400]
    fim = r'( \(\d+\))?$'
    abas = ('Desempenho', 'Segundo plano', 'Abre com o Windows', 'Propaganda', 'Avisos e janelas', 'Telemetria', 'Permissões', 'Serviços', 'Aplicativos', 'Edge', 'Conta e nuvem', 'Barra e menus', 'Sistema', 'Atualizações e segurança')
    for n, nome in enumerate(abas, 1):
        clicar('%d\\. %s%s' % (n, nome, fim), 1.5)
        foto('aba_%02d' % n)
    servico('wuauserv')
    clicar('LIGAR ATUALIZAÇÕES')
    foto('pergunta_ligar')
    vm.tecla('ret')
    aguardar(['Atualizações ligadas'], 120)
    time.sleep(8)
    foto('ligou')
    servico('wuauserv')
    vm.ps("Get-Process SystemSettings -ErrorAction SilentlyContinue | Stop-Process -Force", 60)
    registro("\"antes: $((Get-ItemProperty $k).HideFileExt)\"; Set-ItemProperty $k HideFileExt 1; \"simulei a volta: $((Get-ItemProperty $k).HideFileExt)\"")
    clicar('TRAVAR ATUALIZAÇÕES')
    foto('pergunta_travar')
    vm.tecla('ret')
    aguardar(['Atualizações travadas'], 120)
    time.sleep(3)
    foto('travou')
    servico('wuauserv')
    vm.tecla('ret')
    aguardar(['Mudei agora: 1'], 300)
    foto('aplicou_o_que_voltou')
    registro("\"depois: $((Get-ItemProperty $k).HideFileExt)\"")
    clicar('5\\. Avisos e janelas' + fim)
    a = next((x for x in alvos(vm) if not x.get('nome') and x['w'] > 900 and 120 < x['h'] < 450 and x['y'] > 200), None)
    anotar('lista', a and [a['x'], a['y'], a['w'], a['h']])
    if a:
        vm.clicar(a['x'] + 11, a['y'] + 12 + 3 * 22)
        time.sleep(1)
        foto('marcou_uma')
        clicar('DESFAZER MARCADOS')
        foto('pergunta_desfazer_uma')
        vm.tecla('ret')
        aguardar(['Voltei ao normal: 1'], 120)
        time.sleep(2)
        foto('desfez_uma')
        registro("\"som: $((Get-ItemProperty \"$u\\Software\\Microsoft\\Multimedia\\Audio\").UserDuckingPreference)\"")
        vm.clicar(a['x'] + 11, a['y'] + 12 + 3 * 22)
        time.sleep(1)
        clicar('APLICAR MARCADOS')
        foto('pergunta_aplicar_uma')
        vm.tecla('ret')
        aguardar(['Mudei agora: 1'], 120)
        time.sleep(2)
        foto('aplicou_uma')
        registro("\"som: $((Get-ItemProperty \"$u\\Software\\Microsoft\\Multimedia\\Audio\").UserDuckingPreference)\"")
    clicar('12\\. Barra e menus' + fim)
    clicar('DESFAZER A ABA 12')
    foto('pergunta_desfazer_aba')
    vm.tecla('ret')
    aguardar(['Voltei ao normal: [23]'], 120)
    time.sleep(2)
    foto('desfez_aba')
    registro("\"extensoes: $((Get-ItemProperty $k).HideFileExt)\"")
    clicar('DESFAZER TUDO')
    foto('pergunta_desfazer_tudo')
    vm.tecla('n')
    aguardar(['Voltou ao que era'], 1200)
    time.sleep(3)
    foto('desfez_tudo')
    servico('wuauserv')
    vm.tecla_junto(['alt', 'f4'])
    time.sleep(3)
    foto('fechar')
    vm.tecla('n')
    time.sleep(5)
    foto('fechou')
    c, o, e = vm.ps("Get-ChildItem C:\\backup-jogos | ForEach-Object { $_.Name }; (Get-ChildItem C:\\backup-jogos\\relatorio-*.txt | Sort-Object LastWriteTime | ForEach-Object { \"##### $($_.Name)\"; Get-Content $_.FullName -Encoding UTF8 }) -join \"`n\"; Get-Content C:\\backup-jogos\\erros-internos.txt -ErrorAction SilentlyContinue", 120)
    open('%s/%s_janela_relatorios.log' % (SAIDA, br.n), 'w').write(o)


def saude(br, quais=None):
    q = plano.get('saude')
    if quais is None and isinstance(q, list):
        for x in q: saude(br, x)
        return
    if (quais or q) == 'jogos': return jogos(br)
    if (quais or q) == 'loja': return loja(br)
    vm = br.vm('on')
    vm.ligar()
    try:
        vm.agente(420)
        explorer(vm)
        time.sleep(90)
        c, o, e = vm.rodar('powershell.exe', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', 'C:\\trat\\bin\\saude.ps1', 'C:\\lab\\saude.json'], 2400)
        R['saude'][br.n] = json_do_guest(vm, 'C:\\lab\\saude.json')
        ok = como_usuario(vm, 'powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\\trat\\bin\\abrir.ps1 C:\\lab\\abrir.json', 'C:\\lab\\abrir.json', 420)
        R['saude'][br.n]['programas'] = json_do_guest(vm, 'C:\\lab\\abrir.json') if ok else {'erro': 'nao terminou'}
        vm.foto('saude')
        shutil.copy(br.pasta + '/saude.png', '%s/%s_saude.png' % (SAIDA, br.n))
        if plano.get('busca'): pesquisar(vm, br)
        estado(vm, br, 'fim')
        vm.desligar(600)
    except Exception as e:
        erro('saude ' + br.n, e)
        vm.matar()
    salvar()


def preparar():
    for vez in range(4):
        if os.path.exists(comum.disco): os.remove(comum.disco)
        derivar(BASE + '/base.qcow2', comum.disco)
        copiar(BASE + '/vars.fd', comum.vars)
        vm = comum.vm('on')
        vm.ligar()
        try:
            vm.agente(420)
            break
        except TimeoutError:
            R.setdefault('parou_ao_ligar', []).append('comum')
            diz('comum: parou antes de entrar no Windows; ligando de novo')
            vm.matar()
            trocar_cpu()
            if vez == 3: raise
    diz('comum: agente respondeu')
    explorer(vm)
    copiar_ferramentas(vm)
    for p in plano.get('preparo', []):
        diz('preparo: ' + p['script'])
        c, o, e = vm.rodar('powershell.exe', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', 'C:\\trat\\tratamentos\\' + p['script']] + p.get('args', '').split(), p.get('limite', 3600))
        diz('  %s | %s' % (o.strip()[-1200:], e.strip()[-300:]))
        if p.get('reiniciar'):
            vm.desligar(1800)
            vm = comum.vm('on')
            vm.ligar()
            vm.agente(1800)
            explorer(vm, 600)
            time.sleep(60)
    return vm


comum = Braco({'nome': 'comum'})
vm = preparar()
ocioso = int(plano.get('ocioso_s', 1500))
try:
    c, o, e = vm.ps("$p=Start-Process rundll32.exe 'advapi32.dll,ProcessIdleTasks' -PassThru; $p.WaitForExit(%d)" % (ocioso * 1000), ocioso + 90)
    diz('manutencao ociosa terminou: %s' % o.strip())
    R['manutencao_terminou'] = o.strip()
except Exception as e:
    erro('manutencao', e)
    try:
        vm.agente(180)
        vm.ps("'ok'", 120)
    except Exception as e:
        erro('refazendo a imagem comum sem a manutencao', e)
        vm.matar()
        os.remove(comum.disco)
        vm = preparar()
time.sleep(plano.get('assentar_s', 240))
estado(vm, comum, 'original')
diz('comum: desligou em %.1fs' % vm.desligar(600)[0])
lista = []
for b in bracos:
    br = Braco(b)
    derivar(comum.disco, br.disco)
    copiar(comum.vars, br.vars)
    lista.append(br)
for br in lista:
    for vez in range(3):
        antes_erros = len(R['erros'])
        aplicar(br)
        if R['bracos'][br.n].get('ok') or time.time() > LIMITE - 7200: break
        if not any(re.search('TimeoutError|ConnectionError|OSError|BrokenPipe', x[1]) for x in R['erros'][antes_erros:]): break
        diz('%s: o canal com a máquina parou; refazendo a cópia do zero' % br.n)
        R.setdefault('refeitos', []).append([br.n, R['bracos'].pop(br.n), R['erros'][antes_erros:]])
        del R['erros'][antes_erros:]
        os.remove(br.disco)
        derivar(comum.disco, br.disco)
        copiar(comum.vars, br.vars)
        salvar()
    if RODADAS: continue
    if plano.get('saude', True) and R['bracos'].get(br.n, {}).get('ok') and time.time() < LIMITE - 600:
        saude(br)
    os.remove(br.disco)
    diz('livre no servidor: %.1f GB' % (shutil.disk_usage(br.pasta).free / 1e9))
vivos = [b for b in lista if R['bracos'].get(b.n, {}).get('ok')]
for r in range(1, RODADAS + 1):
    ordem = vivos[(r - 1) % len(vivos):] + vivos[:(r - 1) % len(vivos)]
    for br in ordem:
        if time.time() > LIMITE - 1500:
            diz('tempo acabando, parando as medidas')
            break
        vm = br.vm('tap')
        try:
            vm.ligar()
            medir(vm, br, r)
        except Exception as e:
            erro('medir %s r%d' % (br.n, r), e)
            traceback.print_exc()
            vm.matar()
if RODADAS and plano.get('saude', True):
    for br in vivos:
        if time.time() < LIMITE - 600:
            saude(br)
R['fim'] = time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime())
salvar()
for br in vivos:
    v = [m['repouso'].get('ram_uso_mb') for m in R['medidas'] if m['braco'] == br.n and m.get('repouso', {}).get('ram_uso_mb')]
    if len(v) > 1:
        diz('%s RAM media %.0f MB (dp %.0f, n %d)' % (br.n, statistics.mean(v), statistics.stdev(v), len(v)))
