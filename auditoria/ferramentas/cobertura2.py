import re, sys, collections, runpy, io, contextlib
sys.argv=['x']
b=io.StringIO()
with contextlib.redirect_stdout(b):
    g=runpy.run_path('/home/claude/auditoria/ferramentas/cobertura.py')
print([k for k in g if not k.startswith('__')])
