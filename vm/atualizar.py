import json
import os
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lab import VM

win, trab, saida = sys.argv[1], sys.argv[2], sys.argv[3]
AQUI = os.path.dirname(os.path.abspath(__file__))
os.makedirs(saida, exist_ok=True)
t0 = time.time()
reg = {'windows': win, 'etapas': []}


def diz(t):
    print('[%6.0fs] %s' % (time.time() - t0, t), flush=True)
    reg['etapas'].append([round(time.time() - t0), t])
    json.dump(reg, open(saida + '/atualizacao-win%s.json' % win, 'w'), indent=1, ensure_ascii=False)


disco = trab + '/base.qcow2'


def ligar():
    v = VM(disco, trab + '/vars.fd', trab + '/vm', rede='on')
    v.ligar()
    diz('ligou em %.0fs' % v.agente(2700))
    return v


def fase(v, nome, limite):
    v.gravar('C:\\lab\\atualizar.ps1', open(AQUI + '/../testes/atualizar.ps1', encoding='utf-8').read())
    c, o, e = v.rodar('powershell.exe', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', 'C:\\lab\\atualizar.ps1', nome], limite)
    for l in (o + e).replace('\r', '').split('\n'):
        if l.strip():
            diz('  ' + l.strip()[:300])
    return o


vm = ligar()
time.sleep(60)
vazio = 0
for i in range(8):
    if time.time() - t0 > 4.2 * 3600:
        diz('tempo limite das atualizacoes')
        break
    try:
        o = fase(vm, 'instalar', 7200)
    except Exception as e:
        diz('falhou: %s' % str(e)[:300])
        o = 'REINICIAR | True'
    vm.foto('at_%d' % i)
    if 'NADA' in o:
        vazio += 1
        if vazio >= 2:
            break
    t, f = vm.desligar(3600)
    diz('reiniciando (desligou em %.0fs%s)' % (t, ', forcado' if f else ''))
    vm = ligar()
    time.sleep(90)
fase(vm, 'fechar', 3600)
t, f = vm.desligar(3600)
diz('desligou em %.0fs' % t)
vm = ligar()
calmo = 0
for i in range(40):
    c, o, e = vm.ps("$a=(Get-Counter '\\Processor(_Total)\\% Processor Time' -SampleInterval 5 -MaxSamples 10).CounterSamples.CookedValue; $m=($a|Measure-Object -Average).Average; '{0:N2}' -f $m; (Get-Process|Sort-Object CPU -Descending|Select-Object -First 4|ForEach-Object{$_.ProcessName+'='+[int]$_.CPU}) -join ' '", 200)
    l = o.strip().split('\n')
    try:
        m = float(l[0].replace(',', '.'))
    except ValueError:
        m = 99
    calmo = calmo + 1 if m < 4 else 0
    diz('cpu %.1f%% | %s' % (m, l[1].strip() if len(l) > 1 else e[:100]))
    if i >= 8 and calmo >= 6:
        break
vm.foto('final')
subprocess.run('cp %s/vm/final.png %s/area-win%s-atualizado.png' % (trab, saida, win), shell=True)
c, o, e = vm.ps("Optimize-Volume -DriveLetter C -ReTrim -ErrorAction SilentlyContinue; 'uso: {0:N2} GB' -f ((Get-PSDrive C).Used/1GB)", 900)
diz(o.strip())
t, f = vm.desligar(1200)
diz('desligou em %.0fs%s' % (t, ' (forcado)' if f else ''))
subprocess.run(['qemu-img', 'convert', '-c', '-O', 'qcow2', '-o', 'compression_type=zstd', '-m', '8', '-W', disco, trab + '/pronta.qcow2'], check=True)
os.remove(disco)
diz('imagem: %.2f GB' % (os.path.getsize(trab + '/pronta.qcow2') / 1e9))
