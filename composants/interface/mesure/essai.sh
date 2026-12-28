#!/bin/bash
# Etape 0 : le menu en verre dans l'image livree le 27 decembre, a pleine vitesse puis a la vitesse d'un N450. Rien n'est livre.
set -uo pipefail; cd "$(dirname "$0")/../../.."; mkdir -p rapport; M=composants/interface/mesure; note(){ echo "$*" | tee -a rapport/resume.md; }
sudo chmod 666 /dev/kvm; bash scripts/composants.sh > rapport/composants.txt 2>&1 || { note 'ECHEC composants'; exit 1; }; gcc -O2 -o frein $M/frein.c -lpthread; gcc -O2 -o garde $M/garde.c -lpthread; sudo ./garde > rapport/arrets.txt &
case "$(lscpu)" in *7763*) N450=1400;; *9V74*) N450=1200;; *9V45*) N450=900;; *6975P*) N450=1000;; *8573C*) N450=1350;; *) N450=1200;; esac; note "$(lscpu | sed -n 's/^Model name: *//p'), part laissee $N450/10000"
A="timeout 60 adb -s 127.0.0.1:5555 shell"
qemu-system-x86_64 -name halk,debug-threads=on -accel kvm -cpu n270,+lm,+syscall,+lahf_lm,+cx16 -smp 2 -m 1024 -display none -vga none -device virtio-vga,xres=1024,yres=600,edid=off -serial file:rapport/serie.txt -qmp unix:qmp,server,nowait -nic user,model=e1000,hostfwd=tcp::5555-:5555 -device virtio-tablet-pci -audiodev none,id=a -device intel-hda -device hda-duplex,audiodev=a \
  -drive file=HALK.img,format=raw,if=none,id=h,cache=unsafe,snapshot=on -device virtio-blk,drive=h -smbios type=1,product=HALK-ESSAI-LEGER -smbios type=3,manufacturer=Essai -boot c -msg timestamp=on -trace enable=virtio_gpu_cmd_res_flush 2> images.txt & P=$!
for i in $(seq 60); do sleep 10; adb connect 127.0.0.1:5555 >/dev/null 2>&1; [ "$($A getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; done; note "demarre apres $((i*10)) s, SELinux $($A getenforce)"; sleep 40
# composant d'affichage allege, touche Super et francais : poses par-dessus l'image, dans cette machine d'essai seulement
D="adb -s 127.0.0.1:5555"; $D root; sleep 8; adb connect 127.0.0.1:5555; sleep 2
$D push sortie-composants/lib64/hwcomposer.default.so /data/local/tmp/hwc.so; $A grep -nE "'^key +(125|126) '" /system/usr/keylayout/Generic.kl | tee -a rapport/resume.md
$A 'cd /data/local/tmp; sed -E "s/^key +125 .*/key 125   META_LEFT/" /system/usr/keylayout/Generic.kl > g.kl; O=/vendor/lib64/hw/hwcomposer.default.so; K=/system/usr/keylayout/Generic.kl
  c(){ ls -Z $1 | cut -d" " -f1; }; chcon $(c $O) hwc.so; chcon $(c $K) g.kl; chmod 644 hwc.so g.kl; setprop persist.sys.locale fr-FR; setprop qemu.hw.mainkeys 1; stop; sleep 3
  nsenter -t 1 -m -- mount --bind $PWD/hwc.so $(realpath $O); nsenter -t 1 -m -- mount --bind $PWD/g.kl $K; pkill -f "graphics[.]composer@2";  sleep 2; setprop sys.boot_completed 0; start'
for i in $(seq 40); do sleep 4; [ "$($A getprop sys.boot_completed | tr -d '\r')" = 1 ] && break; done; sleep 25
note "affichage allege en place : $($A 'cat /proc/$(pgrep -f "graphics[.]composer@2" | head -1)/maps | grep -c "hwc.so\|hwcomposer"; sha256sum /vendor/lib64/hw/hwcomposer.default.so | cut -c1-12' | tr '\r\n' '  ') attendu $(sha256sum sortie-composants/lib64/hwcomposer.default.so | cut -c1-12), $($A getprop persist.sys.locale)"
# barre d'etat d'Android : hauteur nulle (le bureau HALK a deja l'heure, le reseau et la batterie)
$A 'n=0; for r in status_bar_height status_bar_height_default status_bar_height_portrait status_bar_height_landscape; do n=$((n+1)); cmd overlay fabricate --target android --name HalkBarre$n android:dimen/$r 0x05 0x1; cmd overlay enable --user 0 com.android.shell:HalkBarre$n; done; cmd overlay list | grep -i halk; pkill -f com.android.systemui' 2>&1 | tee -a rapport/resume.md; sleep 12
note "barre d'etat : $($A 'dumpsys window' | grep -E 'ITYPE_(STATUS|NAVIGATION)_BAR.*frame' | sort -u | head -3 | tr -s ' ' | tr '\n' ' ')"
adb -s 127.0.0.1:5555 install -g composants/interface/android/essai.apk 2>&1 | tail -3 | tee -a rapport/resume.md; $A cmd package compile -m speed -f org.halk.essai
$A 'settings put system screen_off_timeout 1800000; settings put secure immersive_mode_confirmations confirmed; logcat -c; cmd package set-home-activity org.halk.essai/.Bureau; pm disable-user --user 0 com.android.launcher3; am force-stop com.android.launcher3; input keyevent HOME'
for i in $(seq 12); do sleep 5; $A logcat -d -s HALKV:* | grep -q PRET && break; done; note "menu $($A logcat -d | grep -c 'HALKV.*PRET')"; $A 'logcat -d' > rapport/logcat-debut.txt; sleep 15
grep -q 'HALKV.*PRET' rapport/logcat-debut.txt || { note 'ECHEC : le menu ne demarre pas'; $A 'ps -A' > rapport/ps.txt; $A 'logcat -d -b all' > rapport/logcat-tout.txt; kill $P; exit 1; }
python3 $M/mesure.py fonctions 0 fonctions | tee -a rapport/resume.md; { grep -q 'clic : 11/11, au clavier : 3/3' rapport/resume.md && grep -q 'clavier rendu : 5/5' rapport/resume.md; } || { note 'ECHEC : le menu ne repond pas'; $A 'logcat -d' > rapport/logcat-fin.txt; $A 'dumpsys input' > rapport/entrees.txt; $A 'dumpsys SurfaceFlinger' > rapport/sf.txt; note "$(grep -h 'halk-hwc :' rapport/sf.txt | head -1)"; kill $P; exit 1; }
[ -f $M/diagnostic ] && touch diag
[ -f diag ] || { $A input keyevent HOME; sleep 5; python3 $M/mesure.py rapide-bureau 20; }
python3 $M/mesure.py rapide-super 3 super
$A logcat -d > rapport/logcat-super.txt
$A am start -W -a android.settings.SETTINGS >/dev/null; sleep 6; python3 $M/mesure.py rapide-parametres 10; $A input keyevent HOME; sleep 3
$A 'dumpsys SurfaceFlinger' > rapport/sf-rapide.txt; note "$(grep -h 'halk-hwc :' rapport/sf-rapide.txt | head -1)"
sudo taskset -apc 0-1 $P > rapport/coeurs.txt; V=(); k=2; for t in $(grep -l "^CPU [0-9]" /proc/$P/task/*/comm); do t=${t%/comm}; t=${t##*/}; sudo taskset -pc $k $t >> rapport/coeurs.txt; V+=($k $t); k=$((k+1)); done
# calcul identique avec un fil, puis avec deux : le ralentisseur est regle jusqu'a obtenir les durees d'un N450
un(){ $A 't(){ date +%s%N | cut -c6-13; }; f(){ x=0; while [ $x -lt '$1' ]; do x=$((x+1)); done; }; s=$(t); for k in '$2'; do f & done; wait; e=$(t); echo $(( (1$e-1$s) ))' | tr -d '\r'; }
U1=$(un 60000 1); U2=$(un 60000 "1 2"); U1=$(un 60000 1); C1=3050; # un N450 n'a qu'une vitesse : meme duree sur tous les serveurs (la plus severe des valeurs relevees)
 C2=$((C1*100/63)); note "calcul d'essai a pleine vitesse : $U1 ms, a deux $U2 ms ; voulu pour un N450 : $C1 ms, a deux $C2 ms"
S=$((N450/5)); D=$((S*63/100)); for tour in 1 2 3 4 5 6; do sudo ./frein ${V[@]} $S $D & sleep 4; M1=$(un 60000 1); M2=$(un 60000 "1 2"); note "reglage $tour : $S et $D us sur 2 ms -> $M1 ms, a deux $M2 ms"
  [ $((M1*100/C1)) -ge 95 -a $((M1*100/C1)) -le 105 -a $((M2*100/C2)) -ge 95 -a $((M2*100/C2)) -le 106 ] && break; [ $tour = 6 ] && break; sudo pkill frein; sleep 1; S=$((S*M1/C1)); D=$((D*M2/C2)); done; sleep 30
if [ -f diag ]; then $A 'logcat -G 16M; setprop dalvik.vm.lockprof.threshold 60; getprop | grep -i lockprof'
  (timeout 1500 adb -s 127.0.0.1:5555 shell 'cat /proc/bus/input/devices | grep -B5 -A5 kbd | grep Handlers; getevent -lt' > rapport/evenements.txt) &
  python3 $M/mesure.py n450-super 250 super; $A 'logcat -d -v threadtime -b all' | gzip -9 > rapport/logcat-tout.gz; gzip -9 < images.txt > rapport/images.txt.gz; sudo pkill frein; kill $P; exit 0; fi
T='for f in /proc/[0-9]*/task/[0-9]*/stat; do cat $f; done 2>/dev/null'; $A "$T" > rapport/fils1.txt
python3 $M/mesure.py n450-bureau 50
$A "$T" > rapport/fils2.txt; python3 $M/fils.py rapport/fils1.txt rapport/fils2.txt | tee -a rapport/resume.md
python3 $M/mesure.py n450-super 20 super
python3 $M/mesure.py n450-recherche 0 frappe
timeout 90 adb -s 127.0.0.1:5555 shell am start -W -a android.settings.SETTINGS >/dev/null; sleep 25; python3 $M/mesure.py n450-parametres 50
python3 $M/mesure.py n450-souris 30 souris
python3 $M/mesure.py n450-repos 10 clic 8
sudo pkill frein; sleep 3; $A 'dumpsys SurfaceFlinger' > rapport/sf.txt; $A 'input keyevent HOME; sleep 3; dumpsys SurfaceFlinger' > rapport/sf-bureau.txt; $A 'dumpsys meminfo org.halk.essai' > rapport/memoire.txt; $A 'logcat -d' > rapport/logcat-fin.txt; $A 'dumpsys window windows' | grep -A12 HALK > rapport/fenetres.txt
note "$(grep -h 'halk-hwc :' rapport/sf.txt | head -1)"; gzip -9 < images.txt > rapport/images.txt.gz; note "plantages $(grep -c 'FATAL EXC\|Fatal signal' rapport/logcat-*.txt | tr '\n' ' ')"; kill $P; for x in bureau parametres; do for z in 560x310+8+222 1008x52+8+540; do note "aspect, $x, zone $z : $(convert rapport/rapide-$x.png -crop $z +repage r1.png; convert rapport/n450-$x.png -crop $z +repage r2.png; compare -metric AE r1.png r2.png null: 2>&1) pixel(s) differents"; done; done
python3 $M/analyse.py rapport | tee -a rapport/resume.md; EX=12 python3 $M/bilan.py rapport | tee -a rapport/resume.md
