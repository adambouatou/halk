#!/bin/bash
# Fenetres : ouverture, barre de titre, souris, clavier, tailles.
set -uo pipefail; cd "$(dirname "$0")/../../.."; mkdir -p rapport; M=composants/interface/mesure; note(){ echo "$*" | tee -a rapport/resume.md; }; sudo chmod 666 /dev/kvm
bash scripts/image-essai.sh > rapport/image.txt 2>&1 || { note 'ECHEC image'; tail -40 rapport/image.txt; exit 1; }
S=127.0.0.1:5555; A="timeout 60 adb -s $S shell"
qemu-system-x86_64 -name halk -accel kvm -cpu n270,+lm,+syscall,+lahf_lm,+cx16 -smp 2 -m 1024 -display none -vga none -device virtio-vga,${ECRAN:-xres=1024,yres=600},edid=off -chardev socket,id=s,path=console,server=on,wait=off,logfile=rapport/serie.txt -serial chardev:s -qmp unix:qmp,server,nowait -netdev user,id=n0,hostfwd=tcp::5555-:5555 -device e1000,netdev=n0,id=c0 -netdev user,id=n1,net=10.9.0.0/24,restrict=on -device e1000,netdev=n1,id=c1 -device virtio-tablet-pci -audiodev none,id=a -device intel-hda -device hda-duplex,audiodev=a \
  -drive file=HALK.img,format=raw,if=none,id=h,cache=unsafe,snapshot=on -device virtio-blk,drive=h -smbios type=1,product=HALK-ESSAI-LEGER -smbios type=3,manufacturer=Essai -boot c & P=$!; echo $P > pid
for i in $(seq 25); do sleep 6; adb connect $S >/dev/null 2>&1; [ "$($A getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; done; note "demarre apres $((i*6)) s, SELinux $($A getenforce)"; [ $i = 25 ] && { python3 - <<'Q'
import socket,time
s=socket.socket(socket.AF_UNIX); s.connect('console'); s.settimeout(3); o=open('rapport/console.txt','wb')
for c in ('','','id','getprop init.svc.zygote','logcat -d -b crash | tail -150','logcat -d *:E | tail -250','logcat -d -s AndroidRuntime:* Zygote:* idmap2:* OverlayManager:* SystemServer:* | tail -100'):
    s.sendall((c+'\n').encode()); t=time.time()
    while time.time()-t<25:
        try: d=s.recv(65536); o.write(d); t=t if d else 0
        except socket.timeout: break
Q
 (cd . && python3 -c "import sys; sys.path.insert(0,'composants/interface/mesure'); from mesure import *; photo('bloque')"); $A 'logcat -d' > rapport/logcat.txt; kill $P; exit 1; }
adb -s $S root; sleep 8; adb connect $S; sleep 25; $A 'settings put system screen_off_timeout 1800000; for x in neutral accent; do cmd overlay disable --user 0 com.android.systemui:$x; done'; sleep 5
timeout 1800 python3 - <<'P' 2>&1 | tee rapport/journal.txt
import sys; sys.path.insert(0,'composants/interface/mesure'); import mesure; from mesure import *
L,H=[int(x) for x in re.findall(r'=(\d+)',os.environ.get('ECRAN','xres=1024,yres=600'))]; B=H-68; petit=L<=1024; L=int(re.search(r'size: (\d+)x',sh('wm size'))[1])
def note(b,n,t=''): l=('BON   ' if b else 'ECHEC ')+n+(' : '+str(t) if t!='' else ''); print(l,flush=True); open('rapport/resume.md','a').write(l+'\n'); open('rapport/temps.txt','a').write(sh('cat /proc/uptime').split(' ')[0]+' '+n+'\n')
def pos(x,y): return [{'type':'abs','data':{'axis':'x','value':int(x*32767/(L-1))}},{'type':'abs','data':{'axis':'y','value':int(y*32767/(H-1))}}]
def va(x,y): qmp('input-send-event',events=pos(x,y))
def clic(x,y): va(x,y); time.sleep(.05); qmp('input-send-event',events=bouton(True)); time.sleep(.05); qmp('input-send-event',events=bouton(False))
def tire(a,b):
    va(*a); time.sleep(.1); qmp('input-send-event',events=bouton(True)); time.sleep(.1)
    for k in range(1,21): va(a[0]+(b[0]-a[0])*k/20,a[1]+(b[1]-a[1])*k/20); time.sleep(.03)
    time.sleep(.2); photo('pendant'); qmp('input-send-event',events=bouton(False)); time.sleep(1)
def combine(m,k): e=lambda d:[{'type':'key','data':{'down':d,'key':{'type':'qcode','data':m}}}]; qmp('input-send-event',events=e(True)); time.sleep(.1); tape(k); time.sleep(.1); qmp('input-send-event',events=e(False)); time.sleep(2)
def fen(p): # cadre et mode de la fenetre d'une application
    d=sh('dumpsys window windows'); w=re.search(r'\n  Window #\d+ Window\{\w+ u0 '+re.escape(p)+r'/.*?(?=\n  Window #|\Z)',d,re.S)
    if not w: return None
    w=w[0]; c=re.search(r'mBounds=Rect\((-?\d+), (-?\d+) - (-?\d+), (-?\d+)\)',w); g=re.search(r' frame=\[(-?\d+),(-?\d+)\]\[(-?\d+),(-?\d+)\]',w) or c; return (tuple(map(int,g.groups())) if g else None,'isVisible=true' in w,(re.search(r'mWindowingMode=(\w+)',w) or [0,'?'])[1])
F=lambda p: fen(p) or (None,False,'?')
P={'com.amaze.filemanager':'fichiers','com.android.settings':'parametres','com.android.deskclock':'horloge','com.android.calculator2':'calculatrice','org.eu.droid_ng.jellyfish':'navigateur','com.android.gallery3d':'galerie','com.android.documentsui':'documents','com.aurora.store':'aurora'}
LANCE={}
def ouvre(p): # jamais monkey : lance par l'administrateur, il empile des montages dans le noyau
    if p not in LANCE: LANCE[p]=sh(f'cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.LAUNCHER {p} | tail -1').strip()
    sh(f"am start -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -f 0x10200000 -n '{LANCE[p]}'"); time.sleep(6)
open('m.sh','w').write('while :; do echo "== $(cat /proc/uptime)"; grep -E "MemFree|MemAvail|SwapFree|Shmem:|AnonPages|Slab:|Mapped" /proc/meminfo | tr -s " " | tr "\\n" " "; echo; ps -A -o RSS,PID,NAME | sort -rn | head -9; sleep 1; done > /data/local/tmp/m.txt\n')
sp.run('adb -s 127.0.0.1:5555 push m.sh /data/local/tmp/m.sh',shell=True); sp.Popen(['adb','-s','127.0.0.1:5555','shell','nohup sh /data/local/tmp/m.sh >/dev/null 2>&1 &']); time.sleep(3)
arrets=lambda: [l.split('Process: ')[1].split(',')[0] for l in sh('logcat -d').splitlines() if 'AndroidRuntime' in l and 'Process: ' in l]
coeur0=sh('pidof system_server').strip(); sh('logcat -c; input keyevent HOME'); time.sleep(4); photo('00-bureau'); print(sh('dumpsys window displays | grep -oE "mWindowingMode=[a-z]+ mDisplayWindowingMode=[a-z]+" | sort | uniq -c')); open('rapport/fenetres-0.txt','w').write(sh('dumpsys window windows'))
for k in range(6): sp.run(f"convert -size 1280x853 plasma:tomato-steelblue -seed {k} f.jpg; adb -s 127.0.0.1:5555 push f.jpg /sdcard/Pictures/Vacances-{k}.jpg",shell=True,capture_output=True)
sh('am broadcast -a android.intent.action.MEDIA_MOUNTED -d file:///sdcard; content call --uri content://media --method scan_volume --arg external_primary'); time.sleep(5)
for i,(p,n) in enumerate(P.items()): ouvre(p); photo('1%d-%s'%(i,n)); f=F(p); print(n,f,flush=True); note(bool(f[0]) and f[1] and ((f[0]==(0,0,L,H))==(petit and n!='calculatrice')),f'{n} : premiere ouverture '+('agrandie' if petit else 'en fenetre'),f); sh('input keyevent HOME'); time.sleep(2)
p='com.android.settings'; ouvre(p); f=F(p)
E=max(1,int(re.search(r'density: (\d+)',sh('wm density'))[1])/160); print('echelle',E)
def boutons(c): return [(c[2]-(22+44*k)*E,c[1]+17*E) for k in (2,1,0)] # reduire, agrandir, fermer
if petit: clic(*boutons(f[0])[1]); time.sleep(3)
f=F(p); photo('20-fenetre'); note(f[0] and f[0]!=(0,0,L,H) and f[0][3]<=H-60,'fenetre libre, au-dessus de la barre',f)
va(*boutons(f[0])[2]); time.sleep(.6); photo('21-survol-fermer'); va(*boutons(f[0])[1]); time.sleep(.6); photo('22-survol-agrandir')
a=f[0]; x,y=a[0]+150,a[1]+17; tire((x,y),(x+60,y+40)); f=F(p); photo('23-deplacee'); note(all(abs(u-v)<=6 for u,v in zip(f[0],(a[0]+60,a[1]+40,a[2]+60,a[3]+40))),'fenetre deplacee a la souris',(a,f[0]))
g=f[0]
def double(c): [clic(c[0]+250,c[1]+17) for _ in '12']; time.sleep(3)
double(f[0]); h=F(p)[0]; note(h==(0,0,L,H),'double-clic sur la barre : agrandit',h); double(h); note(F(p)[0]==g,'double-clic encore : sa taille revient',F(p)[0]); f=F(p)
tire((f[0][0]+150,f[0][1]+17),(f[0][0]+110,f[0][1]-13)); f=F(p); a=f[0]; tire((a[2]+2,a[3]+2),(a[2]-80,a[3]-60)); f=F(p); photo('24-taille'); note(f[0][:2]==a[:2] and f[0][2]<a[2]-40 and f[0][3]<a[3]-30,'fenetre redimensionnee par le coin',(a,f[0]))
a=f[0]; clic(*boutons(a)[1]); time.sleep(3); f=F(p); photo('25-agrandie'); note(f[0]==(0,0,L,H),'bouton agrandir',f); clic(*boutons((0,0,L,H))[1]); time.sleep(3); f=F(p); note(f[0]==a,'bouton agrandir encore : sa taille revient',(a,f[0]))
va(500,H-30); time.sleep(.5); clic(*boutons(f[0])[0]); time.sleep(3); photo('26-reduite'); note(not F(p)[1],'bouton reduire',F(p)); ouvre(p); f=F(p); note(f[0]==a and f[1],'rouverte a la meme place',f)
# a la souris seulement : prise depuis le plein ecran, rangee contre les bords, huit cotes
m=F(p)[0]; lm,hm=m[2]-m[0],m[3]-m[1]; combine('meta_l','up'); tire((300,17),(390,180)); f=F(p); photo('27-tiree-du-plein-ecran'); note(f[0][2]-f[0][0]==lm and f[0][3]-f[0][1]==hm and f[0][0]<=390<=f[0][2] and abs(f[0][1]-163)<=8,'tiree depuis le plein ecran : sa taille revient sous le pointeur',(m,f))
for n,v,c in (('gauche',(0,0,L//2,H-60),(0,260)),('droite',(L//2,0,L,H-60),(L-1,260)),('haut',(0,0,L,H),(L//2,0))):
    f=F(p); tire((f[0][0]+120,f[0][1]+17),c); mesure.sp.run(['cp','rapport/pendant.png',f'rapport/28-apercu-{n}.png']); f=F(p); photo('28-rangee-'+n); note(f[0]==v,'rangee contre le bord : '+n,f); tire((f[0][0]+150,f[0][1]+17),(L//2-60,110)); f=F(p); note(f[0][2]-f[0][0]==lm and f[0][3]-f[0][1]==hm,'puis reprise : sa taille revient ('+n+')',f)
f=F(p)[0]; tire((f[0]+150,f[1]+17),(210,70)) # entiere a l'ecran
for n,i,j,ex,ey in (('gauche',0,None,-1,0),('droite',2,None,1,0),('haut',None,1,0,-1),('bas',None,3,0,1),('haut gauche',0,1,-1,-1),('haut droite',2,1,1,-1),('bas gauche',0,3,-1,1),('bas droite',2,3,1,1)):
    f=F(p)[0]; x=f[i]+ex*4 if i is not None else (f[0]+f[2])//2; y=f[j]+ey*4 if j is not None else (f[1]+f[3])//2; va(x,y); time.sleep(.5); photo('29-fleche-'+n.replace(' ','-')); d=-26; tire((x,y),(x+ex*d,y+ey*d)); g=F(p)[0]; v=list(f)
    if i is not None: v[i]+=ex*d
    if j is not None: v[j]+=ey*d
    note(all(abs(u-w)<=6 for u,w in zip(g,v)),'cote tire : '+n,(f,g))
f=F(p)[0]; tire((f[2]+3,f[3]+3),(f[0]+5,f[1]+5)); g=F(p)[0]; note(g[2]-g[0]>=300 and g[3]-g[1]>=190,'taille minimale utile',g); f=g; tire((f[0]+120,f[1]+17),(30,H-20)); g=F(p)[0]; photo('29-coin-bas'); note(g[0]<0 and g[1]<=H-60-30,'sortie a moitie de l ecran, barre de titre toujours atteignable',g); tire((60,g[1]+17),(300,120))
for k,n,v in (('left','moitie gauche',(0,0,L//2,H-60)),('right','moitie droite',(L//2,0,L,H-60)),('up','agrandir',(0,0,L,H))): combine('meta_l',k); f=F(p); photo('30-super-'+k); note(f[0]==v,'Super+fleche : '+n,f)
combine('meta_l','down'); f=F(p); note(f[0]!=(0,0,L,H) and f[1],'Super+bas : rend sa taille',f); combine('meta_l','down'); note(not F(p)[1],'Super+bas encore : reduit',F(p))
ouvre(p); ouvre('com.android.calculator2'); f=F('com.android.calculator2'); 
if f[0]==(0,0,L,H): combine('meta_l','down')
photo('40-deux-fenetres'); note(F(p)[1] and F('com.android.calculator2')[1],'deux fenetres visibles ensemble'); clic(60,H-100); time.sleep(2); photo('41-clic-bureau'); print('apres un clic sur le bureau',F(p),F('com.android.calculator2'))
ouvre('com.android.calculator2'); combine('alt','f4'); note(not F('com.android.calculator2')[1],'Alt+F4 ferme'); photo('42-alt-f4'); f=F(p)
ouvre(p); f=F(p); open('rapport/avant-fermer.txt','w').write(sh('dumpsys activity activities')); clic(*boutons(f[0])[2]); time.sleep(3); note(not F(p)[1],'bouton fermer'); open('rapport/apres-fermer.txt','w').write(sh('dumpsys activity activities')); ouvre(p); g=F(p); note(g[0]==f[0],'fermee puis ouverte : place retenue',(f,g))
mem=lambda n: open('rapport/meminfo-'+n+'.txt','w').write(sh('cat /proc/meminfo; dumpsys meminfo -c; dumpsys SurfaceFlinger | grep -A200 "GraphicBufferAllocator\|Total allocated"; ls -l /proc/$(pidof surfaceflinger)/fd | wc -l; ls -l /proc/$(pgrep -f graphics.composer)/fd | wc -l; cat /d/dma_buf/bufinfo | tail -3',120)); mem('avant-clair')
p='com.android.gallery3d'; sh(f'am start -W -a android.intent.action.VIEW -t image/jpeg -d file:///sdcard/Pictures/Vacances-1.jpg -p {p}'); time.sleep(6); photo('46-photo'); f=F(p); print('photo ouverte',f)
if f[0]==(0,0,L,H): combine('meta_l','down'); time.sleep(2); photo('46-photo-fenetre')
ouvre(p); time.sleep(2); photo('47-galerie'); combine('meta_l','up'); time.sleep(2); photo('47-galerie-agrandie'); combine('meta_l','down'); time.sleep(2); photo('47-galerie-rendue'); p='com.android.settings'; sh('input keyevent HOME'); time.sleep(2)
# chaque application change de taille et de theme plusieurs fois : aucune ne doit s'arreter
for q in P:
    a=len(arrets()); ouvre(q)
    combine('meta_l','left'); time.sleep(2); photo('45-moitie-'+P[q])
    for k in range(3): [combine('meta_l',c) for c in ('left','right','up','down')]
    for k in range(2): sh('cmd uimode night no'); time.sleep(3); sh('cmd uimode night yes'); time.sleep(3)
    note(len(arrets())==a,f'{P[q]} : 12 changements de taille, 4 de theme',arrets()[a:]); sh('input keyevent HOME'); time.sleep(1)
# application a fond clair, et barre de HALK par-dessus
sh('cmd uimode night no'); time.sleep(4); [ (ouvre(q),combine('meta_l','down') if petit else 0,photo('50-clair-'+P[q])) for q in ('com.android.settings','com.android.calculator2','com.amaze.filemanager','com.android.documentsui') ]; sh('cmd uimode night yes'); time.sleep(3)
sh('input keyevent HOME'); time.sleep(3); photo('60-accueil')
for q in list(P)[:6]: ouvre(q); combine('meta_l','down') if F(q)[2]=='fullscreen' else 0
v=[q for q in P if F(q)[1]]; photo('70-beaucoup'); note(1<=len(v)<=3,'beaucoup de fenetres : les plus anciennes sont reduites',v); note(coeur0==sh('pidof system_server').strip(),'Android n a pas redemarre')
open('rapport/calques.txt','w').write(sh('dumpsys SurfaceFlinger')); open('rapport/style.txt','w').write(sh('cmd overlay list; ls /data/halk; settings get secure systemui/flags/800')); open('rapport/commun.txt','w').write(sh('echo $BOOTCLASSPATH; cat /proc/$(pidof zygote64)/maps | grep -E "halk|boot.*(oat|art)"; logcat -d | grep -iE "halk.fenetres|bootclasspath|boot image|hiddenapi.*halk" | head -40; ls -lZ /system/framework/halk* /system/etc/halk/fenetres | head')); print('memoire',sh('cat /proc/meminfo | grep -E "MemAvailable|SwapFree"'))
open('rapport/memoire.txt','w').write(sh('cat /data/local/tmp/m.txt')); open('rapport/fenetres.txt','w').write(sh('dumpsys window windows')); open('rapport/taches.txt','w').write(sh('dumpsys activity activities')); open('rapport/habillage.txt','w').write(sh('cmd overlay list; cmd overlay dump org.halk.fenetres')); open('rapport/logcat.txt','w').write(sh('logcat -d')); x=[l for l in sh('logcat -d').splitlines() if 'FATAL EXC' in l or re.search(r'AndroidRuntime.*Process: ',l)]; note(not x,'aucune application arretee',x[:4])
P
kill $P 2>/dev/null; true
# barre prevenue




# construction 53320693293, depuis les programmes d origine

# retour
# texte
# 2
