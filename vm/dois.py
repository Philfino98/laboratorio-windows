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


FASES = {'explora': (explora, ['dois7/explora.ps1', 'arranque/testes/alvos.ps1', 'testes/quadros_d3d11.cs'])}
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
