#!/bin/bash
# Veilles repetees : MODE=livree|essai, GESTE=commande|bouton, GPU=options de la carte. Dit ou l'affichage se bloque.
set -uo pipefail; cd "$(dirname "$0")/../../.."; mkdir -p rapport; M=composants/interface/mesure; note(){ echo "$*" | tee -a rapport/resume.md; }; sudo chmod 666 /dev/kvm
[ "$MODE" = livree ] || bash scripts/image-essai.sh > rapport/image.txt 2>&1 || { note 'ECHEC image'; tail -40 rapport/image.txt; exit 1; }
S=127.0.0.1:5555; A="timeout 60 adb -s $S shell"
qemu-system-x86_64 -name halk -accel kvm -cpu n270,+lm,+syscall,+lahf_lm,+cx16 -smp 2 -m 1024 -display none $GPU -serial file:rapport/serie.txt -qmp unix:qmp,server,nowait -netdev user,id=n0,hostfwd=tcp::5555-:5555 -device e1000,netdev=n0,id=c0 -netdev user,id=n1,net=10.9.0.0/24,restrict=on -device e1000,netdev=n1,id=c1 -device virtio-tablet-pci -audiodev none,id=a -device intel-hda -device hda-duplex,audiodev=a \
  -drive file=HALK.img,format=raw,if=none,id=h,cache=unsafe,snapshot=on -device virtio-blk,drive=h -smbios type=1,product=HALK-ESSAI-VEILLE -smbios type=3,manufacturer=Essai -boot c & P=$!; echo $P > pid
for i in $(seq 50); do sleep 6; adb connect $S >/dev/null 2>&1; [ "$($A getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; done; note "demarre apres $((i*6)) s, SELinux $($A getenforce)"; [ $i = 50 ] && { (cd . && python3 -c "import sys; sys.path.insert(0,'composants/interface/mesure'); from mesure import *; photo('bloque')"); $A 'logcat -d' > rapport/logcat.txt; kill $P; exit 1; }
adb -s $S root; sleep 8; adb connect $S; sleep 25; $A 'settings put system screen_off_timeout 1800000'
timeout 1500 python3 - <<'P' 2>&1 | tee rapport/journal.txt
import sys; sys.path.insert(0,'composants/interface/mesure'); from mesure import *
def note(l): print(l,flush=True); open('rapport/resume.md','a').write(l+'\n')
etat=lambda: qmp('query-status').get('return',{}).get('status','')
eveil=lambda: (re.search(r'mWakefulness=(\w+)',sh('dumpsys power',15)) or [0,'?'])[1]
time.sleep(10); bon=0
for k in range(12):
    if os.environ['GESTE']=='bouton':
        q=lambda d: qmp('input-send-event',events=[{'type':'key','data':{'down':d,'key':{'type':'qcode','data':'power'}}}]); q(True); time.sleep(1.2); q(False); time.sleep(1.5); clic(570,292)
    else: sp.Popen(['adb','-s','127.0.0.1:5555','shell','input keyevent SLEEP'],stdout=sp.DEVNULL,stderr=sp.DEVNULL)
    t=time.time()
    while time.time()-t<40 and etat()!='suspended': time.sleep(.5)
    v=etat(); d=time.time()-t
    if v!='suspended':
        note(f'cycle {k+1} : pas de veille, {eveil()}'); s=sh('ps -AT -o PID,TID,S,WCHAN:30,CMD | grep -E " D "; for p in $(pidof surfaceflinger) $(pgrep -f composer); do for t in /proc/$p/task/*; do echo "== $p $(cat $t/comm) $(cat $t/wchan) $(cat $t/syscall)"; cat $t/stack; done; done',30); s+=sh('cat /sys/power/wake_lock; dumpsys power | grep -E "WAKE_LOCK"; dmesg | grep -iE "drm|virtio|blocked|hung" | tail -20',30); s+=sh('logcat -d | grep -iE "affichage|hwc|composer|SurfaceFlinger" | tail -40',30); open('rapport/bloque.txt','w').write(s); photo('bloque'); break
    time.sleep(3); qmp('system_wakeup'); time.sleep(8); w='?'
    for _ in range(10):
        w=eveil()
        if w=='Awake': break
        sp.run(['adb','connect','127.0.0.1:5555'],capture_output=True); time.sleep(2)
    photo(f'reveil-{k+1:02d}'); c=float(sp.run(['convert',f'rapport/reveil-{k+1:02d}.png','-colorspace','Gray','-format','%[fx:1000*standard_deviation]','info:'],capture_output=True,text=True).stdout or 0); bon+=w=='Awake' and c>30; note(f'cycle {k+1} : endormi en {d:.0f} s, reveil {w}, contraste {c:.0f}'); sh('input keyevent WAKEUP; wm dismiss-keyguard'); time.sleep(3)
note(f'VEILLES {bon}/12'); open('rapport/logcat.txt','w').write(sh('logcat -d'))
P
kill $P 2>/dev/null; true
