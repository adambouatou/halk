#!/bin/bash
# Etape 0 : le menu en verre dans l'image livree le 27 decembre, a pleine vitesse puis a la vitesse d'un N450. Rien n'est livre.
set -uo pipefail; cd "$(dirname "$0")/../../.."; mkdir -p rapport; M=composants/interface/mesure; note(){ echo "$*" | tee -a rapport/resume.md; }
sudo chmod 666 /dev/kvm; gcc -O2 -o frein $M/frein.c -lpthread
case "$(lscpu)" in *7763*) N450=1400;; *9V74*) N450=1200;; *9V45*) N450=900;; *6975P*) N450=1000;; *8573C*) N450=1350;; *) N450=1200;; esac; note "$(lscpu | sed -n 's/^Model name: *//p'), part laissee $N450/10000"
A="timeout 60 adb -s 127.0.0.1:5555 shell"
qemu-system-x86_64 -name halk,debug-threads=on -accel kvm -cpu n270,+lm,+syscall,+lahf_lm,+cx16 -smp 2 -m 1024 -display none -vga none -device virtio-vga,xres=1024,yres=600,edid=off -serial file:rapport/serie.txt -qmp unix:qmp,server,nowait -nic user,model=e1000,hostfwd=tcp::5555-:5555 -device virtio-tablet-pci -audiodev none,id=a -device intel-hda -device hda-duplex,audiodev=a \
  -drive file=HALK.img,format=raw,if=none,id=h,cache=unsafe,snapshot=on -device virtio-blk,drive=h -smbios type=1,product=HALK-ESSAI-LEGER -smbios type=3,manufacturer=Essai -boot c -msg timestamp=on -trace enable=virtio_gpu_cmd_res_flush 2> images.txt & P=$!
for i in $(seq 60); do sleep 10; adb connect 127.0.0.1:5555 >/dev/null 2>&1; [ "$($A getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; done; note "demarre apres $((i*10)) s, SELinux $($A getenforce)"; sleep 40
adb -s 127.0.0.1:5555 install -g composants/interface/android/essai.apk 2>&1 | tail -3 | tee -a rapport/resume.md; $A cmd package compile -m speed -f org.halk.essai
$A 'settings put system screen_off_timeout 1800000; settings put secure immersive_mode_confirmations confirmed; logcat -c; cmd package set-home-activity org.halk.essai/.Bureau; pm disable-user --user 0 com.android.launcher3; am force-stop com.android.launcher3; input keyevent HOME'
for i in $(seq 12); do sleep 5; $A logcat -d -s HALKV:* | grep -q PRET && break; done; note "menu $($A logcat -d | grep -c 'HALKV.*PRET')"; $A 'logcat -d' > rapport/logcat-debut.txt; sleep 15
python3 $M/mesure.py rapide-bureau 20
python3 $M/mesure.py rapide-super 3 super
$A logcat -d > rapport/logcat-super.txt
$A am start -W -a android.settings.SETTINGS >/dev/null; sleep 6; python3 $M/mesure.py rapide-parametres 10; $A input keyevent HOME; sleep 3
sudo taskset -apc 0-1 $P > rapport/coeurs.txt; V=(); k=2; for t in $(grep -l "^CPU [0-9]" /proc/$P/task/*/comm); do t=${t%/comm}; t=${t##*/}; sudo taskset -pc $k $t >> rapport/coeurs.txt; V+=($k $t); k=$((k+1)); done
vitesse(){ $A 'for i in 1 2 3; do s=$(date +%s%N); x=0; while [ $x -lt 60000 ]; do x=$((x+1)); done; e=$(date +%s%N); echo -n "$(((e-s)/1000000)) "; done; s=$(date +%s%N); for k in 1 2; do (x=0; while [ $x -lt 60000 ]; do x=$((x+1)); done) & done; wait; e=$(date +%s%N); echo "puis deux ensemble $(((e-s)/1000000)) ms"' | tr -d '\r'; }
note "calcul d'essai, pleine vitesse : $(vitesse)"
sudo ./frein ${V[@]} $N450 & sleep 60; note "calcul d'essai, N450 simule : $(vitesse)"
python3 $M/mesure.py n450-bureau 50
python3 $M/mesure.py n450-super 20 super
timeout 90 adb -s 127.0.0.1:5555 shell am start -W -a android.settings.SETTINGS >/dev/null; sleep 25; python3 $M/mesure.py n450-parametres 50; 
sudo pkill frein; sleep 3; $A 'dumpsys SurfaceFlinger' > rapport/sf.txt; $A 'dumpsys meminfo org.halk.essai' > rapport/memoire.txt; $A 'logcat -d' > rapport/logcat-fin.txt; $A 'dumpsys window windows' | grep -A12 HALK > rapport/fenetres.txt
gzip -9 < images.txt > rapport/images.txt.gz; note "plantages $(grep -c 'FATAL EXC\|Fatal signal' rapport/logcat-*.txt | tr '\n' ' ')"; kill $P; python3 $M/analyse.py rapport | tee -a rapport/resume.md
