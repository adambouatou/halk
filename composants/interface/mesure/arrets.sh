#!/bin/bash
# Arrets rares du Navigateur et de Fichiers, provoques en boucle. QUOI=avant : image complete telle quelle ; apres : avec les corrections du depot.
set -uo pipefail; cd "$(dirname "$0")/../../.."; mkdir -p rapport; M=composants/interface/mesure; note(){ echo "$*" | tee -a rapport/resume.md; }; sudo chmod 666 /dev/kvm
[ "$QUOI" = avant ] || bash scripts/image-essai.sh > rapport/image.txt 2>&1 || { note 'ECHEC image'; tail -40 rapport/image.txt; exit 1; }
S=127.0.0.1:5555; A="timeout 60 adb -s $S shell"
qemu-system-x86_64 -name halk -accel kvm -cpu n270,+lm,+syscall,+lahf_lm,+cx16 -smp 2 -m 1024 -display none -vga none -device virtio-vga,xres=1024,yres=600,edid=off -serial file:rapport/serie.txt -qmp unix:qmp,server,nowait -netdev user,id=n0,hostfwd=tcp::5555-:5555 -device e1000,netdev=n0,id=c0 -netdev user,id=n1,net=10.9.0.0/24,restrict=on -device e1000,netdev=n1,id=c1 -device virtio-tablet-pci -audiodev none,id=a -device intel-hda -device hda-duplex,audiodev=a \
  -drive file=HALK.img,format=raw,if=none,id=h,cache=unsafe,snapshot=on -device virtio-blk,drive=h -smbios type=1,product=HALK-ESSAI-LEGER -smbios type=3,manufacturer=Essai -boot c & P=$!
for i in $(seq 50); do sleep 6; adb connect $S >/dev/null 2>&1; [ "$($A getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; done; note "demarre apres $((i*6)) s, SELinux $($A getenforce)"; [ $i = 50 ] && { (cd . && python3 -c "import sys; sys.path.insert(0,'composants/interface/mesure'); from mesure import *; photo('bloque')"); $A 'logcat -d' > rapport/logcat.txt; kill $P; exit 1; }
adb -s $S root; sleep 8; adb connect $S; sleep 25; $A 'settings put system screen_off_timeout 1800000'
$A 'setsid logcat -b main,system,crash,events -f /data/halk/arrets.txt -r 20000 -n 12 >/dev/null 2>&1 < /dev/null &'
timeout 4800 python3 - <<'P' 2>&1 | tee rapport/journal.txt
import sys,random; sys.path.insert(0,'composants/interface/mesure'); from mesure import *
random.seed(7)
def note(t): print(t,flush=True); open('rapport/resume.md','a').write(t+'\n')
def morts(p): return sh(f"cat /data/halk/arrets.txt* | grep -a 'AndroidRuntime: Process: {p}' | sort -u | wc -l").strip()
def compte(p,q): return sh(f"cat /data/halk/arrets.txt* | grep -a '{q}' | grep -a {p} | sort -u | wc -l").strip()
J,Z='org.eu.droid_ng.jellyfish','com.amaze.filemanager'; JA=J+'/acr.browser.lightning.SplashActivity'; ZA=Z+'/.ui.activities.MainActivity'; O='-a android.intent.action.MAIN -c android.intent.category.LAUNCHER -f 0x10200000 -n '
e=lambda d:[{'type':'key','data':{'down':d,'key':{'type':'qcode','data':'meta_l'}}}]
def combine(t): qmp('input-send-event',events=e(True)); time.sleep(.05); tape(t); time.sleep(.05); qmp('input-send-event',events=e(False))
import os
if os.environ['QUOI'].startswith('compte'):
    def n():
        d=sh('dumpsys activity '+ZA); open('rapport/amaze.txt','w').write(d); return f"{d.count('MainFragment{')} MainFragment, {d.count('TabFragment{')} TabFragment, retours {len(re.findall(r'BackStackEntry',d))}"
    sh(f'am start -W {O}{ZA}'); time.sleep(8); note('ouvert : '+n()); open('rapport/amaze-0.txt','w').write(sh('dumpsys activity '+ZA))
    def lot(t,f,k=10):
        for i in range(k): f(i); time.sleep(1.5)
        sh(f'am start {O}{ZA}'); time.sleep(3); note(f'{t}, {k} fois : '+n())
    lot('Super+E, bureau entre chaque',lambda i: (sh('input keyevent HOME'),time.sleep(1),combine('e')),30); lot('Super+E, deja devant',lambda i: combine('e'),30)
    lot('lance deja devant',lambda i: sh(f'am start {O}{ZA}'))
    lot('bureau puis lance',lambda i: (sh('input keyevent HOME'),time.sleep(1.2),sh(f'am start {O}{ZA}')))
    lot('taille',lambda i: combine(('left','up')[i%2]))
    lot('theme',lambda i: sh('cmd uimode night '+('no','yes')[i%2]))
    lot('texte',lambda i: sh('settings put system font_scale '+('1.05','1.0')[i%2]))
    lot('langue',lambda i: sh('settings put global force_resizable_activities '+str(i%2)))
    lot('ecran',lambda i: sh('wm size '+('1000x600','reset')[i%2]))
    lot('retour puis lance',lambda i: (sh('input keyevent BACK; input keyevent BACK'),time.sleep(1.2),sh(f'am start {O}{ZA}')))
    photo('compte'); sys.exit()
# le Navigateur s'ouvre pendant que la taille de l'ecran change ou qu'une autre application s'ouvre
t0=time.time()
for k in range(480):
    d=random.choice((.05,.1,.15,.2,.25,.3,.4)); q=('','wm size 1000x600; sleep .2; wm size reset','settings put system font_scale 1.05; sleep .2; settings put system font_scale 1.0','input keyevent HOME')[k%4]
    if q: sh(f'am force-stop {J}; am start {O}{JA} & sleep {d}; {q}; wait'); time.sleep(.8)
    else: sh(f'am force-stop {J}'); b=sp.Popen(['adb','-s','127.0.0.1:5555','shell',f'am start {O}{JA}'],stdout=sp.DEVNULL,stderr=sp.DEVNULL); time.sleep(d+.1); combine('e'); b.wait(); time.sleep(.8)
    if k%80==79: note(f'Navigateur, {k+1} ouvertures bousculees : arrets {morts(J)}')
# la taille du texte change deux fois de suite pendant que Fichiers est ouvert
for k in range(200): sh('settings put system font_scale 1.05; sleep .2; settings put system font_scale 1.0'); time.sleep(.5)
note(f'Fichiers, 200 doubles changements de texte : arrets {morts(Z)}')
sh('wm size reset; settings put system font_scale 1.0'); photo('navigateur')
# Fichiers change de taille de nombreuses fois, puis on revient au bureau
sh('input keyevent HOME'); sh(f'am force-stop {Z}; am start -W {O}{ZA}'); time.sleep(8); photo('fichiers-0'); pid=sh('pidof '+Z)
for t in ('left','right','down','up'): combine(t); time.sleep(3); photo('fichiers-'+t)
for k in range(1,5):
    for i in range(60): combine(('left','up')[i%2]); time.sleep(1.1)
    time.sleep(4); photo(f'fichiers-apres-{k}'); sh('input keyevent HOME'); time.sleep(4); note(f'Fichiers, {60*k} changements de taille : arrets {morts(Z)}, recreations {compte(Z,"wm_relaunch")}, meme processus {sh("pidof "+Z)==pid}'); sh(f'am start -W {O}{ZA}'); time.sleep(4)
photo('fichiers-fin'); note('autres arrets : '+(sh("cat /data/halk/arrets.txt* | grep -a 'AndroidRuntime: Process: ' | grep -av 'jellyfish\\|amaze' | sort -u | cut -c1-120").strip() or 'aucun'))
P
$A 'cat /data/halk/arrets.txt*' | grep -a -A25 'FATAL EXC' | cut -c1-240 | head -300 > rapport/arrets.txt
$A 'logcat -d' | tail -4000 | gzip > rapport/logcat.txt.gz; $A 'dumpsys meminfo' | head -60 > rapport/memoire.txt
kill $P; exit 0
