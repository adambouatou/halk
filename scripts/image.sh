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
# gestionnaire de fichiers : version officielle qui ne s'arrete plus quand on la quitte aussitot ouverte ; meme signataire que celle de l'image, donc ses mises a jour marchent toujours
curl -fsSL --retry 5 -o amaze.apk https://github.com/TeamAmaze/AmazeFileManager/releases/download/v3.11.5/app-fdroid-release.apk; echo "5c533403116d46c413a591e7ebfdabab5f9c1f889f2b644c2c475b6f8c64ebc1  amaze.apk" | sha256sum -c -
for f in amaze.apk arbre/system/etc/user_app/amaze.apk; do sudo "$(ls -d "${ANDROID_HOME:-/usr/local/lib/android/sdk}"/build-tools/3*/ | sort -V | tail -1)/apksigner" verify --print-certs "$f" | grep -q aff656d7ca84d71254d272c55fb420edf172b2549de14f5ccefd5a82528df554; done; sudo install -o 0 -g 0 -m 644 amaze.apk arbre/system/etc/user_app/amaze.apk
# sonneries : Android les analyse toutes au demarrage ; on garde celles par defaut, trois de chaque et les sons de l'interface
G=$(sudo grep -rhoE '^ro.config.(ringtone|notification_sound|alarm_alert)=.*' --include='*.prop' arbre | cut -d= -f2 | sort -u | paste -sd'|' || true); echo "sons par defaut : $G"
for d in ringtones notifications alarms; do i=0; sudo find arbre -path "*/media/audio/$d/*" -type f | sort > sons.txt; while read -r f; do b=$(basename "$f"); if echo "$b" | grep -qxE "${G:-aucun}"; then continue; fi; i=$((i+1)); [ $i -le 3 ] || sudo rm "$f"; done < sons.txt; echo "$d : $(wc -l < sons.txt) puis $(sudo find arbre -path "*/media/audio/$d/*" -type f | wc -l)"; done
# codec OMX 32 bits : s'arrete toutes les 5 s faute de gralloc 32 bits ; Codec2 le remplace
sudo grep -rlE 'media\.omx|omx-ffmpeg' arbre/system/etc arbre/system/vendor/etc arbre/system/system_ext/etc > "$R/omx.txt" 2>/dev/null || true
sudo find arbre -name '*.rc' -path '*init*' -exec grep -lE '^service .*(media\.omx|omx@)' {} + 2>/dev/null | while read -r f; do sudo grep -H '' "$f" >> "$R/omx.txt"; sudo rm "$f"; done || true
sudo cp arbre/system/vendor/etc/vintf/manifest.xml "$R/manifest_vendor.xml" 2>/dev/null || true; sudo chmod a+r "$R"/*
sudo python3 scripts/sans_omx.py arbre/system/vendor/etc/vintf | tee -a "$R/omx.txt"
sudo cp arbre/system/bin/lmkd "$R/lmkd.bin"; sudo chmod a+r "$R/lmkd.bin"
sudo cp arbre/system/etc/init.sh "$R/init_iso.sh"; sudo chmod a+r "$R/init_iso.sh"
sudo find arbre/system/vendor/etc/init arbre/system/etc/init -name '*thermal*intel*.rc' -print -delete
# affichage HALK : choisi par Android des que l'acceleration graphique est coupee
sudo find arbre/system -path '*/hw/*' \( -name 'gralloc*' -o -name 'hwcomposer*' -o -name '*mapper*' -o -name '*composer*' \) > "$R/affichage_iso.txt"
if [ ! -f scripts/sans-affichage-halk ]; then for l in lib64 lib; do
  for f in sortie-composants/$l/*.so; do sudo install -o 0 -g 0 -m 644 "$f" "arbre/system/vendor/$l/hw/$(basename "$f")"; done; done; fi
# modules du noyau HALK a la place de ceux de BlissOS
sudo rm -rf arbre/system/lib/modules/* ; sudo mkdir -p arbre/system/lib/modules; sudo tar -C arbre/system/lib/modules --zstd -xf sortie/modules.tar.zst; sudo find arbre/system/lib/modules -name build -delete; sudo find arbre/system/lib/modules -name 'vkms.ko*' -delete # ecran factice, pour les essais seulement
sudo cp scripts/halk.rc arbre/system/etc/init/halk.rc; sudo cp scripts/halk-zram.sh arbre/system/bin/halk-zram; sudo chown 0:2000 arbre/system/bin/halk-zram; sudo chmod 755 arbre/system/bin/halk-zram; sudo chmod 644 arbre/system/etc/init/halk.rc; sudo install -o 0 -g 2000 -m 755 scripts/lmkd.sh arbre/system/bin/halk-lmkd; sudo install -o 0 -g 2000 -m 755 scripts/essai.sh arbre/system/bin/halk-essai; sudo install -o 0 -g 2000 -m 755 scripts/rapport.sh arbre/system/bin/halk-rapport
bash scripts/firmware.sh
# 64 bits seulement : un seul Android en memoire au lieu de deux
sudo python3 scripts/zygote64.py arbre/system/etc/init/hw
sudo python3 scripts/demarrage.py arbre; sudo install -o 0 -g 2000 -m 755 scripts/vitesse.sh arbre/system/bin/halk-vitesse; sudo install -o 0 -g 2000 -m 755 scripts/elan.sh arbre/system/bin/halk-elan
sudo find arbre -name '*.prop' -exec sed -i -E 's/^ro.zygote=.*/ro.zygote=zygote64/; s/^(ro\.[a-z_.]*cpu\.abilist)=.*/\1=x86_64,arm64-v8a/; s/^(ro\.[a-z_.]*cpu\.abilist32)=.*/\1=/' {} +
sudo grep -rhE '^ro.zygote|abilist' --include='*.prop' arbre | sort | uniq -c || true
# les proprietes ro. ne se fixent qu'une fois : on retire les definitions precedentes
grep -oE '^[a-z][A-Za-z0-9_.]*=' scripts/halk.prop | while read -r k; do sudo find arbre -name '*.prop' -exec sed -i "/^$(echo "$k" | sed 's/\./\\./g')/d" {} +; done
bash scripts/demarre.sh
bash scripts/reglages.sh || echo "PARAMETRES NON MODIFIES"
bash scripts/accueil.sh || echo "ACCUEIL NON CORRIGE : version d'origine gardee"
# outil libre b43-fwcutter (sources Ubuntu), pour les cartes Broadcom b43
W=$(mktemp -d); curl -fsSL --retry 5 -o $W/f.tar.bz2 http://archive.ubuntu.com/ubuntu/pool/main/b/b43-fwcutter/b43-fwcutter_019.orig.tar.bz2; tar -C $W -xf $W/f.tar.bz2; (cd $W/b43-fwcutter-019; gcc -O2 -static -std=gnu99 -D_BSD_SOURCE -DFWCUTTER_VERSION=19 -march=x86-64 -o ../fwcutter fwcutter.c md5.c)
sudo install -o 0 -g 2000 -m 755 $W/fwcutter arbre/system/bin/halk-fwcutter; sudo install -o 0 -g 2000 -m 755 scripts/b43.sh arbre/system/bin/halk-b43; sudo install -o 0 -g 2000 -m 755 scripts/barre.sh arbre/system/bin/halk-barre; sudo install -o 0 -g 2000 -m 755 scripts/veille.sh arbre/system/bin/halk-veille
bash scripts/capot.sh
bash scripts/interface.sh construire > $R/interface.txt 2>&1; bash scripts/interface.sh poser arbre
bash scripts/alleger.sh arbre
bash scripts/sans_sse4.sh arbre
bash scripts/corriger.sh arbre
convert -size 1024x640 gradient:'#17465a'-'#0a1a24' -quality 88 fond.jpg; sudo install -m 644 fond.jpg arbre/system/etc/halk-fond.jpg; sudo install -m 644 scripts/halk-composants.xml arbre/system/etc/sysconfig/halk-composants.xml
sudo install -o 0 -g 2000 -m 755 scripts/temps.sh arbre/system/bin/halk-temps
sudo tee -a arbre/system/build.prop < scripts/halk.prop >/dev/null
# detection du materiel (init.sh d'Android-x86), avec les groupes dont elle a besoin (sans passe-droit sur les fichiers des autres) : dans le domaine SELinux de HALK et non dans celui d'init
printf '#!/system/bin/sh\n. /system/etc/init.sh\n' > materiel.sh; sudo install -o 0 -g 2000 -m 755 materiel.sh arbre/system/bin/halk-materiel
sudo sed -i -E 's#exec u:r:init:s0 -- /system/bin/logwrapper /system/bin/sh /system/etc/init.sh#exec - root root system audio wifi bluetooth input graphics log -- /system/bin/halk-materiel#' arbre/init.*.rc; sudo grep -n halk-materiel arbre/init.*.rc
# alsa_ctl : verrou deplace dans le dossier de HALK (meme longueur ; pas a cote de ses reglages, ou il se bloquerait lui-meme), le dossier d'essai d'adb lui est interdit
for f in $(sudo find arbre/system -name alsa_ctl -type f); do sudo grep -c -a '/data/local/tmp' $f; sudo sed -i 's#/data/local/tmp#/data/halk/////#g' $f; echo "verrou deplace : $f"; done
sudo sed -i '/^service btattach /,/^$/{/seclabel/d}' arbre/init.*.rc; sudo grep -A5 '^service btattach' arbre/init.*.rc
bash scripts/signature.sh arbre
bash scripts/regles.sh arbre
rm -f img/system.img; sudo mkfs.erofs -zlz4hc,9 -C16384 --file-contexts=etiquettes.fc img/system.img arbre >/dev/null; ls -la img | tee -a "$R/taille_avant.txt"
# disque amorcable : MBR, FAT32 (GRUB pour BIOS, UEFI 64 et UEFI 32, noyau), ext4 (Android et donnees)
sudo apt-get install -y -q grub-pc-bin grub-efi-amd64-bin grub-efi-ia32-bin dosfstools mtools >/dev/null
truncate -s 5G img/halk.img
# 1 : demarrage (FAT32), 2 : donnees (ext4), 3 : systeme (EROFS, lu directement, sans double cache)
T=$(( ($(stat -c %s img/system.img)/1048576 + 260) * 2048 )); D=$(( 5*1024*2048 - 411648 - T ))
printf 'label: dos\nstart=2048, size=409600, type=c, bootable\nstart=411648, size=%d, type=83\nstart=%d, type=83\n' $D $((411648+D)) | sudo sfdisk -q img/halk.img
L=$(bash scripts/boucle.sh img/halk.img); sudo mkfs.vfat -F32 -n HALKBOOT ${L}p1 >/dev/null; sudo mkfs.ext4 -q -L HALK -O project,quota -E quotatype=usrquota:grpquota:prjquota ${L}p2
python3 scripts/initrd.py; mkdir -p b d; sudo mount ${L}p1 b; sudo mount ${L}p2 d; sudo mkdir -p d/HALK/data b/halk b/EFI/BOOT b/grub; sudo mkdir -m 771 d/HALK/data/dalvik-cache; sudo mkdir -m 711 d/HALK/data/dalvik-cache/x86_64 d/HALK/data/dalvik-cache/x86
sudo dd if=img/system.img of=${L}p3 bs=4M status=none; rm img/system.img; sudo touch d/HALK/partition; sudo cp sortie/bzImage b/halk/kernel; sudo cp initrd-disque.img b/halk/initrd.img; sudo cp scripts/grub.cfg b/grub/grub.cfg
sudo grub-install --target=i386-pc --boot-directory=b --no-floppy --modules="part_msdos fat" "$L"
echo 'search --no-floppy --file --set=root /halk/kernel
configfile /grub/grub.cfg' > g.cfg
for x in x86_64-efi:BOOTX64 i386-efi:BOOTIA32; do grub-mkstandalone -O ${x%:*} --install-modules="part_msdos part_gpt fat search search_fs_file configfile linux normal all_video gfxterm font echo test sleep reboot halt smbios video video_bochs video_cirrus" --modules="part_msdos fat" -o ${x#*:}.EFI "boot/grub/grub.cfg=g.cfg"; sudo cp ${x#*:}.EFI b/EFI/BOOT/; done
df -h b d; sudo umount b d; sudo losetup -d "$L"; ls -la img

[ -f scripts/sans-preparation ] || bash scripts/preparer.sh || { echo "PREPARATION EN ECHEC"; exit 1; }
[ -f scripts/sans-preparation ] || bash scripts/premier.sh || echo "PREMIER DEMARRAGE NON FAIT : image livree telle quelle"
sudo rm -rf arbre
