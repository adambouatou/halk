# processeur consomme par chaque fil entre deux releves, en centiemes de seconde
import sys
def lit(f):
    d={}
    for l in open(f,errors='replace'):
        if ')' in l and '(' in l: a,b=l.rsplit(')',1); x=b.split(); i,n=a.split('(',1); d[i.strip()]=(n,int(x[11]),int(x[12]))
    return d
a,b=lit(sys.argv[1]),lit(sys.argv[2]); r=sorted(((u+s-sum(a.get(k,('',0,0))[1:]),s-a.get(k,('',0,0))[2],n,k) for k,(n,u,s) in b.items()),reverse=True)
print('\nprocesseur pendant la serie (centiemes de s), total',sum(x[0] for x in r)); [print(f'  {t:5d} dont noyau {s:4d}  {n} ({k})') for t,s,n,k in r[:22]]
