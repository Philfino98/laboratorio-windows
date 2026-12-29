import json
import os
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lab import VM, copiar, derivar

base, trab, saida, script, pasta, limite = sys.argv[1:7]
extras = [a for a in sys.argv[7:] if a.startswith('testes/')]
arquivos = [a for a in sys.argv[7:] if a not in extras]
raiz = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
nome = os.path.basename(script).rsplit('.', 1)[0]
os.makedirs(trab + '/ferr', exist_ok=True)
os.makedirs(saida, exist_ok=True)
t0 = time.time()


def diz(t):
    print('[%6.0fs] %s' % (time.time() - t0, t), flush=True)


subprocess.run('cd "%s" && zip -qr "%s/ferr/f.zip" local biblioteca %s' % (raiz, trab, ' '.join([script] + extras)), shell=True, check=True)
subprocess.run(['xorriso', '-as', 'mkisofs', '-quiet', '-J', '-R', '-V', 'FERRAMENTAS', '-o', trab + '/ferr.iso', trab + '/ferr'], check=True)
derivar(base + '/base.qcow2', trab + '/r.qcow2')
copiar(base + '/vars.fd', trab + '/r.fd')
vm = VM(trab + '/r.qcow2', trab + '/r.fd', trab + '/r', [trab + '/ferr.iso'])
vm.ligar()
diz('agente em %.0fs' % vm.agente(600))
time.sleep(90)
c, o, e = vm.ps("$d=(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=5'|Where-Object VolumeName -like 'FERR*'|Select-Object -First 1).DeviceID; New-Item -ItemType Directory -Force C:\\lab|Out-Null; Add-Type -AssemblyName System.IO.Compression.FileSystem; [IO.Compression.ZipFile]::ExtractToDirectory(\"$d\\f.zip\",'C:\\trat'); (Get-ChildItem C:\\trat -Recurse -File).Count", 300)
diz('arquivos: %s %s' % (o.strip(), e.strip()[:300]))
c, o, e = vm.ps("schtasks /create /tn LAB_ROT /tr 'powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\\trat\\%s' /sc once /st 00:00 /sd 01/01/2030 /ru lab /it /rl highest /f; schtasks /run /tn LAB_ROT" % script.replace('/', '\\'), 90)
diz('tarefa: %s %s' % (o.strip()[:200], e.strip()[:300]))
fim = time.time() + float(limite)
n = mudo = 0
while time.time() < fim:
    time.sleep(15)
    n += 1
    if n % 4 == 0:
        vm.foto('r_%03d' % n)
        try:
            b = vm.ler(pasta + '\\%s.json' % nome)
            j = json.loads(b.decode('utf-8-sig', 'replace'))
            open(saida + '/' + nome + '.json', 'wb').write(b)
            mudo = 0
            diz('passos: %s' % {k: (v['ok'], v['s']) for k, v in j.items()})
        except Exception as x:
            diz('ainda sem resultado: %s' % str(x)[:120])
    try:
        o = vm.ps("(Test-Path '%s\\fim.txt'); (Get-ScheduledTask LAB_ROT).State" % pasta, 60)[1]
        if 'True' in o or (n > 4 and 'Ready' in o):
            break
        mudo = 0
    except TimeoutError as x:
        mudo += 1
        diz(str(x)[:120])
        if mudo >= 5:
            diz('a VM parou de responder')
            break
vm.foto('r_fim')
for a in [nome + '.json', 'registro.log'] + arquivos:
    try:
        b = vm.ler(pasta + '\\' + a)
        open(saida + '/' + a.split('\\')[-1], 'wb').write(b)
    except Exception as x:
        diz('%s: %s' % (a, str(x)[:200]))
subprocess.run('cp %s/r/*.png %s/' % (trab, saida), shell=True)
diz('desligou em %.0fs' % vm.desligar()[0])
