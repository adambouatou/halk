# temps processeur consomme par chaque processus entre deux releves de /proc/*/stat
import sys
def lit(f):
    d={}
    for l in open(f,errors='replace'):
        if ')' in l: a,b=l.rsplit(')',1); x=b.split(); d[a.split('(',1)[0].strip()]=(a.split('(',1)[1],int(x[11])+int(x[12]),int(x[9]))
    return d
a,b=lit(sys.argv[1]),lit(sys.argv[2]); r=sorted(((v[1]-a.get(k,('',0,0))[1],v[2]-a.get(k,('',0,0))[2],v[0]) for k,v in b.items()),reverse=True)
print('total',sum(x[0] for x in r),'; '+', '.join(f'{n} {t} ({m} def.)' for t,m,n in r[:12]))
