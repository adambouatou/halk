#!/bin/bash
# Fabrique le disque HALK : Android 12L allege, noyau HALK, installe sur ext4
set -euo pipefail; trap 'echo "ERREUR ligne $LINENO : $BASH_COMMAND"' ERR; set -E; cd "$(dirname "$0")/.."; mkdir -p rapport img; R=$PWD/rapport
sudo apt-get install -y -q erofs-utils aapt rsync squashfs-tools >/dev/null
xorriso -osirrox on -indev bliss.iso -find / -maxdepth 1 2>/dev/null | tee "$R/racine_iso.txt"
F=$(grep -oE 'system\.(sfs|efs|img)' "$R/racine_iso.txt" | head -1); xorriso -osirrox on -indev bliss.iso -extract "/$F" "img/$F" 2>/dev/null
mkdir -p m1 m2; sudo mount -o loop,ro "img/$F" m1; S=m1; [ -f m1/system.img ] && { sudo mount -o loop,ro m1/system.img m2; S=m2; }
sudo rsync -aHAX "$S/" arbre/; sudo umount m2 2>/dev/null || true; sudo umount m1; rm -f "img/$F"; sudo du -sm arbre | tee "$R/taille_avant.txt"
# inventaire des applications par nom de paquet
sudo find arbre -name '*.apk' | while read -r a; do p=$( (sudo aapt dump badging "$a" 2>/dev/null </dev/null || true) | sed -n "s/^package: name='\([^']*\)'.*/\1/p" | tail -1); echo "$p $(sudo stat -c %s "$a") $a"; done | sort > "$R/applications.txt"
while read -r p; do [ -n "$p" ] || continue; case $p in \#*) continue;; esac
  awk -v p="$p" '$1==p{print $3}' "$R/applications.txt" | while read -r a; do d=$(dirname "$a"); case $d in */app/*|*/priv-app/*) sudo rm -rf "$d"; echo "retire $p";; esac; done; done < scripts/retirer.txt | tee "$R/retires.txt"
# applications installees au premier demarrage : on garde seulement le gestionnaire de fichiers
sudo find arbre/system/etc/user_app -name '*.apk' ! -name 'amaze*' -print -delete | tee -a "$R/retires.txt"
# codec OMX 32 bits : s'arrete toutes les 5 s faute de gralloc 32 bits ; Codec2 le remplace
sudo grep -rlE 'media\.omx|omx-ffmpeg' arbre/system/etc arbre/system/vendor/etc arbre/system/system_ext/etc > "$R/omx.txt" 2>/dev/null || true
sudo find arbre -name '*.rc' -path '*init*' -exec grep -lE '^service .*(media\.omx|omx@)' {} + 2>/dev/null | while read -r f; do sudo grep -H '' "$f" >> "$R/omx.txt"; sudo rm "$f"; done || true
sudo cp arbre/system/vendor/etc/vintf/manifest.xml "$R/manifest_vendor.xml" 2>/dev/null || true; sudo chmod a+r "$R"/*
sudo python3 scripts/sans_omx.py arbre/system/vendor/etc/vintf | tee -a "$R/omx.txt"
sudo cp arbre/system/bin/lmkd "$R/lmkd.bin"; sudo chmod a+r "$R/lmkd.bin"
# modules du noyau HALK a la place de ceux de BlissOS
sudo rm -rf arbre/system/lib/modules/* ; sudo mkdir -p arbre/system/lib/modules; sudo tar -C arbre/system/lib/modules --zstd -xf sortie/modules.tar.zst; sudo find arbre/system/lib/modules -name build -delete
sudo cp scripts/halk.rc arbre/system/etc/init/halk.rc; sudo cp scripts/halk-zram.sh arbre/system/bin/halk-zram; sudo chown 0:2000 arbre/system/bin/halk-zram; sudo chmod 755 arbre/system/bin/halk-zram; sudo chmod 644 arbre/system/etc/init/halk.rc; sudo install -o 0 -g 2000 -m 755 scripts/lmkd.sh arbre/system/bin/halk-lmkd
sudo tee -a arbre/system/build.prop < scripts/halk.prop >/dev/null
rm -f img/system.img; sudo mkfs.erofs -zlz4hc,9 -C65536 img/system.img arbre >/dev/null; ls -la img | tee -a "$R/taille_avant.txt"; sudo rm -rf arbre
truncate -s 5G img/halk.img; mkfs.ext4 -q -L HALK -O ^has_journal img/halk.img; tune2fs -O has_journal img/halk.img >/dev/null 2>&1; mkdir -p d; sudo mount -o loop img/halk.img d; sudo mkdir -p d/HALK/data
sudo mv img/system.img d/HALK/; sudo cp sortie/bzImage d/HALK/kernel; sudo cp initrd-halk.img d/HALK/initrd.img; df -h d; sudo umount d
