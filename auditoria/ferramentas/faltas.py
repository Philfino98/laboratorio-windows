import json, re, collections, sys
EXC = re.compile(r'(?i)(^|/)(tests?|testes|pester|_?tools?/tests|\.github|benchmark)(/|$)|\.tests?\.ps1$|Sysprep/')
for R in sys.argv[1:]:
    l = json.load(open('/tmp/falta_%s.json' % R))
    fora = [x for x in l if EXC.search(x[1])]
    d = [x for x in l if not EXC.search(x[1])]
    print('=====', R, 'faltam', len(l), 'em testes', len(fora), 'restam', len(d))
    c = collections.Counter(x[1] for x in d)
    for a, n in c.most_common(14): print('   ', n, a, '|', next(x[3] for x in d if x[1] == a)[:110])
