# un mouvement (12 images a l'ouverture, 6 a la fermeture) est sans perte si toutes ses positions sont arrivees a la suite, un battement chacune
import json,gzip,re,sys,collections
B=[0,0]; PP=[]; Per=0; Im=0; ex=[]
for i in sys.argv[1:]:
    F=[float(m[1]) for l in gzip.open(i+'/images.txt.gz','rt') for m in [re.search(r'@(\d+\.\d+):virtio_gpu_cmd_res_flush',l)] if m]; out=[]; G=[tuple(map(float,l.split())) for l in open(i+'/arrets.txt')] if __import__('os').path.exists(i+'/arrets.txt') else []
    for n in ('n450-bureau','n450-parametres','n450-super','n450-souris','n450-repos','n450-acces','n450-notifs','n450-heure'):
        d=json.load(open(f'{i}/{n}.json')); L=[l for l in d['application'] if re.search(r': (OUVRE|FERME) ',l)]; assert len(L)==len(d['evenements']); ok=0
        for j,((_,t),l) in enumerate(zip(d['evenements'],L)):
            s=re.search('OUVRE|FERME',l)[0]; N=12 if s=='OUVRE' else 6
            v=[(x-t)*1000 for x in F if t<x<t+.8]; best=0; deb=0; k=0
            while k<len(v):
                e=k
                while e+1<len(v) and v[e+1]-v[e]<=25: e+=1
                if e-k+1>best: best=e-k+1; deb=k
                k=e+1
            Im+=N; manque=max(0,N-best); ok+=not manque
            if s=='OUVRE': PP.append(v[deb] if not manque else (v[0] if v else 9999))
            if manque: Per+=1; ex.append((i,n,j,s,N,[round(x) for x in v[:N+3]],[(round((g[0]-t)*1000-g[2]),int(g[1]),g[2]) for g in G if t-.05<g[0]<t+.4 and g[2]>8]))
        B[0]+=ok; B[1]+=len(L); out.append(f'{n[5:]} {ok}/{len(L)}')
    print(i,open(i+'/resume.md').read().split(',')[0][:30],' '.join(out))
PP.sort(); print('arret du serveur pendant le mouvement (plus de 8 ms) :',sum(bool(x[6]) for x in ex),'des',len(ex),'incomplets'); print('mouvements complets',B,f'{100*B[0]/B[1]:.2f} %','| ouvertures',len(PP),'med',round(PP[len(PP)//2]),'pire',round(PP[-1]),'>100:',sum(x>100 for x in PP))
for x in ex[:int(__import__("os").environ.get("EX","14"))]: print('  ',x)
