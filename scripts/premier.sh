#!/bin/bash
# Premier demarrage complet d'Android fait d'avance sur l'image finale, puis retrait de tout ce qui est propre a une machine.
set -euo pipefail; cd "$(dirname "$0")/.."; R=$PWD/rapport
rm -rf hote2; mkdir hote2; cat > hote2/essai.sh <<'S'
i=0; while [ $i -lt 4 ]; do [ "$(settings get secure theme_customization_overlay_packages)" != null ] && break; i=$((i+1)); sleep 5; done
echo "theme apres $i tours : $(settings get secure theme_customization_overlay_packages)"; sleep 100
# premiere ouverture des applications de base : le dessin de leurs ecrans est prepare une fois pour toutes (tres lent sur un Atom)
for a in "-a android.settings.SETTINGS" "-n com.android.calculator2/.Calculator" "-n com.android.deskclock/.DeskClock" "-a android.settings.WIFI_SETTINGS"; do am start -W $a | grep -E "Activity|TotalTime"; sleep 8; input keyevent HOME; sleep 4; done
for p in com.android.settings com.android.calculator2 com.android.deskclock; do am kill $p; done
echo "== reglages"; settings list secure | grep -vE "^android_id"; settings list global; echo "== proprietes"; getprop | grep '\[persist'
echo "== donnees"; du -sk /data/* /data/system/* /data/misc/* 2>/dev/null; pm list packages -d
for t in secure:android_id secure:bluetooth_address secure:bluetooth_name secure:advertising_id; do settings delete ${t%:*} ${t#*:}; done
cmd overlay list android | grep -iE 'accent|neutral'
# le theme HALK est enregistre : on coupe son recalcul (Monet, option 800 de SystemUI), qui redessinait tout a chaque demarrage
settings put secure systemui/flags/800 '{"type":"boolean","value":false}'; settings get secure systemui/flags/800
# les couleurs de HALK remplacent celles calculees par Android
for x in $(cmd overlay list android | sed -n 's/^\[x\] \(com.android.systemui:[a-z]*\).*/\1/p'); do cmd overlay disable --user 0 $x; done; sleep 2; touch /data/halk/couleurs; cmd overlay list android | grep systemui:
# gestionnaire de fichiers fourni avec HALK : il recoit d'avance l'acces aux fichiers, son seul role. Sans cet acces, sa corbeille l'arretait
i=0; while [ $i -lt 12 ] && ! pm path com.amaze.filemanager; do sleep 5; i=$((i+1)); done; cmd appops set --uid com.amaze.filemanager MANAGE_EXTERNAL_STORAGE allow; for p in READ WRITE; do pm grant com.amaze.filemanager android.permission.${p}_EXTERNAL_STORAGE; done; cmd appops write-settings; echo "AMAZE ACCES AUX FICHIERS : $(cmd appops get com.amaze.filemanager MANAGE_EXTERNAL_STORAGE)"
locksettings set-disabled true; echo "verrouillage desactive : $(locksettings get-disabled)"
sleep 3; echo PRET; sync
( sleep 90; sync; echo o > /proc/sysrq-trigger ) &
svc power shutdown
S
bash scripts/disque-essai.sh hote2 img/hote2.img 200M
qemu-img create -q -f qcow2 -b halk.img -F raw img/premier.qcow2
timeout 700 qemu-system-x86_64 -accel kvm -cpu Nehalem -smp 4 -m 2048 -display none -vga virtio -serial file:rapport/premier-serie.txt -nic none -smbios type=1,product=HALK-ESSAI-PREPARATION \
  -drive file=img/premier.qcow2,format=qcow2,if=none,id=h,cache=unsafe -device ide-hd,drive=h -drive file=img/hote2.img,format=raw,if=virtio,cache=unsafe || true
mkdir -p t e; sudo mount -o loop img/hote2.img t; sudo cp t/sortie.txt "$R/premier.txt" || true; sudo chmod a+r "$R/premier.txt" || true; sudo umount t; rm -f img/hote2.img
grep -q PRET "$R/premier.txt" || { echo "PREMIER DEMARRAGE SANS RESULTAT"; rm -f img/premier.qcow2; exit 1; }
sudo modprobe nbd max_part=8; sudo qemu-nbd -c /dev/nbd1 img/premier.qcow2; sleep 3
fin() { mountpoint -q e && sudo umount e; sudo qemu-nbd -d /dev/nbd1 >/dev/null; rm -f img/premier.qcow2; }; trap fin EXIT
sudo mount /dev/nbd1p2 e; D=e/HALK/data; sudo test -s $D/system/packages.xml
# identifiants, cles, journaux et statistiques : Android les recree
# (asound.state : reglage du son d'une machine sans carte son, il doit etre fait sur l'ordinateur de l'utilisateur)
for x in vendor/asound.state halk/asound.state.lock system/users/0/settings_ssaid.xml system/entropy.dat system/dropbox system/usagestats system/procstats system/graphicsstats system/netstats \
  system/batterystats.bin system/batterystats-daily.xml system/battery-history system/heapdump misc/keystore misc/gatekeeper misc/bluedroid misc/wifi misc/adb misc/logd misc/net misc/stats-data misc/stats-active-metric misc/stats-metadata \
  misc/apexdata/com.android.wifi system_ce/0/launch_params system_ce/0/recent_tasks system_ce/0/snapshots system/recent_tasks anr tombstones bootchart local/tmp; do
  if sudo test -d "$D/$x"; then sudo find "$D/$x" -mindepth 1 -delete; elif sudo test -e "$D/$x"; then sudo rm "$D/$x"; fi; done
sudo cp $D/system/locksettings.db* t/; sudo python3 -c "import sqlite3; print('verrouillage :', sqlite3.connect('t/locksettings.db').execute('select name,user,length(value) from locksettings').fetchall())"
sudo find $D/system/users/0 -name '*.fallback' -delete; sudo find $D/ssh $D/adb -type f | sed 's/^/a verifier : /'
if sudo grep -rqa android_id $D/system/users/0/; then echo "IDENTIFIANT RESTANT"; exit 1; fi
sudo ls -la $D $D/system $D/system/users/0 > "$R/premier-donnees.txt"; sudo du -sm $D
sudo umount e; sudo e2fsck -fy /dev/nbd1p2 | tail -3 || true
L=$(bash scripts/boucle.sh img/halk.img); sudo dd if=/dev/nbd1p2 of=${L}p2 bs=4M conv=fsync status=none; sudo mount ${L}p2 e; sudo fstrim e || true; sudo umount e; sudo losetup -d "$L"
echo "PREMIER DEMARRAGE FAIT D'AVANCE"
