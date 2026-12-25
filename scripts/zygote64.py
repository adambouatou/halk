# init.zygote64.rc : le zygote 64 bits seul (a partir de init.zygote64_32.rc)
import re,sys,pathlib
d=pathlib.Path(sys.argv[1]); s=(d/'init.zygote64_32.rc').read_text()
blocs=re.split(r'(?m)^(?=service |on |import )',s)
garde=[b for b in blocs if not b.startswith('service zygote_secondary')]
assert len(garde)==len(blocs)-1, 'zygote_secondary introuvable'
t=''.join(garde); t=re.sub(r'(?m)^.*zygote_secondary.*\n','',t)
(d/'init.zygote64.rc').write_text(t); print('zygote 64 bits seul'); print(t)
