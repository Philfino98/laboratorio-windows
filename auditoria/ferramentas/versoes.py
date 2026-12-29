import subprocess, json, re, collections, sys
R='/home/claude/auditoria/repos/'
def g(repo,*a):
    r=subprocess.run(['git','-C',R+repo,*a],capture_output=True)
    return r.stdout.decode('utf-8','replace')
def em(repo,data):
    return g(repo,'rev-list','-1','--before='+data+' 23:59','HEAD').strip()
def mostra(repo,rev,arq): return g(repo,'show',rev+':'+arq)
datas=['2022-12-28','2023-06-28','2023-12-28','2024-06-28','2024-12-28','2025-06-28','2025-12-28','2026-06-28','2026-12-28']
print('== winutil')
ant=None
for d in datas:
    c=em('ChrisTitusTech__winutil',d)
    if not c: print(d,'sem'); continue
    t=mostra('ChrisTitusTech__winutil',c,'config/tweaks.json')
    try: j=json.loads(t,strict=False)
    except Exception as e: print(d,c[:10],'erro',e); continue
    s=j.get('WPFTweaksServices') or j.get('WPFEssTweaksServices') or {}
    n=len(s.get('service',[]))
    dis=[x['Name'] for x in s.get('service',[]) if x.get('StartupType','').lower()=='disabled']
    reg=sum(len(v.get('registry',[])) for v in j.values() if isinstance(v,dict))
    print(d,c[:10],'ajustes',len(j),'servicos na lista',n,'desativados',len(dis),'registro',reg)
def winutil(d):
    return json.loads(mostra('ChrisTitusTech__winutil',em('ChrisTitusTech__winutil',d),'config/tweaks.json'),strict=False)
a,b=winutil('2025-12-28'),winutil('2026-12-28')
print('saíram',sorted(set(a)-set(b))); print('entraram',sorted(set(b)-set(a)))
print('== Win11Debloat')
for d in datas:
    c=em('Raphire__Win11Debloat',d)
    if not c: print(d,'sem'); continue
    l=[x for x in g('Raphire__Win11Debloat','ls-tree','-r','--name-only',c).splitlines() if x.lower().endswith('.reg') and 'undo' not in x.lower() and 'sysprep' not in x.lower()]
    print(d,c[:10],'reg',len(l))
def regs(d):
    c=em('Raphire__Win11Debloat',d)
    return {x.split('/')[-1] for x in g('Raphire__Win11Debloat','ls-tree','-r','--name-only',c).splitlines() if x.lower().endswith('.reg') and 'undo' not in x.lower() and 'sysprep' not in x.lower()}
a,b=regs('2025-12-28'),regs('2026-12-28'); print('saíram',sorted(a-b)); print('entraram',sorted(b-a))
print('== Sophia W11')
def sophia(d):
    c=em('farag2__Sophia-Script-for-Windows',d)
    if not c: return c,None
    l=g('farag2__Sophia-Script-for-Windows','ls-tree','-r','--name-only',c).splitlines()
    f=[x for x in l if re.search(r'Windows_11(_PowerShell_5.1)?/Module/Sophia\.psm1$',x) or x.endswith('Sophia_Script_for_Windows_11/Module/Sophia.psm1')]
    if not f: return c,None
    return c,set(re.findall(r'(?m)^function (\S+)',mostra('farag2__Sophia-Script-for-Windows',c,f[0])))
for d in datas:
    c,f=sophia(d); print(d,(c or '')[:10],None if f is None else len(f))
_,a=sophia('2025-12-28'); _,b=sophia('2026-12-28')
if a and b: print('saíram',sorted(a-b)); print('entraram',sorted(b-a))
print('== Winhance')
for d in datas:
    c=em('MemstechTips__Winhance',d)
    if not c: print(d,'sem'); continue
    l=g('MemstechTips__Winhance','ls-tree','-r','--name-only',c).splitlines()
    print(d,c[:10],'cs',sum(x.endswith('.cs') for x in l),'ps1',sum(x.endswith('.ps1') for x in l),'json',sum(x.endswith('.json') for x in l))
print('== Atlas')
for d in datas:
    c=em('Atlas-OS__Atlas',d)
    if not c: print(d,'sem'); continue
    l=g('Atlas-OS__Atlas','ls-tree','-r','--name-only',c).splitlines()
    print(d,c[:10],'yml',sum(x.endswith(('.yml','.yaml')) for x in l),'ps1',sum(x.endswith(('.ps1','.psm1','.psd1')) for x in l),'rs',sum(x.endswith('.rs') for x in l),'cmd',sum(x.endswith(('.cmd','.bat')) for x in l),'reg',sum(x.endswith('.reg') for x in l))
print('== ReviOS')
for d in datas:
    c=em('meetrevision__playbook',d)
    if not c: print(d,'sem'); continue
    l=[x for x in g('meetrevision__playbook','ls-tree','-r','--name-only',c).splitlines() if x.endswith('.yml')]
    n=0; s=0
    for x in l:
        t=mostra('meetrevision__playbook',c,x); n+=len(re.findall(r'(?m)^\s*-\s*!registryValue',t)); s+=len(re.findall(r'(?m)^\s*-\s*!service',t))
    print(d,c[:10],'yml',len(l),'registro',n,'servicos',s)
print('== Optimizer')
for d in datas:
    c=em('hellzerg__optimizer',d)
    if not c: print(d,'sem'); continue
    t=mostra('hellzerg__optimizer',c,'Optimizer/OptimizeHelper.cs')
    print(d,c[:10],'SetValue',len(re.findall(r'(?:Registry|ActivityRegistry)\.SetValue\(',t)),'StopService',len(re.findall(r'StopService\(',t)))
print('== privacy.sexy')
for d in datas:
    c=em('undergroundwires__privacy.sexy',d)
    t=mostra('undergroundwires__privacy.sexy',c,'src/application/collections/windows.yaml') if c else ''
    print(d,(c or '')[:10],'name:',len(re.findall(r'(?m)^\s*(?:-\s*)?name:',t)),'recommend',len(re.findall(r'(?m)^\s*recommend:',t)))
