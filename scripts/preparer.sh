#!/bin/bash
# Premier demarrage fait d'avance, a pleine vitesse : le code compile par Android est remis dans l'image systeme.
set -euo pipefail; cd "$(dirname "$0")/.."; R=$PWD/rapport
mkdir -p hote; if [ -s services-origine.jar ]; then cp services-origine.jar hote/; cp scripts/coeur-invite.sh hote/coeur.sh; fi; cat > hote/essai.sh <<'S'
sleep 25
[ -s /mnt/halktest/coeur.sh ] && sh /mnt/halktest/coeur.sh
for p in org.halk.shell com.android.systemui com.android.launcher3 com.android.settings com.android.inputmethod.latin com.android.phone com.android.providers.media.module com.android.permissioncontroller com.android.networkstack.inprocess com.android.bluetooth android.ext.services com.android.documentsui com.android.gallery3d com.android.deskclock org.eu.droid_ng.jellyfish com.android.server.telecom com.android.providers.contacts com.android.providers.calendar com.android.se com.android.shell; do
  echo "$p $(cmd package compile -m speed -f $p)"; done
# une classe refusee par Android ne s'ouvrirait jamais : la fabrication s'arrete (verifie apres l'arret de la machine)
logcat -d | grep -E 'Verifier rejected|Verification error|VerifyError' | sed 's/^/REFUS /' | cut -c1-300 | sort -u -k8 | head -40
sync; cd /data/dalvik-cache && ls -laR . && tar -cf /mnt/halktest/cache.tar x86_64 x86; cd /data; tar -cf /mnt/halktest/donnees.tar system/package_cache dalvik-cache/x86_64/apex@*
sync; echo PRET
sync; sleep 2; echo o > /proc/sysrq-trigger
S
bash scripts/disque-essai.sh hote img/hote.img 1500M
qemu-img create -q -f qcow2 -b halk.img -F raw img/prepa.qcow2
timeout 600 qemu-system-x86_64 -accel kvm -cpu Nehalem -smp 4 -m 3072 -display none -vga virtio -serial file:rapport/preparation-serie.txt -nic none -smbios type=1,product=HALK-ESSAI-PREPARATION \
  -drive file=img/prepa.qcow2,format=qcow2,if=none,id=h,cache=unsafe -device ide-hd,drive=h -drive file=img/hote.img,format=raw,if=virtio,cache=unsafe || true
mkdir -p t; sudo mount -o loop img/hote.img t; sudo cp t/sortie.txt "$R/preparation.txt" || echo vide > "$R/preparation.txt"; sudo chmod a+r "$R/preparation.txt"
if grep -E '^REFUS .*(deskclock|documentsui|gallery3d|settings|swiperefresh|com.android.server|selection.GridModel|org.halk|systemui.volume|systemui.globalactions)' "$R/preparation.txt"; then echo "CODE CORRIGE REFUSE PAR ANDROID"; sudo umount t; rm -f img/prepa.qcow2 img/hote.img; exit 1; fi
if ! sudo test -s t/cache.tar || ! grep -q PRET "$R/preparation.txt"; then echo "PREPARATION SANS RESULTAT"; sudo umount t; rm -f img/prepa.qcow2 img/hote.img; exit 1; fi
[ -d scripts ] && sudo cp t/donnees.tar img/donnees.tar || true
if [ -s services-origine.jar ]; then for e in odex vdex art; do sudo test -s t/services.$e && sudo cp t/services.$e services.$e; done; [ -s services.odex ]; fi
mkdir -p cache; sudo tar -C cache -xf t/cache.tar; sudo umount t; rm -f img/prepa.qcow2 img/hote.img
# system@priv-app@X@X.apk@classes.dex -> /system/priv-app/X/oat/x86_64/X.odex
n=0; for isa in x86_64 x86; do for f in $(sudo ls cache/$isa); do
  case $f in system@*@classes.dex) e=odex;; system@*@classes.vdex) e=vdex;; system@*@classes.art) e=art;; *) echo "ignore $isa/$f"; continue;; esac
  c=$(echo "${f%@classes.*}" | tr '@' '/'); src=arbre/$c; sudo test -f "$src" || { echo "source absente : $c"; continue; }
  d=$(dirname "$src")/oat/$isa; b=$(basename "$src"); sudo mkdir -p "$d"; sudo install -o 0 -g 0 -m 644 "cache/$isa/$f" "$d/${b%.*}.$e"; n=$((n+1)); done; done
if [ -s services-origine.jar ]; then for e in odex vdex art; do [ -s services.$e ] || continue; sudo install -o 0 -g 0 -m 644 services.$e arbre/system/framework/oat/x86_64/services.$e; done; echo "COEUR D'ANDROID COMPILE : $(stat -c %s services.odex) octets"; fi
echo "$n fichiers prepares"; sudo du -sm cache; sudo rm -rf cache
sudo mkfs.erofs -zlz4hc,9 -C16384 --file-contexts=etiquettes.fc img/system.img arbre >/dev/null
L=$(bash scripts/boucle.sh img/halk.img); ls -la img/system.img; sudo dd if=img/system.img of=${L}p3 bs=4M conv=fsync; rm img/system.img; if [ -s img/donnees.tar ]; then mkdir -p d; sudo mount ${L}p2 d; sudo mkdir -p d/HALK/data/system; sudo chown 1000:1000 d/HALK/data/system; sudo chmod 775 d/HALK/data/system
  sudo tar --numeric-owner -xpf img/donnees.tar -C d/HALK/data; sudo find d/HALK/data -maxdepth 3; sudo du -sm d/HALK/data; sudo umount d; sudo rm -f img/donnees.tar; fi
sudo losetup -d "$L"
