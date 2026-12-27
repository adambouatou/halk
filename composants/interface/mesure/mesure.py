# Ouvre et ferme le menu avec de vrais clics et releve, hors de la machine, l'heure de chaque image envoyee a l'ecran
import subprocess as sp, socket, json, time, sys, re
q=socket.socket(socket.AF_UNIX); q.connect('qmp'); f=q.makefile('rw'); f.readline()
def qmp(c,**a):
    f.write(json.dumps({'execute':c,'arguments':a} if a else {'execute':c})+'\n'); f.flush()
    while True:
        r=json.loads(f.readline())
        if 'return' in r or 'error' in r: return r
qmp('qmp_capabilities')
def sh(c,t=60):
    try: return sp.run(['adb','-s','127.0.0.1:5555','shell',c],capture_output=True,text=True,timeout=t,errors='replace').stdout.replace('\r','')
    except sp.TimeoutExpired: return 'DELAI'
def abs_(x,y): return [{'type':'abs','data':{'axis':'x','value':int(x*32767/1023)}},{'type':'abs','data':{'axis':'y','value':int(y*32767/599)}}]
def bouton(b): return [{'type':'btn','data':{'button':'left','down':b}}]
def clic(x,y):
    t=time.time(); qmp('input-send-event',events=abs_(x,y)+bouton(True)); time.sleep(.04); qmp('input-send-event',events=bouton(False)); return t
def touche(k):
    t=[]
    for d in (True,False): t.append(time.time()); qmp('input-send-event',events=[{'type':'key','data':{'down':d,'key':{'type':'qcode','data':k}}}]); time.sleep(.04)
    return t[1]
def photo(n): qmp('screendump',filename='p.ppm'); time.sleep(1); sp.run(['convert','p.ppm','rapport/'+n+'.png'])
def serie(nom,n,quoi='clic',pause=1.5):
    if re.findall(r': (OUVRE|FERME) ',sh('logcat -d -s HALKV:*'))[-1:]==['OUVRE']: clic(800,300); time.sleep(3) # part toujours du menu ferme
    sh('logcat -c'); e=[]
    for i in range(n):
        for s in ('OUVRE','FERME'):
            e.append([s,clic(36,566) if quoi=='clic' else touche('meta_l')]); time.sleep(pause)
            if i==0 and s=='OUVRE': photo(nom)
    json.dump({'nom':nom,'evenements':e,'application':[l for l in sh('logcat -d -s HALKV:*').splitlines() if 'HALKV' in l]},open(f'rapport/{nom}.json','w'),indent=0)
    print(nom,len(e),flush=True)
if __name__=='__main__': serie(sys.argv[1],int(sys.argv[2]),*(sys.argv[3:4]))
