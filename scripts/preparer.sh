#!/bin/bash
# Premier demarrage fait d'avance, a pleine vitesse : le code compile par Android est remis dans l'image systeme.
set -euo pipefail; cd "$(dirname "$0")/.."; R=$PWD/rapport
mkdir -p hote; cat > hote/essai.sh <<'S'
sleep 25
for p in com.android.systemui com.android.launcher3 com.android.settings com.android.inputmethod.latin com.android.phone com.android.providers.media.module com.android.permissioncontroller com.android.networkstack.inprocess com.android.bluetooth android.ext.services com.android.documentsui org.eu.droid_ng.jellyfish com.android.server.telecom com.android.providers.contacts com.android.providers.calendar com.android.se com.android.shell; do
  echo "$p $(cmd package compile -m speed -f $p)"; done
sync; cd /data/dalvik-cache && ls -laR . && tar -cf /mnt/halktest/cache.tar x86_64 x86
sync; echo PRET
sync; sleep 2; echo o > /proc/sysrq-trigger
S
bash scripts/disque-essai.sh hote img/hote.img 1500M
qemu-img create -q -f qcow2 -b halk.img -F raw img/prepa.qcow2
timeout 600 qemu-system-x86_64 -accel kvm -cpu Nehalem -smp 4 -m 3072 -display none -vga virtio -serial file:rapport/preparation-serie.txt -nic none -smbios type=1,product=HALK-ESSAI \
  -drive file=img/prepa.qcow2,format=qcow2,if=none,id=h,cache=unsafe -device ide-hd,drive=h -drive file=img/hote.img,format=raw,if=virtio,cache=unsafe || true
mkdir -p t; sudo mount -o loop img/hote.img t; sudo cp t/sortie.txt "$R/preparation.txt" || echo vide > "$R/preparation.txt"; sudo chmod a+r "$R/preparation.txt"
if ! sudo test -s t/cache.tar || ! grep -q PRET "$R/preparation.txt"; then echo "PREPARATION SANS RESULTAT"; sudo umount t; rm -f img/prepa.qcow2 img/hote.img; exit 0; fi
mkdir -p cache; sudo tar -C cache -xf t/cache.tar; sudo umount t; rm -f img/prepa.qcow2 img/hote.img
# system@priv-app@X@X.apk@classes.dex -> /system/priv-app/X/oat/x86_64/X.odex
n=0; for isa in x86_64 x86; do for f in $(sudo ls cache/$isa); do
  case $f in system@*@classes.dex) e=odex;; system@*@classes.vdex) e=vdex;; system@*@classes.art) e=art;; *) echo "ignore $isa/$f"; continue;; esac
  c=$(echo "${f%@classes.*}" | tr '@' '/'); src=arbre/$c; sudo test -f "$src" || { echo "source absente : $c"; continue; }
  d=$(dirname "$src")/oat/$isa; b=$(basename "$src"); sudo mkdir -p "$d"; sudo install -o 0 -g 0 -m 644 "cache/$isa/$f" "$d/${b%.*}.$e"; n=$((n+1)); done; done
echo "$n fichiers prepares"; sudo du -sm cache; sudo rm -rf cache
sudo mkfs.erofs -zlz4hc,9 -C65536 img/system.img arbre >/dev/null
L=$(sudo losetup -Pf --show img/halk.img); mkdir -p d; sudo mount ${L}p2 d; sudo rm d/HALK/system.img; sudo mv img/system.img d/HALK/; df -h d; sudo umount d; sudo losetup -d "$L"
