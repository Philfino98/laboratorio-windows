import subprocess,os,csv,collections,datetime,sys
R='/home/claude/auditoria/repos'
def g(d,*a):
    return subprocess.run(['git','-c','core.hooksPath=/dev/null','-C',d,*a],capture_output=True,text=True,errors='replace').stdout
hoje=datetime.date(2026,12,28); lin=[]
for n in sorted(os.listdir(R)):
    d=f'{R}/{n}'
    if not os.path.isdir(d+'/.git'): continue
    log=g(d,'log','--format=%H|%cs|%aN').strip('\n').split('\n')
    datas=[l.split('|')[1] for l in log]; aut=[l.split('|')[2] for l in log]
    um=[i for i,x in enumerate(datas) if (hoje-datetime.date.fromisoformat(x)).days<=365]
    tags=g(d,'for-each-ref','--sort=-creatordate','--format=%(refname:short)|%(creatordate:short)','refs/tags').splitlines()
    c=collections.Counter(aut); top=c.most_common(1)[0]
    lic=[f for f in os.listdir(d) if f.lower().startswith(('license','licence','copying'))]
    lt=''
    if lic:
        t=open(f'{d}/{lic[0]}',errors='replace').read(400).replace('\n',' ')
        for k in ('MIT License','GNU GENERAL PUBLIC LICENSE Version 3','GNU GENERAL PUBLIC LICENSE Version 2','GNU AFFERO','Apache License','Mozilla Public','BSD','Unlicense','Business Source','Creative Commons','CC0'):
            if k.lower() in ' '.join(t.split()).lower(): lt=k; break
        lt=lt or ' '.join(t.split())[:40]
    lin.append(dict(projeto=n.replace('__','/'),commit=log[0].split('|')[0][:10],ultimo=datas[0],primeiro=datas[-1],commits=len(log),commits_12m=len(um),autores=len(c),autores_12m=len({aut[i] for i in um}),autor_principal_pct=round(100*top[1]/len(log)),tags=len(tags),ultima_tag=tags[0].split('|')[0] if tags else '',data_tag=tags[0].split('|')[1] if tags else '',licenca=lt or 'sem arquivo'))
with open('/home/claude/auditoria/dados/historico.csv','w',newline='') as f:
    w=csv.DictWriter(f,lin[0].keys()); w.writeheader(); w.writerows(lin)
for l in lin: print('{projeto:46.46} {commit} ult {ultimo} 1o {primeiro} c {commits:5} 12m {commits_12m:4} aut {autores:4}/{autores_12m:3} dono {autor_principal_pct:3}% tag {ultima_tag:22.22} {data_tag:10} {licenca:.30}'.format(**l))
