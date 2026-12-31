#!/bin/bash
# Memoire du noyau perdue quand deux fenetres se superposent : quel objet, a quel moment, quel programme.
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
adb -s $S root; sleep 8; adb connect $S; sleep 25; $A 'settings put system screen_off_timeout 1800000'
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
def ouvre(p): sh(f'monkey -p {p} -c android.intent.category.LAUNCHER 1'); time.sleep(6)
open('m.sh','w').write('while :; do echo "== $(cat /proc/uptime)"; grep -E "MemFree|MemAvail|SwapFree|Shmem:|AnonPages|Slab:|Mapped" /proc/meminfo | tr -s " " | tr "\\n" " "; echo; ps -A -o RSS,PID,NAME | sort -rn | head -9; sleep 1; done > /data/local/tmp/m.txt\n')
sp.run('adb -s 127.0.0.1:5555 push m.sh /data/local/tmp/m.sh',shell=True); sp.Popen(['adb','-s','127.0.0.1:5555','shell','nohup sh /data/local/tmp/m.sh >/dev/null 2>&1 &']); time.sleep(3)
coeur0=sh('pidof system_server').strip(); sh('logcat -c; input keyevent HOME'); time.sleep(4); photo('00-bureau'); print(sh('dumpsys window displays | grep -oE "mWindowingMode=[a-z]+ mDisplayWindowingMode=[a-z]+" | sort | uniq -c')); open('rapport/fenetres-0.txt','w').write(sh('dumpsys window windows'))

E=max(1,int(re.search(r'density: (\d+)',sh('wm density'))[1])/160); print('echelle',E)
def boutons(c): return [(c[2]-(22+44*k)*E,c[1]+17*E) for k in (2,1,0)] # reduire, agrandir, fermer
def slab(n):
    x=sh('cat /proc/slabinfo'); L=[]
    for l in x.splitlines()[2:]:
        c=l.split()
        if len(c)>3: L.append((int(c[2])*int(c[3])//1024,int(c[1]),c[0]))
    L.sort(reverse=True); m=re.search(r'Slab:\s+(\d+)',sh('cat /proc/meminfo')); note(True,f'{n} : Slab {int(m[1])//1024 if m else 0} Mo',' '.join(f'{c}={a//1024}Mo({b})' for a,b,c in L[:7]))
def fds(n): open('rapport/fd-'+n+'.txt','w').write(sh('for p in $(pidof surfaceflinger system_server) $(pgrep -f graphics.composer) $(pidof com.android.settings com.android.calculator2 org.halk.shell); do echo "$p $(cat /proc/$p/comm) $(ls /proc/$p/fd | wc -l) $(ls /proc/$p/task | wc -l)"; ls -l /proc/$p/fd | sed "s/.*-> //; s/[0-9]*//g" | sort | uniq -c | sort -rn | head -6; done; top -b -H -n 1 -m 25; cat /d/dma_buf/bufinfo | tail -2; cat /proc/loadavg',60))
slab('depart'); fds('0')
S='com.android.settings'; C='com.android.calculator2'
def essaie(nom,f,n=5):
    for k in range(n): f(); time.sleep(3)
    slab(f'{nom} x{n}')
if petit:
    ouvre(S); combine('meta_l','right'); essaie('rien',lambda: time.sleep(2)); essaie('moities',lambda: (combine('meta_l','left'),combine('meta_l','right')))
    essaie('agrandir puis rendre',lambda: (combine('meta_l','up'),combine('meta_l','down')))
    essaie('reduire par Super+bas et rouvrir',lambda: (combine('meta_l','down'),ouvre(S))); fds('reduit'); essaie('reduire encore',lambda: (combine('meta_l','down'),ouvre(S)))
else:
    ouvre(S); combine('meta_l','right'); f=F(S); essaie('bouton reduire et rouvrir',lambda: (clic(*boutons(F(S)[0])[0]),time.sleep(2),ouvre(S))); fds('bouton')
    essaie('bouton agrandir deux fois',lambda: (clic(*boutons(F(S)[0])[1]),time.sleep(2),clic(*boutons(F(S)[0])[1])))
    essaie('dumpsys',lambda: [fen(S) for _ in range(5)]); essaie('accueil et rouvrir',lambda: (sh('input keyevent HOME'),time.sleep(2),ouvre(S)))
    f=F(S)[0]; essaie('taille au coin',lambda: (tire((F(S)[0][2]+2,F(S)[0][3]+2),(F(S)[0][2]-28,F(S)[0][3]-18))),4); essaie('deplacer',lambda: (tire((F(S)[0][0]+100,F(S)[0][1]+17),(F(S)[0][0]+60,F(S)[0][1]+40)))); fds('fin')
for k in range(3): photo(f'x{k}'); time.sleep(5)
slab('fin'); open('rapport/logcat.txt','w').write(sh('logcat -d'))
P
kill $P 2>/dev/null; true
