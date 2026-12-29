import json
import os
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lab import VM, copiar

win, trab, saida = sys.argv[1], sys.argv[2], sys.argv[3]
ISO = {
    '11': 'https://software-static.download.prss.microsoft.com/dbazure/26300.9457.260913-1737.26h2_ge_release_svc_refresh_CLIENTENTERPRISEEVAL_OEMRET_x64FRE_en-us.iso',
    '10': 'https://software-static.download.prss.microsoft.com/dbazure/988969d5-f34g-4e03-ac9d-1f9786c66750/19045.2006.220908-0225.22h2_release_svc_refresh_CLIENTENTERPRISEEVAL_OEMRET_x64FRE_en-us.iso',
}[win]
VIRTIO = 'https://fedorapeople.org/groups/virt/virtio-win/direct-downloads/stable-virtio/virtio-win.iso'
aqui = os.path.dirname(os.path.abspath(__file__))
os.makedirs(trab, exist_ok=True)
os.makedirs(saida, exist_ok=True)
t0 = time.time()
reg = {'windows': win, 'iso': ISO, 'etapas': []}


def diz(t):
    print('[%6.0fs] %s' % (time.time() - t0, t), flush=True)
    reg['etapas'].append([round(time.time() - t0), t])


def baixar(u, d):
    if not os.path.exists(d):
        subprocess.run(['curl', '-sSfL', '--retry', '5', '--retry-delay', '10', '-o', d, u], check=True)
    diz('%s: %.2f GB' % (os.path.basename(d), os.path.getsize(d) / 1e9))


baixar(ISO, trab + '/win.iso')
baixar(VIRTIO, trab + '/virtio.iso')
reg['sha256_iso'] = subprocess.run(['sha256sum', trab + '/win.iso'], capture_output=True, text=True).stdout.split()[0]
os.makedirs(trab + '/resp', exist_ok=True)
subprocess.run([sys.executable, aqui + '/gerar_resposta.py', win, trab + '/resp/autounattend.xml'], check=True)
copiar(aqui + '/preparar.ps1', trab + '/resp/preparar.ps1')
subprocess.run(['xorriso', '-as', 'mkisofs', '-quiet', '-J', '-R', '-V', 'RESPOSTA', '-o', trab + '/resp.iso', trab + '/resp'], check=True)
disco = trab + '/base.qcow2'
subprocess.run(['qemu-img', 'create', '-q', '-f', 'qcow2', disco, '80G'], check=True)
copiar('/usr/share/OVMF/OVMF_VARS_4M.fd', trab + '/vars.fd')
vm = VM(disco, trab + '/vars.fd', trab + '/vm', [trab + '/win.iso', trab + '/resp.iso', trab + '/virtio.iso'])
vm.ligar()
diz('instalacao iniciada')
for i in range(40):
    time.sleep(1)
    try:
        vm.tecla('ret')
    except Exception as e:
        diz('tecla: %s' % e)
        break
n = 0
pronta = False
while time.time() - t0 < 5400:
    try:
        vm.agente(60)
        pronta = True
        break
    except TimeoutError:
        n += 1
        try:
            vm.foto('inst_%03d' % n)
        except Exception as e:
            diz('foto: %s' % e)
        if n % 5 == 0:
            diz('aguardando instalacao; disco %.1f GB' % (os.path.getsize(disco) / 1e9))
    except RuntimeError as e:
        diz(str(e))
        break
if not pronta:
    subprocess.run('cp %s/vm/*.png %s/vm/qemu.log %s/' % (trab, trab, saida), shell=True)
    json.dump(reg, open(saida + '/base.json', 'w'), indent=1)
    sys.exit('a instalacao nao terminou')
diz('agente respondeu')
for _ in range(60):
    c, o, e = vm.ps('Test-Path C:\\lab\\pronto.txt', 60)
    if 'True' in o:
        break
    time.sleep(5)
diz('primeiro logon concluido: ' + o.strip())
vm.foto('area_de_trabalho')
calmo = 0
for i in range(45):
    c, o, e = vm.ps("$a=(Get-Counter '\\Processor(_Total)\\% Processor Time' -SampleInterval 5 -MaxSamples 10).CounterSamples.CookedValue; $m=($a|Measure-Object -Average).Average; '{0:N2}' -f $m; (Get-Process|Sort-Object CPU -Descending|Select-Object -First 4|ForEach-Object{$_.ProcessName+'='+[int]$_.CPU}) -join ' '", 200)
    l = o.strip().split('\n')
    try:
        m = float(l[0].replace(',', '.'))
    except ValueError:
        m = 99
    calmo = calmo + 1 if m < 4 else 0
    diz('cpu %.1f%% | %s' % (m, l[1].strip() if len(l) > 1 else e[:100]))
    if i >= 20 and calmo >= 6:
        break
c, o, e = vm.ps('''
$o=[ordered]@{}
$v=Get-ItemProperty 'HKLM:\\SOFTWARE\\Microsoft\\Windows NT\\CurrentVersion'
$o.versao="$($v.ProductName) $($v.DisplayVersion) $($v.CurrentBuild).$($v.UBR)"
$o.servicos=@(Get-CimInstance Win32_Service|Sort-Object Name|ForEach-Object{[ordered]@{n=$_.Name;m=$_.StartMode;a=$_.DelayedAutoStart;e=$_.State;d=$_.DisplayName}})
$o.tarefas=@(Get-ScheduledTask|ForEach-Object{[ordered]@{t=$_.TaskPath+$_.TaskName;e="$($_.State)"}})
$o.apps=@(Get-AppxPackage -AllUsers|ForEach-Object{[ordered]@{n=$_.Name;v="$($_.Version)";f=[bool]$_.IsFramework;s="$($_.SignatureKind)";nr=[bool]$_.NonRemovable}})
$o.recursos=@(Get-WindowsOptionalFeature -Online|ForEach-Object{[ordered]@{n=$_.FeatureName;e="$($_.State)"}})
$o.capacidades=@(Get-WindowsCapability -Online|Where-Object State -eq Installed|ForEach-Object{$_.Name})
$o.mmagent=Get-MMAgent|Select-Object ApplicationLaunchPrefetching,ApplicationPreLaunch,MemoryCompression,OperationAPI,PageCombining,MaxOperationAPIFiles
$o.tcp=(netsh int tcp show global|Out-String)
$o.bcd=(bcdedit /enum '{current}'|Out-String)
$o.fsutil=((fsutil behavior query disablelastaccess)+' | '+(fsutil 8dot3name query)|Out-String)
$o.planos=(powercfg /list|Out-String)
$o.defender=Get-MpComputerStatus|Select-Object AMServiceEnabled,RealTimeProtectionEnabled,IsTamperProtected,AntivirusSignatureLastUpdated
$o|ConvertTo-Json -Depth 5 -Compress|Set-Content C:\\lab\\original.json -Encoding UTF8
$o.versao
''', 900)
diz('estado original: %s %s' % (o.strip(), e.strip()[:200]))
open('%s/original-win%s.json' % (saida, win), 'wb').write(vm.ler('C:\\lab\\original.json'))
open('%s/preparar.log' % saida, 'wb').write(vm.ler('C:\\lab\\preparar.log'))
c, o, e = vm.ps("Optimize-Volume -DriveLetter C -ReTrim -ErrorAction SilentlyContinue; 'uso: {0:N2} GB' -f ((Get-PSDrive C).Used/1GB)", 900)
diz(o.strip())
t, forcado = vm.desligar(400)
diz('desligou em %.1fs%s' % (t, ' (forcado)' if forcado else ''))
os.remove(trab + '/win.iso')
subprocess.run(['qemu-img', 'convert', '-c', '-O', 'qcow2', '-o', 'compression_type=zstd', '-m', '8', '-W', disco, trab + '/pronta.qcow2'], check=True)
os.remove(disco)
diz('imagem: %.2f GB' % (os.path.getsize(trab + '/pronta.qcow2') / 1e9))
subprocess.run('cp %s/vm/area_de_trabalho.png %s/' % (trab, saida), shell=True)
json.dump(reg, open('%s/base-win%s.json' % (saida, win), 'w'), indent=1)
