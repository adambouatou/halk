# L'affichage ou le reseau qui se relance ne doit relancer Android que s'il tourne deja (sinon il echoue en boucle, /data n'etant pas pret)
import sys,pathlib,re
r=pathlib.Path(sys.argv[1]); n=0
for f in ('surfaceflinger.rc','netd.rc'):
    p=r/'system/etc/init'/f; s=p.read_text(); t=re.sub(r'(?m)^(\s*)onrestart restart zygote$',r'\1onrestart setprop halk.zygote.relance 1',s); t=re.sub(r'(?m)^\s*onrestart restart zygote_secondary\n','',t)
    assert t!=s, f; p.write_text(t); n+=1
print('relances corrigees :',n)
