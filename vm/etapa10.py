import json
import os
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lab import VM, copiar, derivar

base, trab, saida = sys.argv[1], sys.argv[2], sys.argv[3]
raiz = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.makedirs(trab + '/ferr', exist_ok=True)
os.makedirs(saida, exist_ok=True)
t0 = time.time()


def diz(t):
    print('[%6.0fs] %s' % (time.time() - t0, t), flush=True)


subprocess.run('cd "%s" && zip -qr "%s/ferr/f.zip" local biblioteca testes/etapa10.ps1' % (raiz, trab), shell=True, check=True)
subprocess.run(['xorriso', '-as', 'mkisofs', '-quiet', '-J', '-R', '-V', 'FERRAMENTAS', '-o', trab + '/ferr.iso', trab + '/ferr'], check=True)
derivar(base + '/base.qcow2', trab + '/e10.qcow2')
copiar(base + '/vars.fd', trab + '/e10.fd')
vm = VM(trab + '/e10.qcow2', trab + '/e10.fd', trab + '/e10', [trab + '/ferr.iso'])
vm.ligar()
diz('agente em %.0fs' % vm.agente(600))
time.sleep(90)
c, o, e = vm.ps("$d=(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=5'|Where-Object VolumeName -like 'FERR*'|Select-Object -First 1).DeviceID; New-Item -ItemType Directory -Force C:\\lab|Out-Null; Add-Type -AssemblyName System.IO.Compression.FileSystem; [IO.Compression.ZipFile]::ExtractToDirectory(\"$d\\f.zip\",'C:\\trat'); (Get-ChildItem C:\\trat -Recurse -File).Count", 300)
diz('arquivos: %s %s' % (o.strip(), e.strip()[:300]))
c, o, e = vm.ps("schtasks /create /tn LAB_E10 /tr 'powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\\trat\\testes\\etapa10.ps1' /sc once /st 00:00 /sd 01/01/2030 /ru lab /it /rl highest /f; schtasks /run /tn LAB_E10", 90)
diz('tarefa: %s %s' % (o.strip()[:200], e.strip()[:300]))
fim = time.time() + 3000
n = 0
while time.time() < fim:
    time.sleep(15)
    n += 1
    if n % 4 == 0:
        vm.foto('e10_%03d' % n)
        try:
            j = json.loads(vm.ler('C:\\lab\\e10\\etapa10.json').decode('utf-8-sig', 'replace'))
            diz('passos: %s' % {k: v['ok'] for k, v in j.items()})
        except Exception as x:
            diz('ainda sem resultado: %s' % str(x)[:120])
    c, o, e = vm.ps("Test-Path C:\\lab\\e10\\fim.txt", 60)
    if 'True' in o:
        break
vm.foto('e10_fim')
for a in ('etapa10.json', 'registro.log', 'sensores.csv', 'saida.txt', 'medidas\\antes-01.csv', 'medidas\\antes-01.json'):
    try:
        open(saida + '/' + a.split('\\')[-1], 'wb').write(vm.ler('C:\\lab\\e10\\' + a))
    except Exception as x:
        diz('%s: %s' % (a, str(x)[:200]))
subprocess.run('cp %s/e10/*.png %s/' % (trab, saida), shell=True)
diz('desligou em %.0fs' % vm.desligar()[0])
