import json,gzip,re,sys,glob,os
R=sys.argv[1]; F=[]
for l in gzip.open(R+'/images.txt.gz','rt',errors='replace'):
    m=re.search(r'@(\d+\.\d+):virtio_gpu_cmd_res_flush res 0x\w+, w (\d+), h (\d+), x (\d+), y (\d+)',l)
    if m: F.append((float(m[1]),*map(int,m.groups()[1:])))
print(f'\n{len(F)} envois a l\'ecran releves\n\n| Serie | Ouvertures | 1re image, mediane | la plus lente | > 100 ms | images du mouvement | en 1 periode | 2 images perdues de suite | la plus longue |\n|---|---|---|---|---|---|---|---|---|')
for f in sorted(glob.glob(R+'/*.json')):
    d=json.load(open(f))
    if 'trace' in f or 'profil' in f: continue
    if 'recherche' in f: T=d; continue
    E=d['evenements']; prem=[]; inter=[]
    vrai=[m[1] for l in d['application'] for m in [re.search(r': (OUVRE|FERME) ',l)] if m]; assert len(vrai)==len(E),(f,len(vrai),len(E)) # ce que le menu a reellement fait
    for i,((_,t),s) in enumerate(zip(E,vrai)):
        fin=min(t+1.0,E[i+1][1] if i+1<len(E) else t+1.0); v=[]
        for x in F:
            if t<x[0]<fin and (not v or x[0]-v[-1]>.002): v.append(x[0]) # plusieurs zones d'une meme image
        if s=='OUVRE': prem.append((v[0]-t)*1000 if v else 9999)
        inter+=[(b-a)*1000 for a,b in zip(v,v[1:]) if b-v[0]<(.23 if s=='OUVRE' else .13)] # au-dela, le mouvement est fini : l'image suivante vient d'ailleurs
    p=sorted(prem); n=max(1,len(inter)); print(f"| {d['nom']} | {len(p)} | {p[len(p)//2]:.0f} ms | {p[-1]:.0f} ms | {sum(x>100 for x in p)} | {len(inter)} | {100*sum(x<=25 for x in inter)/n:.1f} % | {sum(x>41.7 for x in inter)} | {max(inter,default=0):.0f} ms |")

v=sorted(min([(x[0]-t)*1000 for x in F if x[0]>t] or [9999]) for _,t in T['evenements']); print(f"\nRecherche : {len(v)} touches, image a jour en {v[len(v)//2]:.0f} ms (mediane), {v[-1]:.0f} ms au pire, {sum(x>100 for x in v)} au-dela de 100 ms ; contenus refaits {sum('REFAIT touche' in l for l in T['application'])}")

m=open(R+'/resume.md').read(); q=lambda n:[float(x) for x in re.search(r'(\d+) verres de ([\d.]+) ms, pire ([\d.]+)',open(f'{R}/{n}.txt').read()).groups()]
a=int(re.search(r'pleine vitesse : (\d+)',m)[1]); b=int(re.findall(r'us sur 2 ms -> (\d+) ms',m)[-1]); x,y=q('sf-rapide'),q('sf'); lent=(y[0]*y[1]-x[0]*x[1])/(y[0]-x[0]); v=lent/x[1]; print(f"\nVerre : {x[1]:.1f} ms a pleine vitesse, {lent:.1f} ms ralenti, pire {y[2]:.1f}. Fidelite : calcul simple ralenti {b/a:.1f} fois, verre ralenti {v:.1f} fois, deformation {v*a/b:.2f} (1 = simulation juste)")
