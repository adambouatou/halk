#!/bin/bash
# Pointeur : souris PS/2, USB, tablette, virtio. MODE=livree|essai SOURIS=options CARTE=carte graphique
set -uo pipefail; cd "$(dirname "$0")/../../.."; mkdir -p rapport; M=composants/interface/mesure; note(){ echo "$*" | tee -a rapport/resume.md; }; sudo chmod 666 /dev/kvm
[ "$MODE" = livree ] || bash scripts/image-essai.sh > rapport/image.txt 2>&1 || { note 'ECHEC image'; tail -40 rapport/image.txt; exit 1; }
S=127.0.0.1:5555; A="timeout 60 adb -s $S shell"
qemu-system-x86_64 -name halk -accel kvm -cpu n270,+lm,+syscall,+lahf_lm,+cx16 -smp 2 -m 1024 -display none $CARTE -chardev socket,id=s,path=console,server=on,wait=off,logfile=rapport/serie.txt -serial chardev:s -qmp unix:qmp,server,nowait -netdev user,id=n0,hostfwd=tcp::5555-:5555 -device e1000,netdev=n0,id=c0 -netdev user,id=n1,net=10.9.0.0/24,restrict=on -device e1000,netdev=n1,id=c1 $SOURIS -audiodev none,id=a -device intel-hda -device hda-duplex,audiodev=a \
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
timeout 1500 python3 - <<'P' 2>&1 | tee rapport/journal.txt
import sys; sys.path.insert(0,'composants/interface/mesure'); from mesure import *
ABS='tablet' in os.environ['SOURIS']
def note(b,n,t=''): l=('BON   ' if b else 'ECHEC ')+n+(' : '+str(t) if t!='' else ''); print(l,flush=True); open('rapport/resume.md','a').write(l+'\n')
def image():
    qmp('screendump',filename='v.ppm'); d=open('v.ppm','rb').read(); c=d.split(b'\n',3); w,h=map(int,c[1].split()); return w,h,d[-w*h*3:]
W,H,_=image(); print('ecran',W,H)
def boite(a,b): # zone changee entre deux images
    x0,y0,x1,y1=W,H,-1,-1
    for y in range(H):
        i=y*W*3; u,v=a[2][i:i+W*3],b[2][i:i+W*3]
        if u==v: continue
        g=next(k for k in range(W*3) if u[k]!=v[k])//3; d=next(k for k in range(W*3-1,-1,-1) if u[k]!=v[k])//3; x0,x1,y0,y1=min(x0,g),max(x1,d),min(y0,y),max(y1,y)
    return (x0,y0,x1,y1) if x1>=0 else None
P=[0,0]
def ev(*e): qmp('input-send-event',events=list(e))
def rel(dx,dy): ev({'type':'rel','data':{'axis':'x','value':dx}},{'type':'rel','data':{'axis':'y','value':dy}})
def va(x,y):
    if ABS: ev(*[{'type':'abs','data':{'axis':a,'value':int(v*32767/(m-1))}} for a,v,m in(('x',x,W),('y',y,H))]); time.sleep(.05); return
    n=max(1,int(max(abs(x-P[0]),abs(y-P[1]))/4)); ax,ay=P
    for k in range(1,n+1):
        nx,ny=round(P[0]+(x-P[0])*k/n),round(P[1]+(y-P[1])*k/n); rel(nx-ax,ny-ay); ax,ay=nx,ny; time.sleep(.012)
    P[0],P[1]=x,y; time.sleep(.1)
def coin():
    if not ABS:
        for _ in range(60): rel(-60,-60); time.sleep(.01)
        P[0]=P[1]=0
def b(d,q='left'): ev({'type':'btn','data':{'button':q,'down':d}})
def clic(x,y): va(x,y); b(True); time.sleep(.06); b(False)
open('rapport/peripheriques.txt','w').write(sh('getevent -pl; dumpsys input')); print(sh('dumpsys input | grep -E "Device [0-9-]+:|Classes|Sources"'))
sh('input keyevent HOME'); time.sleep(4); coin(); time.sleep(1); a=image(); va(300,300); time.sleep(.5); c=image(); z=boite(a,c); photo('1-apres-mouvement'); note(z is not None,'le pointeur bouge et se voit',z)
va(200,350); time.sleep(.3); a=image(); va(600,250); time.sleep(.5); z=boite(a,image()); note(z is not None and 150<z[0]<230 and 590<z[2]<660,'le pointeur va ou on le mene',z)
# suite de petits mouvements : combien donnent une nouvelle image, en combien de temps
def suivi(n):
    r=[]
    for k in range(40):
        a=image()[2]; t=time.time(); va(600+(k%2)*8,250) if ABS else rel(8 if k%2==0 else -8,0); d=None
        while time.time()-t<.5:
            if image()[2]!=a: d=(time.time()-t)*1000; break
        r.append(d); time.sleep(.05)
    o=sorted(x for x in r if x); note(len(o)==40 and o[38]<100,n,f'{len(o)}/40 suivis, {o[len(o)//2] if o else 0:.0f} ms, pire {o[-1] if o else 0:.0f} ms')
suivi('suivi sur le bureau')
son=lambda: sh('cmd media_session volume --stream 3 --get | grep -oE "volume is [0-9]+"').strip()
Y=H-34
clic(W-194,Y); time.sleep(1.5); photo('2-acces-rapide'); va(W-250,300); time.sleep(.5); photo('3-survol'); tape('esc'); time.sleep(1)
# curseur du volume : au clic, puis en glissant
touche('volumeup'); time.sleep(.6); a=son(); clic(W//2-50,493); time.sleep(.5); c=son(); photo('4-volume-clic'); va(W//2-50,493); b(True); time.sleep(.1); va(W//2+70,493); time.sleep(.2); photo('5-volume-glisse'); b(False); time.sleep(.4); e=son(); note(a!=c or c!=e,'curseur du volume au clic',f'{a} > {c}'); note(c!=e,'curseur du volume en glissant',f'{c} > {e}'); time.sleep(3)
sh('am start -W -a android.settings.SETTINGS'); time.sleep(5); va(500,300); time.sleep(1); suivi('suivi sur une application'); photo('6-application')
a=image(); ev({'type':'btn','data':{'button':'wheel-down','down':True}}); ev({'type':'btn','data':{'button':'wheel-down','down':False}}); time.sleep(1); note(boite(a,image()) is not None,'molette'); photo('7-molette')
tape('a'); time.sleep(1); va(400,300); time.sleep(.5); photo('8-apres-clavier')
if os.environ['MODE']=='essai':
    e=[{'type':'key','data':{'down':d,'key':{'type':'qcode','data':k}}} for k,d in(('meta_l',True),('down',True),('down',False),('meta_l',False))]
    for x in e: ev(x); time.sleep(.1)
    time.sleep(3); va(400,300); suivi('suivi sur une fenetre'); photo('9-fenetre')
    w=sh('dumpsys window windows'); m=re.search(r'u0 com.android.settings/.*?mBounds=Rect\((-?\d+), (-?\d+) - (-?\d+), (-?\d+)\)',w,re.S); q=list(map(int,m.groups())) if m else [100,60,900,500]; x,y=q[0]+150,q[1]+15; va(x,y); b(True); time.sleep(.2); r=[]
    for k in range(20):
        a=image()[2]; t=time.time(); va(x+6*(k+1),y+2*(k+1)); d=None
        while time.time()-t<.6:
            if image()[2]!=a: d=(time.time()-t)*1000; break
        r.append(d)
    b(False); time.sleep(1); photo('10-glisse'); o=[x for x in r if x]; note(len(o)>=19,'fenetre qui suit la souris',f'{len(o)}/20, {sorted(o)[len(o)//2] if o else 0:.0f} ms, pire {max(o or [0]):.0f}')
open('rapport/logcat.txt','w').write(sh('logcat -d'))
P
kill $P 2>/dev/null; true
# etape 2
# base 1er janvier
# construction 53320693293
