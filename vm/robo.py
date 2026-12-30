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

win, base, trab, saida, fase = sys.argv[1:6]
raiz = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.makedirs(saida, exist_ok=True)
os.makedirs(trab, exist_ok=True)
t0 = time.time()
R = {'win': win, 'fase': fase, 'inicio': time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime()), 'passos': [], 'falhas': []}
conta = [0]


def diz(t):
    print('[%6.0fs] %s' % (time.time() - t0, t), flush=True)


def salvar():
    json.dump(R, open(saida + '/resultado.json', 'w'), indent=1, ensure_ascii=False)


def anotar(nome, valor, certo=None):
    R['passos'].append([nome, valor, certo])
    if certo is False: R['falhas'].append([nome, valor])
    diz('%s %s: %s' % ({True: 'OK   ', False: 'FALHA', None: '     '}[certo], nome, str(valor)[:900]))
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
