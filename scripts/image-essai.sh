#!/bin/bash
# Mise au point rapide : remplace l'affichage, l'interface, les regles SELinux et les reglages dans une image deja construite (HALK.img), sans refaire tout Android.
set -euo pipefail; cd "$(dirname "$0")/.."; R=$PWD/rapport; mkdir -p $R; sudo apt-get install -y -q erofs-utils rsync secilc >/dev/null
bash scripts/composants.sh > $R/composants.txt 2>&1; [ -s sortie-interface/HalkShell.apk ] || bash scripts/interface.sh construire > $R/interface.txt 2>&1
L=$(bash scripts/boucle.sh HALK.img); mkdir -p sys; sudo mount -t erofs -o ro ${L}p3 sys 2>/dev/null || { mkdir -p extrait; sudo fsck.erofs --extract=extrait --preserve ${L}p3; sudo mount --bind extrait sys; }
sudo rsync -aHAX sys/ arbre/; sudo umount sys; E=arbre/system/system_ext/etc/selinux
sudo sed -i '/Regles SELinux propres a HALK/,$d' $E/system_ext_sepolicy.cil; for f in file property; do sudo grep -vxFf scripts/selinux/halk_${f}_contexts $E/system_ext_${f}_contexts > c.txt || true; sudo cp c.txt $E/system_ext_${f}_contexts; done; sudo sed -i '/user=network_stack domain=network_stack type=radio_data_file/d' $E/system_ext_seapp_contexts
for l in lib64 lib; do for f in sortie-composants/$l/*.so; do sudo install -o 0 -g 0 -m 644 "$f" "arbre/system/vendor/$l/hw/$(basename "$f")"; done; done
sudo install -m 644 scripts/halk.rc arbre/system/etc/init/halk.rc; sudo install -o 0 -g 2000 -m 755 scripts/veille.sh arbre/system/bin/halk-veille; grep -oE '^[a-z][A-Za-z0-9_.]*=' scripts/halk.prop | while read -r k; do sudo find arbre -name '*.prop' -exec sed -i "/^$(echo "$k" | sed 's/\./\\./g')/d" {} +; done; grep -E '^[a-z].*=' scripts/halk.prop | while read -r p; do sudo grep -qxF "$p" arbre/system/build.prop || echo "$p" | sudo tee -a arbre/system/build.prop; done
# noyau d'essai, avec l'ecran factice
if [ -s sortie/bzImage ]; then sudo rm -rf arbre/system/lib/modules; sudo mkdir -p arbre/system/lib/modules; sudo tar -C arbre/system/lib/modules --zstd -xf sortie/modules.tar.zst; sudo find arbre/system/lib/modules -name build -delete; mkdir -p am; sudo mount ${L}p1 am; sudo cp sortie/bzImage am/halk/kernel; sudo umount am; fi
bash scripts/alleger.sh arbre; bash scripts/sans_sse4.sh arbre; bash scripts/interface.sh poser arbre; bash scripts/corriger.sh arbre; bash scripts/signature.sh arbre; bash scripts/regles.sh arbre
sudo mkfs.erofs -zlz4 -C16384 --file-contexts=etiquettes.fc system.img arbre >/dev/null; ls -la system.img; sudo blockdev --getsize64 ${L}p3; sudo dd if=system.img of=${L}p3 bs=4M status=none; sync; sudo losetup -d $L; sudo rm -rf arbre system.img extrait; echo "IMAGE D'ESSAI PRETE"
