import base64
import json
import os
import shutil
import socket
import subprocess
import time


class Canal:
    def __init__(self, caminho):
        self.caminho = caminho
        self.s = None
        self.buf = b''

    def abrir(self, limite=30):
        fim = time.time() + limite
        while True:
            try:
                self.s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
                self.s.connect(self.caminho)
                self.buf = b''
                return
            except OSError:
                if time.time() > fim:
                    raise
                time.sleep(0.3)

    def linha(self, limite):
        fim = time.time() + limite
        while b'\n' not in self.buf:
            r = fim - time.time()
            if r <= 0:
                raise TimeoutError('sem resposta em ' + self.caminho)
            self.s.settimeout(r)
            try:
                d = self.s.recv(65536)
            except socket.timeout:
                raise TimeoutError('sem resposta em ' + self.caminho)
            if not d:
                raise ConnectionError('canal fechado')
            self.buf += d
        l, self.buf = self.buf.split(b'\n', 1)
        return l.strip(b'\xff\r\n ')


class VM:
    def __init__(self, disco, vars_, pasta, isos=(), rede='on', memoria=8192, cpus=4, cpu=None):
        self.disco, self.vars, self.pasta = disco, vars_, pasta
        self.isos, self.rede, self.memoria, self.cpus = list(isos), rede, memoria, cpus
        self.cpu = cpu or 'host,migratable=off'
        self.p = None
        self.ini = None
        self.n = 0
        os.makedirs(pasta, exist_ok=True)

    def ligar(self):
        for x in ('qmp.sock', 'qga.sock'):
            if os.path.exists(self.pasta + '/' + x):
                os.remove(self.pasta + '/' + x)
        c = ['qemu-system-x86_64', '-name', 'lab', '-machine', 'q35,accel=kvm,smm=off', '-cpu',
             self.cpu + ',hv_relaxed,hv_vapic,hv_spinlocks=0x1fff,hv_vpindex,hv_runtime,hv_synic,hv_stimer,hv_frequencies,hv_time,hv_reset',
             '-smp', '%d,sockets=1,cores=%d,threads=1' % (self.cpus, self.cpus), '-m', str(self.memoria),
             '-rtc', 'base=utc,driftfix=slew', '-global', 'kvm-pit.lost_tick_policy=delay',
             '-drive', 'if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd',
             '-drive', 'if=pflash,format=raw,file=' + self.vars,
             '-drive', 'if=none,id=d0,file=%s,format=qcow2,cache=unsafe,aio=threads,discard=unmap,detect-zeroes=unmap' % self.disco,
             '-device', 'nvme,drive=d0,serial=LAB0001,bootindex=1',
             '-device', 'ich9-ahci,id=ahci', '-device', 'e1000e,netdev=n0,mac=52:54:00:12:34:56',
             '-netdev', 'tap,id=n0,ifname=tap0,script=no,downscript=no' if self.rede == 'tap' else 'user,id=n0' + (',restrict=on' if self.rede == 'restrita' else ''),
             '-device', 'virtio-serial-pci', '-chardev', 'socket,path=%s/qga.sock,server=on,wait=off,id=qga0' % self.pasta,
             '-device', 'virtserialport,chardev=qga0,name=org.qemu.guest_agent.0',
             '-qmp', 'unix:%s/qmp.sock,server=on,wait=off' % self.pasta,
             '-audiodev', 'none,id=a0', '-device', 'intel-hda', '-device', 'hda-duplex,audiodev=a0',
             '-device', 'qemu-xhci', '-device', 'usb-tablet', '-device', 'VGA,vgamem_mb=32', '-display', 'none',
             '-monitor', 'none', '-serial', 'none']
        for i, iso in enumerate(self.isos):
            c += ['-drive', 'if=none,id=cd%d,media=cdrom,readonly=on,file=%s' % (i, iso), '-device', 'ide-cd,bus=ahci.%d,drive=cd%d%s' % (i, i, ',bootindex=2' if i == 0 else '')]
        self.ini = time.time()
        self.log = open(self.pasta + '/qemu.log', 'ab')
        self.p = subprocess.Popen(c, stdout=self.log, stderr=self.log)
        self.qmp = Canal(self.pasta + '/qmp.sock')
        self.qmp.abrir()
        self.qmp.linha(20)
        self.mon('qmp_capabilities')

    def mon(self, cmd, **a):
        d = {'execute': cmd}
        if a:
            d['arguments'] = a
        self.qmp.s.sendall(json.dumps(d).encode() + b'\n')
        while True:
            j = json.loads(self.qmp.linha(30))
            if 'return' in j or 'error' in j:
                return j

    def tecla(self, k='ret'):
        self.mon('send-key', keys=[{'type': 'qcode', 'data': k}])

    def tecla_junto(self, ks):
        self.mon('send-key', keys=[{'type': 'qcode', 'data': k} for k in ks])

    def mover(self, x, y, larg=1280, alt=800):
        self.mon('input-send-event', events=[{'type': 'abs', 'data': {'axis': 'x', 'value': int(x * 32767 / larg)}}, {'type': 'abs', 'data': {'axis': 'y', 'value': int(y * 32767 / alt)}}])

    def clicar(self, x, y, larg=1280, alt=800, botao='left'):
        self.mover(x, y, larg, alt)
        time.sleep(0.4)
        for baixo in (True, False):
            self.mon('input-send-event', events=[{'type': 'btn', 'data': {'button': botao, 'down': baixo}}])
            time.sleep(0.15)

    def foto(self, nome):
        arq = '%s/%s.png' % (self.pasta, nome)
        self.mon('screendump', filename=arq, format='png')
        return arq

    def vivo(self):
        return self.p.poll() is None

    def agente(self, limite):
        fim = time.time() + limite
        while time.time() < fim:
            if not self.vivo():
                raise RuntimeError('a VM desligou')
            try:
                self.ga = Canal(self.pasta + '/qga.sock')
                self.ga.abrir(5)
                n = int(time.time() * 1000) % 2000000000
                self.ga.s.sendall(b'\xff' + json.dumps({'execute': 'guest-sync-delimited', 'arguments': {'id': n}}).encode() + b'\n')
                f2 = time.time() + 5
                while time.time() < f2:
                    l = self.ga.linha(5)
                    if str(n).encode() in l:
                        return time.time() - self.ini
            except (TimeoutError, ConnectionError, OSError):
                try:
                    self.ga.s.close()
                except Exception:
                    pass
                time.sleep(1)
        raise TimeoutError('agente nao respondeu em %ds' % limite)

    def gx(self, cmd, limite=180, **a):
        d = {'execute': cmd}
        if a:
            d['arguments'] = a
        self.ga.s.sendall(json.dumps(d).encode() + b'\n')
        j = json.loads(self.ga.linha(limite))
        if 'error' in j:
            raise RuntimeError(str(j['error']))
        return j.get('return')

    def insistir(self, f):
        for vez in range(3):
            try: return f()
            except (TimeoutError, ConnectionError, OSError):
                if not self.vivo(): raise
                self.travou = getattr(self, 'travou', 0) + 1
                try: self.ga.s.close()
                except Exception: pass
                self.agente(600)
        return f()

    def rodar(self, prog, args, limite=600):
        pid = self.insistir(lambda: self.gx('guest-exec', path=prog, arg=args, **{'capture-output': True}))['pid']
        fim = time.time() + limite
        espera = 0.3
        while time.time() < fim:
            try:
                s = self.gx('guest-exec-status', pid=pid, limite=90)
            except (TimeoutError, ConnectionError, OSError):
                if time.time() > fim: raise
                self.travou = getattr(self, 'travou', 0) + 1
                try:
                    self.ga.s.close()
                except Exception:
                    pass
                self.agente(min(600, max(60, fim - time.time())))
                continue
            if s.get('exited'):
                o = base64.b64decode(s.get('out-data', '')).decode('utf-8', 'replace')
                e = base64.b64decode(s.get('err-data', '')).decode('utf-8', 'replace')
                return s.get('exitcode', -1), o, e
            time.sleep(espera)
            espera = min(espera * 1.5, 5)
        raise TimeoutError('comando passou de %ds: %s' % (limite, ' '.join(args)[:200]))

    def ps(self, codigo, limite=600):
        pre = "$ProgressPreference='SilentlyContinue';[Console]::OutputEncoding=[Text.UTF8Encoding]::new($false);"
        b = base64.b64encode((pre + codigo).encode('utf-16-le')).decode()
        if len(b) > 24000:
            self.gravar('C:\\lab\\cmd.ps1', '\ufeff' + pre + codigo)
            return self.rodar('powershell.exe', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', 'C:\\lab\\cmd.ps1'], limite)
        return self.rodar('powershell.exe', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-EncodedCommand', b], limite)

    def gravar(self, destino, dados):
        return self.insistir(lambda: self.gravar_uma_vez(destino, dados))

    def gravar_uma_vez(self, destino, dados):
        if isinstance(dados, str):
            dados = dados.encode('utf-8')
        h = self.gx('guest-file-open', path=destino, mode='wb')
        for i in range(0, len(dados), 48000):
            self.gx('guest-file-write', handle=h, **{'buf-b64': base64.b64encode(dados[i:i + 48000]).decode()})
        self.gx('guest-file-close', handle=h)

    def ler(self, origem):
        return self.insistir(lambda: self.ler_uma_vez(origem))

    def ler_uma_vez(self, origem):
        h = self.gx('guest-file-open', path=origem, mode='rb')
        o = b''
        while True:
            r = self.gx('guest-file-read', handle=h, count=1048576)
            o += base64.b64decode(r.get('buf-b64', ''))
            if r.get('eof') or not r.get('count'):
                break
        self.gx('guest-file-close', handle=h)
        return o

    def desligar(self, limite=240):
        t = time.time()
        try:
            self.ga.s.sendall(json.dumps({'execute': 'guest-shutdown', 'arguments': {'mode': 'powerdown'}}).encode() + b'\n')
        except Exception:
            self.mon('system_powerdown')
        while self.vivo() and time.time() - t < limite:
            time.sleep(0.1)
        forcado = False
        if self.vivo():
            forcado = True
            self.p.kill()
            self.p.wait()
        self.p.wait()
        return time.time() - t, forcado

    def matar(self):
        if self.p and self.vivo():
            self.p.kill()
            self.p.wait()


def derivar(base, destino):
    subprocess.run(['qemu-img', 'create', '-q', '-f', 'qcow2', '-F', 'qcow2', '-b', os.path.abspath(base), destino], check=True)


def copiar(a, b):
    shutil.copyfile(a, b)
