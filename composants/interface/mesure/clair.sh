#!/bin/bash
# Passage en clair : memoire de chaque programme, sur l'image livree et sur celle d'essai.
set -uo pipefail; cd "$(dirname "$0")/../../.."; mkdir -p rapport; M=composants/interface/mesure; note(){ echo "$*" | tee -a rapport/resume.md; }; sudo chmod 666 /dev/kvm
[ "$MODE" = livree ] || bash scripts/image-essai.sh > rapport/image.txt 2>&1 || { note 'ECHEC image'; tail -40 rapport/image.txt; exit 1; }
S=127.0.0.1:5555; A="timeout 60 adb -s $S shell"
qemu-system-x86_64 -name halk -accel kvm -cpu n270,+lm,+syscall,+lahf_lm,+cx16 -smp 2 -m 1024 -display none -vga none -device VGA,xres=1024,yres=600,edid=on -serial file:rapport/serie.txt -qmp unix:qmp,server,nowait -netdev user,id=n0,hostfwd=tcp::5555-:5555 -device e1000,netdev=n0,id=c0 -netdev user,id=n1,net=10.9.0.0/24,restrict=on -device e1000,netdev=n1,id=c1 -device virtio-tablet-pci -audiodev none,id=a -device intel-hda -device hda-duplex,audiodev=a \
  -drive file=HALK.img,format=raw,if=none,id=h,cache=unsafe,snapshot=on -device virtio-blk,drive=h -smbios type=1,product=HALK-ESSAI-LEGER -smbios type=3,manufacturer=Essai -boot c & P=$!; echo $P > pid
for i in $(seq 50); do sleep 6; adb connect $S >/dev/null 2>&1; [ "$($A getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; done; note "demarre apres $((i*6)) s, SELinux $($A getenforce)"; [ $i = 50 ] && { (cd . && python3 -c "import sys; sys.path.insert(0,'composants/interface/mesure'); from mesure import *; photo('bloque')"); $A 'logcat -d' > rapport/logcat.txt; kill $P; exit 1; }
adb -s $S root; sleep 8; adb connect $S; sleep 25; $A 'settings put system screen_off_timeout 1800000'
timeout 1500 python3 - <<'P' 2>&1 | tee rapport/journal.txt
import sys; sys.path.insert(0,'composants/interface/mesure'); from mesure import *
def note(l): print(l,flush=True); open('rapport/resume.md','a').write(l+'\n')
def vivant():
    for _ in range(40):
        if sh('echo vivant',8).strip()=='vivant': return True
        sp.run('adb disconnect 127.0.0.1:5555; adb connect 127.0.0.1:5555',shell=True,capture_output=True); time.sleep(3)
    return False
open('m.sh','w').write('while :; do echo "== $(cat /proc/uptime)"; grep -E "MemFree|MemAvail|SwapFree|Shmem:|AnonPages|Slab:" /proc/meminfo | tr -s " " | tr "\\n" " "; echo; ps -A -o RSS,PID,NAME | sort -rn | head -9; sleep .4; done > /data/local/tmp/m.txt\n')
sp.run('adb -s 127.0.0.1:5555 push m.sh /data/local/tmp/m.sh',shell=True); sp.Popen(['adb','-s','127.0.0.1:5555','shell','nohup sh /data/local/tmp/m.sh >/dev/null 2>&1 &']); time.sleep(3)
def etape(n):
    c=sh('pidof system_server').strip(); sh('log -t ETAPE '+n); u=sh('cat /proc/uptime').split()[0]; sh('cmd uimode night no'); time.sleep(25); v=vivant(); d=sh('pidof system_server').strip(); note(f'{n} : depart {u}, '+('tient' if v and c==d else f'ARRET {c} puis {d}')); photo(n); sh('cmd uimode night yes'); time.sleep(25); vivant()
A=['com.amaze.filemanager','com.android.settings','com.android.calculator2','org.eu.droid_ng.jellyfish','com.android.gallery3d','com.android.documentsui','com.android.deskclock','com.aurora.store']
etape('sans-application')
for q in A[:3]: sh(f'monkey -p {q} -c android.intent.category.LAUNCHER 1'); time.sleep(6)
etape('trois-applications')
for q in A[3:]: sh(f'monkey -p {q} -c android.intent.category.LAUNCHER 1'); time.sleep(6)
etape('huit-applications')
open('rapport/memoire.txt','w').write(sh('cat /data/local/tmp/m.txt')); open('rapport/logcat.txt','w').write(sh('logcat -d'))
P
kill $P 2>/dev/null; true
