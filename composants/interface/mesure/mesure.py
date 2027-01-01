# Ouvre et ferme le menu avec de vrais clics et releve, hors de la machine, l'heure de chaque image envoyee a l'ecran
import subprocess as sp, socket, json, time, sys, re, os
HAUT=int(os.environ.get('HAUT','600')); BARRE=HAUT-34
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
def abs_(x,y): return [{'type':'abs','data':{'axis':'x','value':int(x*32767/1023)}},{'type':'abs','data':{'axis':'y','value':int(y*32767/(HAUT-1))}}]
def bouton(b): return [{'type':'btn','data':{'button':'left','down':b}}]
def clic(x,y):
    t=time.time(); qmp('input-send-event',events=abs_(x,y)+bouton(True)); time.sleep(.04); qmp('input-send-event',events=bouton(False)); return t
def touche(k):
    t=[]
    for d in (True,False): t.append(time.time()); qmp('input-send-event',events=[{'type':'key','data':{'down':d,'key':{'type':'qcode','data':k}}}]); time.sleep(.04)
    return t[1]
def photo(n): qmp('screendump',filename='p.ppm'); time.sleep(1); sp.run(['convert','p.ppm','rapport/'+n+'.png'])
def serie(nom,n,quoi='clic',pause=1.5):
    X={'rapide':830,'notifs':987,'heure':917}.get(quoi,36)
    if re.findall(r': (OUVRE|FERME) ',sh('logcat -d -s HALK:*'))[-1:]==['OUVRE']: clic(800,300); time.sleep(3) # part toujours du menu ferme
    sh('logcat -c'); time.sleep(8); e=[] # la commande precedente ne doit pas peser sur la premiere ouverture
    for i in range(n):
        for s in ('OUVRE','FERME'):
            if quoi=='souris' and s=='OUVRE': # la main amene la souris sur le bouton, puis clique 0,12 s apres
                for x,y in ((420,250),(300,360),(200,450),(110,520),(60,555),(36,566)): qmp('input-send-event',events=abs_(x,y)); time.sleep(.025)
                time.sleep(.1)
            e.append([s,touche('meta_l') if quoi=='super' else clic(X,BARRE)]); time.sleep(pause)
            if i==0 and s=='OUVRE': photo(nom)
    json.dump({'nom':nom,'evenements':e,'application':[l for l in sh('logcat -d -s HALK:*').splitlines() if ' HALK ' in l]},open(f'rapport/{nom}.json','w'),indent=0)
    print(nom,len(e),flush=True)
def tape(k): t=time.time(); qmp('input-send-event',events=[{'type':'key','data':{'down':True,'key':{'type':'qcode','data':k}}}]); time.sleep(.03); qmp('input-send-event',events=[{'type':'key','data':{'down':False,'key':{'type':'qcode','data':k}}}]); return t
def journal(): return [l for l in sh('logcat -d -s HALK:*').splitlines() if ' HALK ' in l]
def ferme():
    if re.findall(r': (OUVRE|FERME) ',sh('logcat -d -s HALK:*'))[-1:]==['OUVRE']: clic(800,300); time.sleep(2)
def frappe(nom):
    ferme(); sh('logcat -c'); e=[]
    for mot in ('par','horl','calc','mis','fich','gal','aur','doc','res','mag'):
        clic(36,566); time.sleep(2)
        for c in mot: e.append([mot,tape(c)]); time.sleep(.5)
        if mot=='par': photo(nom)
        for c in mot: e.append(['efface',tape('backspace')]); time.sleep(.5)
        if mot=='mag': photo(nom+'-vide')
        tape('esc'); time.sleep(1.5)
    json.dump({'nom':nom,'evenements':e,'application':journal()},open(f'rapport/{nom}.json','w'),indent=0)
def devant(): m=re.search(r'topResumedActivity=.*? ([\w.]+)/',sh('dumpsys activity activities')); return m[1] if m else '?'
def fonctions():
    ferme(); sh('input keyevent HOME'); time.sleep(3); sh('logcat -c'); noms=['com.amaze.filemanager','org.eu.droid_ng.jellyfish','com.android.gallery3d','com.android.settings','com.android.deskclock','com.android.calculator2','com.android.documentsui','com.aurora.store','com.machiav3lli.fdroid','de.marmaro.krt.ffupdater','org.blissos.ethernetmanager']; bon=0
    for i,n in enumerate(noms):
        clic(36,566); time.sleep(1); clic(71+i%6*86.67,375+i//6*94)
        for _ in range(8):
            time.sleep(1.5); d=devant()
            if d==n: break
        bon+=d==n; print('clic',n,'->','bon' if d==n else 'ECHEC : '+d); photo('appli-%02d'%i); sh('input keyevent HOME'); time.sleep(1.5)
    cl=0
    for mot,n in (('regl','com.android.settings'),('alarme','com.android.deskclock'),('calc','com.android.calculator2')):
        clic(36,566); time.sleep(1); [ (tape(c),time.sleep(.12)) for c in mot ]; time.sleep(.3); tape('ret'); time.sleep(4); d=devant(); cl+=d==n; print('clavier',mot,'->','bon' if d==n else 'ECHEC : '+d); sh('input keyevent HOME'); time.sleep(1.5)
    clic(36,566); time.sleep(1); q=lambda x,y: qmp('input-send-event',events=abs_(x,y)); q(400,375); time.sleep(.5); photo('survol'); [tape('down') for _ in 'x']; time.sleep(.5); photo('fleche'); [ (tape(c),time.sleep(.1)) for c in 'zzz' ]; time.sleep(.5); photo('aucun'); tape('esc'); time.sleep(1)
    clic(36,566); time.sleep(1); o=sh('dumpsys SurfaceFlinger'); open('rapport/sf-ouvert.txt','w').write(o); print('couches, menu ouvert :',(re.search(r'\d+ couches',o) or ['?'])[0]); clic(800,300); time.sleep(1)
    # la touche Super ouvre le menu par-dessus l'application, sans la quitter
    sh('am start -W -n com.android.calculator2/.Calculator'); time.sleep(3); touche('meta_l'); time.sleep(1.5); photo('super-sur-application'); s=devant()=='com.android.calculator2' and re.findall(r': (OUVRE|FERME) ',sh('logcat -d -s HALK:*'))[-1:]==['OUVRE']; touche('meta_l'); time.sleep(1); print('touche Super par-dessus une application :','bon' if s else 'ECHEC')
    # menu ferme : le clavier revient a l'application, quelle que soit la facon de fermer
    fenetre=lambda: (re.search(r"FocusedWindows:\s+displayId=0, name='\S+ ([^']+)'",sh('dumpsys input')) or [0,'personne'])[1]; rendu=0
    for nom,geste in (('Super',lambda: touche('meta_l')),('bouton',lambda: clic(36,566)),('clic dehors',lambda: clic(800,300)),('Echap',lambda: tape('esc'))):
        clic(36,566); time.sleep(1.2); pendant=fenetre(); geste(); time.sleep(1.2); apres=fenetre(); b='Calculator' in apres and 'Calculator' not in pendant; rendu+=b; print('clavier rendu apres',nom,':','bon' if b else f'ECHEC ({pendant} puis {apres})')
    for c in '789': tape(c); time.sleep(.2)
    photo('clavier-rendu'); sh('input keyevent HOME'); time.sleep(2); clic(36,566); time.sleep(1); clic(800,300); time.sleep(1.5); b='Bureau' in fenetre(); rendu+=b; print('clavier rendu au bureau :','bon' if b else 'ECHEC '+fenetre()); print(f'clavier rendu : {rendu}/5')
    print(f'applications ouvertes au clic : {bon}/11, au clavier : {cl}/3'); open('rapport/fonctions.txt','w').write('\n'.join(journal()))
def droits(q): # q : root ou unroot. Les controles vus par une autre application se font sans les droits du systeme
    A=['adb','-s','127.0.0.1:5555']; sp.run(A+[q],capture_output=True); time.sleep(8); sp.run(['adb','connect','127.0.0.1:5555'],capture_output=True); time.sleep(3); return sh('id -u').strip()
def exigences():
    r=[]; dit=lambda n,b,t: (r.append(b),print(('BON   ' if b else 'ECHEC ')+n+' : '+t,flush=True)); pid=sh('pidof org.halk.shell').strip()
    m=int(re.search(r'TOTAL PSS:\s+(\d+)',sh('dumpsys meminfo org.halk.shell'))[1])/1024; dit('IG-01 memoire',m<=45,f'{m:.1f} Mo')
    g=sh(f"cat /proc/{pid}/maps | grep -iE 'libGLES|swiftshader|mesa|gallium|libvulkan_|dri\\.so' | sed 's/.* //' | sort -u").split(); commun=sh("cat /proc/$(pidof zygote64)/maps | sed 's/.* //' | sort -u").split(); g=[x for x in g if x not in commun]; g=[x for x in g if not re.search(r'/system/lib64/lib(GLES|EGL|vulkan)[^/]*\.so$',x)]; dit('IG-05 pas de moteur OpenGL charge',not g,str(g))
    t=lambda: sum(map(int,sh(f'cat /proc/{pid}/stat').rsplit(')',1)[1].split()[11:13])); sh('input keyevent HOME'); time.sleep(5); a,h=t(),time.time(); time.sleep(300); c=(t()-a)/100/(time.time()-h)*100; dit('IG-04 processeur au repos',c<=.5,f'{c:.2f} % sur 5 min')
    d=[]; print('controles faits par l\'utilisateur numero',droits('unroot'))
    for i in range(20): sh('logcat -c'); h=int(sh("date +%s%N | cut -c1-13")); sh(f"cmd notification post -t 'Essai {i}' essai{i} 'texte'"); time.sleep(1.2); q=re.findall(r'(\d+)\.(\d+) .*CARTE',sh('logcat -d -v epoch -s HALK:*')); d.append(int(q[0][0])*1000+int(q[0][1])-h if q else 9999)
    d.sort(); dit('IG-11 notification en 1 s',d[-1]<=1000,f'{d[len(d)//2]} ms en general, {d[-1]} ms au pire')
    
    x=sh('getprop vendor.halk.jeton').strip(); y=sh('getprop | grep -c halk.jeton').strip(); z=sh('getprop ro.build.version.sdk').strip(); dit('secret illisible pour les autres',not x and y=='0' and z=='32',f'lu : {x!r}, dans la liste : {y}, temoin : {z}')
    clic(36,566); time.sleep(1.5); print('lecteur :',sh('uiautomator dump --windows /data/local/tmp/u.xml')[:200].strip()); u=sh('cat /data/local/tmp/u.xml'); open('rapport/lecteur.xml','w').write(u); n=re.findall(r'content-desc="([^"]+)"',u); dit('IG-12 elements nommes pour un lecteur d\'ecran',len(n)>15,f'{len(n)} noms : '+', '.join(n[:6])); tape('esc'); time.sleep(1); print('de nouveau',droits('root'))
    print('exigences tenues :',sum(r),'sur',len(r))
def secours():
    for i in range(3): sh('kill -9 $(pidof org.halk.shell)'); time.sleep(9)
    time.sleep(55); d=devant(); w=sh('dumpsys window windows | grep "Window #"'); a=len(re.findall(r'FATAL EXC',sh('logcat -d'))); print('secours : barre HALK retiree','BON' if 'HALK' not in w and 'StatusBar' in w else 'ECHEC '+w[-600:],'arrets',a); s=sh('getprop halk.interface.secours; cmd overlay list | grep cadre'); print('IG-14 accueil de secours apres trois arrets :','BON' if 'launcher3' in d else 'ECHEC',d,s.split()); photo('secours'); sh('halk-interface normal'); time.sleep(25); w=sh('dumpsys window windows | grep "Window #"'); print('retour : barre d origine retiree','BON' if 'Taskbar' not in w and 'Barre HALK' in w else 'ECHEC '+w[-600:]); print('retour a HALK :','BON' if devant()=='org.halk.shell' and sh('pidof org.halk.shell').strip() else 'ECHEC '+devant()); photo('retour')
def fenetres(nom): # fluidite des fenetres : deplacement et changement de taille a la souris, image par image
    e=lambda d:[{'type':'key','data':{'down':d,'key':{'type':'qcode','data':'meta_l'}}}]
    def cadre(p):
        w=re.search(r'\n  Window #\d+ Window\{\w+ u0 '+re.escape(p)+r'/.*?(?=\n  Window #|\Z)',sh('dumpsys window windows'),re.S); c=w and re.search(r'mBounds=Rect\((-?\d+), (-?\d+) - (-?\d+), (-?\d+)\)',w[0]); return [int(x) for x in c.groups()] if c else None
    def tire(quoi,x,y,dx,dy,s=5):
        sh('logcat -c'); qmp('input-send-event',events=abs_(x,y)); time.sleep(.3); qmp('input-send-event',events=bouton(True)); time.sleep(.1); t0=time.time(); n=0
        import math
        while time.time()-t0<s: a=(time.time()-t0)*2; qmp('input-send-event',events=abs_(int(x+dx*math.sin(a)),int(y+dy*math.sin(a*1.3)))); n+=1; time.sleep(max(0,t0+n/60-time.time()))
        t1=time.time(); photo(nom+'-'+quoi); qmp('input-send-event',events=bouton(False)); time.sleep(4)
        F=[(float(m[1]),l) for l in open('images.txt',errors='replace') for m in [re.search(r'@(\d+\.\d+):virtio_gpu_cmd_res_flush',l)] if m and t0+.3<float(m[1])<t1]
        g=[m for m in (re.search(r'w (\d+), h (\d+)',l) for _,l in F) if m and int(m[1])*int(m[2])>40000]; v=sorted((b-a)*1000 for (a,_),(b,_) in zip(F,F[1:])) or [9999]
        print(f'{nom}, {quoi} : {len(F)/(t1-t0-.3):.0f} images par seconde dont {len(g)/(t1-t0-.3):.0f} grandes, ecart median {v[len(v)//2]:.0f} ms, 95 % {v[int(len(v)*.95)]:.0f} ms, pire {v[-1]:.0f} ms',flush=True)
    for p,c in (('com.android.settings','-a android.settings.SETTINGS'),('com.android.calculator2','-n com.android.calculator2/.Calculator')):
        t=time.time(); o=sh('am start -W '+c,120); time.sleep(8); f=cadre(p)
        if f and f[2]-f[0]>=1000: qmp('input-send-event',events=e(True)); time.sleep(.1); tape('down'); time.sleep(.1); qmp('input-send-event',events=e(False)); time.sleep(6); f=cadre(p)
        print(nom,p,'ouverte en',(re.search(r'TotalTime: (\d+)',o) or [0,'?'])[1],'ms, cadre',f,flush=True)
        if not f: continue
        if 'settings' in p: tire('deplacement de '+p.split('.')[-1],f[0]+200,f[1]+17,90,40); f=cadre(p); tire('taille de '+p.split('.')[-1],f[2]+2,f[3]+2,60,40)
        else: tire('deplacement de '+p.split('.')[-1],f[0]+60,f[1]+17,140,30)
        sh('input keyevent HOME'); time.sleep(3)
if __name__=='__main__' and sys.argv[3:4]==['fenetres']: fenetres(sys.argv[1])
elif __name__=='__main__' and sys.argv[3:4]==['exigences']: exigences()
elif __name__=='__main__' and sys.argv[3:4]==['secours']: secours()
elif __name__=='__main__' and sys.argv[3:4]==['frappe']: frappe(sys.argv[1])
elif __name__=='__main__' and sys.argv[3:4]==['fonctions']: fonctions()
elif __name__=='__main__': serie(sys.argv[1],int(sys.argv[2]),(sys.argv[3:4] or ['clic'])[0],float((sys.argv[4:5] or ['1.5'])[0]))
