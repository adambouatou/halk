#!/bin/bash
# Temps de demarrage avant et apres l'etape 1 (IG-18), plein ecran, puis une heure de gestes au hasard (IG-13)
set -uo pipefail; cd "$(dirname "$0")/../../.."; mkdir -p rapport; M=composants/interface/mesure; note(){ echo "$*" | tee -a rapport/resume.md; }; sudo chmod 666 /dev/kvm
cp --sparse=always HALK.img avant.img; bash scripts/image-essai.sh > rapport/image.txt 2>&1 || { note 'ECHEC image'; tail -30 rapport/image.txt; exit 1; }; note "$(lscpu | sed -n 's/^Model name: *//p')"
S="127.0.0.1:5555"; A="timeout 60 adb -s $S shell"
lance(){ qemu-system-x86_64 -name halk -accel kvm -cpu n270,+lm,+syscall,+lahf_lm,+cx16 -smp 2 -m 1024 -display none -vga none -device virtio-vga,xres=1024,yres=600,edid=off -serial file:rapport/serie-$2.txt -qmp unix:qmp,server,nowait -nic user,model=e1000,hostfwd=tcp::5555-:5555 -device virtio-tablet-pci -device virtio-keyboard-pci -audiodev none,id=a -device intel-hda -device hda-duplex,audiodev=a -drive file=$1,if=none,id=h,cache=unsafe -device virtio-blk,drive=h -smbios type=1,product=HALK-ESSAI-LEGER -smbios type=3,manufacturer=Essai -boot c & P=$!
  T=$(date +%s%N); for i in $(seq 400); do sleep 1; timeout 5 adb connect $S >/dev/null 2>&1; [ "$(timeout 5 adb -s $S shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; done; DUREE=$(( ($(date +%s%N)-T)/100000000 )); }
arret(){ $A reboot -p; for i in $(seq 40); do sleep 1; kill -0 $P 2>/dev/null || break; done; kill $P 2>/dev/null; sleep 2; }
for v in avant apres; do f=HALK.img; [ $v = avant ] && f=avant.img; qemu-img create -q -f qcow2 -b $PWD/$f -F raw $v.qcow2; for k in 1 2 3; do lance $v.qcow2 $v$k; note "demarrage $v, numero $k : $((DUREE/10)),$((DUREE%10)) s"; sleep 60; [ $v$k = apres3 ] || arret; done; done
root(){ adb -s $S root; sleep 8; adb connect $S; sleep 2; }; root; $A 'settings put system screen_off_timeout 1800000; input keyevent HOME'; sleep 5
# plein ecran : la barre doit s'effacer, puis revenir
$A input keyevent 120; sleep 1; python3 - <<'P'
import sys; sys.argv=['m']; exec(open('composants/interface/mesure/mesure.py').read().split("if __name__=='__main__'")[0]); tape('print'); time.sleep(6)
u=sh("content query --uri content://media/external/images/media --projection _id"); print(u[-200:]); i=re.findall(r'_id=(\d+)',u)
if i: sh(f'am start -a android.intent.action.VIEW -d content://media/external/images/media/{i[-1]} -t image/png -n com.android.gallery3d/.app.GalleryActivity --grant-read-uri-permission'); time.sleep(12); photo('plein-ecran'); clic(500,300); time.sleep(2); photo('plein-ecran-touche'); sh('input keyevent HOME'); time.sleep(3); photo('apres-plein-ecran')
P
C1="$($A 'pgrep -f graphics[.]composer; pidof org.halk.shell; pidof surfaceflinger; pidof system_server' | tr '\r\n' '  ')"; $A 'dumpsys meminfo org.halk.shell' | grep 'TOTAL PSS' | tee -a rapport/resume.md
FIN=$(( $(date +%s)+3600 )); n=0; while [ $(date +%s) -lt $FIN ]; do n=$((n+1)); R=$(( (FIN-$(date +%s))/60 )); [ $R -lt 1 ] && break; [ $R -gt 5 ] && R=5
  G=$(MINUTES=$R GRAINE=$n timeout 420 python3 $M/hasard.py 2>&1 | tail -1); python3 -c "
import sys; sys.argv=['m']; exec(open('$M/mesure.py').read().split(\"if __name__=='__main__'\")[0]); photo('hasard-$n')" >/dev/null 2>&1
  if ! kill -0 $P 2>/dev/null; then note "tranche $n : l'ordinateur a ete eteint par un clic sur Eteindre, il est rallume"; lance apres.qcow2 h$n; sleep 40; root; C1=; else $A 'logcat -d; logcat -c' >> rapport/logcat-hasard.txt; note "tranche $n : $G gestes, $($A 'dumpsys meminfo org.halk.shell' | grep 'TOTAL PSS' | tr -s ' ')"; fi; done
C2="$($A 'pgrep -f graphics[.]composer; pidof org.halk.shell; pidof surfaceflinger; pidof system_server' | tr '\r\n' '  ')"; note "processus avant : $C1 apres : $C2"
note "IG-13 : plantages $(grep -c 'FATAL EXC\|Fatal signal' rapport/logcat-hasard.txt), dont HALK $(grep -c 'Process: org.halk.shell' rapport/logcat-hasard.txt), blocages $(grep -c 'ANR in' rapport/logcat-hasard.txt), dont HALK $(grep -c 'ANR in org.halk' rapport/logcat-hasard.txt), panneaux ouverts $(grep -c 'OUVRE' rapport/logcat-hasard.txt), erreurs $(grep -c ' E HALK' rapport/logcat-hasard.txt)"
grep -h -A12 'FATAL EXC\|ANR in' rapport/logcat-hasard.txt | head -80 > rapport/plantages.txt; $A 'input keyevent HOME'; sleep 3; python3 $M/mesure.py apres-hasard 5; gzip -9 rapport/logcat-hasard.txt; kill $P
# 2
# fenetre vide
