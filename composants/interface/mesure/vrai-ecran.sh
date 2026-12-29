#!/bin/bash
# Le chemin des vrais ecrans (changement d'image au rythme de la carte graphique), a la vitesse d'un N450 : le noyau fournit un ecran factice dont le rythme est exact, et donne l'heure de chaque image.
set -uo pipefail; cd "$(dirname "$0")/../../.."; mkdir -p rapport; M=composants/interface/mesure; note(){ echo "$*" | tee -a rapport/resume.md; }; sudo chmod 666 /dev/kvm; export HAUT=768
bash scripts/image-essai.sh > rapport/image.txt 2>&1 || { note 'ECHEC image'; tail -30 rapport/image.txt; exit 1; }; gcc -O2 -o frein $M/frein.c -lpthread
case "$(lscpu)" in *7763*) N450=1400;; *9V74*) N450=1200;; *9V45*) N450=900;; *6975P*) N450=1000;; *8573C*) N450=1350;; *) N450=1200;; esac; note "vrai ecran : $(lscpu | sed -n 's/^Model name: *//p')"
A="timeout 60 adb -s 127.0.0.1:5555 shell"
qemu-system-x86_64 -name halk,debug-threads=on -accel kvm -cpu n270,+lm,+syscall,+lahf_lm,+cx16 -smp 2 -m 1024 -display none -vga virtio -serial file:rapport/serie.txt -qmp unix:qmp,server,nowait -nic user,model=e1000,hostfwd=tcp::5555-:5555 -device virtio-tablet-pci -audiodev none,id=a -device intel-hda -device hda-duplex,audiodev=a \
  -drive file=HALK.img,format=raw,if=none,id=h,cache=unsafe,snapshot=on -device virtio-blk,drive=h -smbios type=1,product=HALK-ESSAI-LEGER -smbios type=3,manufacturer=Essai -boot c & P=$!
for i in $(seq 60); do sleep 10; adb connect 127.0.0.1:5555 >/dev/null 2>&1; [ "$($A getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; done; sleep 20; $A "cmd notification post -t 'Copie terminee' a Documents"; adb -s 127.0.0.1:5555 root; sleep 8; adb connect 127.0.0.1:5555; sleep 2
note "$($A 'uname -r; f=$(find /system/lib/modules -name "vkms.ko*" | head -1); modprobe -d /system/lib/modules/$(uname -r) vkms || insmod $f; sleep 2; ls /dev/dri | tr "\n" " "; setprop hwc.essai.vkms 1; setprop hwc.essai.depart 1; stop; sleep 3; logcat -c; pkill -f "graphics[.]composer@2"; sleep 2; setprop sys.boot_completed 0; start' | tr '\r\n' '  ')"
for i in $(seq 40); do sleep 4; $A logcat -d -s HALK:* | grep -q PRET && break; done; sleep 20; $A 'settings put system screen_off_timeout 1800000'; note "$($A logcat -d -s halk-affichage:* | grep 'ecran card' | tail -1)"
j(){ $A dumpsys SurfaceFlinger | grep 'halk-hwc :' | head -1 | grep -o 'interface.*'; }
python3 $M/mesure.py rapide-bureau 20; note "pleine vitesse : $(j)"
# le pilote des netbooks (i915) change d'image dans une file prioritaire du noyau (nice -20) ; l'ecran factice, dans la file ordinaire : on lui donne la meme priorite
( while kill -0 $P 2>/dev/null; do $A 'for p in $(pgrep "^kworker/u"); do renice -n -20 -p $p; done' >/dev/null 2>&1; sleep 20; done ) &
sudo taskset -apc 0-1 $P > rapport/coeurs.txt; V=(); k=2; for t in $(grep -l "^CPU [0-9]" /proc/$P/task/*/comm); do t=${t%/comm}; t=${t##*/}; sudo taskset -pc $k $t >> rapport/coeurs.txt; V+=($k $t); k=$((k+1)); done
un(){ $A 't(){ date +%s%N | cut -c6-13; }; f(){ x=0; while [ $x -lt '$1' ]; do x=$((x+1)); done; }; s=$(t); for k in '$2'; do f & done; wait; e=$(t); echo $(( (1$e-1$s) ))' | tr -d '\r'; }
U1=$(un 60000 1); U2=$(un 60000 "1 2"); U1=$(un 60000 1); C1=3050; # un N450 n'a qu'une vitesse : meme duree sur tous les serveurs (la plus severe des valeurs relevees)
 C2=$((C1*100/63)); note "calcul d'essai a pleine vitesse : $U1 ms, a deux $U2 ms ; voulu pour un N450 : $C1 ms, a deux $C2 ms"
S=$((N450/5)); D=$((S*63/100)); for tour in 1 2 3 4 5 6; do sudo ./frein ${V[@]} $S $D & sleep 4; M1=$(un 60000 1); M2=$(un 60000 "1 2"); note "reglage $tour : $S et $D us sur 2 ms -> $M1 ms, a deux $M2 ms"
  [ $((M1*100/C1)) -ge 95 -a $((M1*100/C1)) -le 105 -a $((M2*100/C2)) -ge 95 -a $((M2*100/C2)) -le 106 ] && break; [ $tour = 6 ] && break; sudo pkill frein; sleep 1; S=$((S*M1/C1)); D=$((D*M2/C2)); done; sleep 30
python3 $M/mesure.py n450-bureau 60; note "N450, bureau : $(j)"; python3 $M/mesure.py n450-acces 40 rapide; python3 $M/mesure.py n450-notifs 40 notifs; note "N450, acces rapide et notifications : $(j)"
timeout 90 adb -s 127.0.0.1:5555 shell am start -W -a android.settings.SETTINGS >/dev/null; sleep 25; python3 $M/mesure.py n450-parametres 60; note "N450, sur une application : $(j)"
sudo pkill frein; $A 'logcat -d' > rapport/logcat-fin.txt; $A dumpsys SurfaceFlinger > rapport/sf.txt; note "$(grep -c 'montree' rapport/logcat-fin.txt) image(s) montree(s) trop longtemps, plantages $(grep -c 'FATAL EXC' rapport/logcat-fin.txt)"; kill $P
# 1798493828
# 2
# 3
# 4
# 5
# base 29 dec
# base 2
# fenetre vide
