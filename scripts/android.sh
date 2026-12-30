#!/bin/bash
# Demarre Android 12L (BlissOS 15) sur le noyau HALK, puis mesure et photographie
set -uo pipefail; cd "$(dirname "$0")/.."; mkdir -p rapport
note(){ echo "$*" | tee -a rapport/resume.md "${GITHUB_STEP_SUMMARY:-/dev/null}"; }
sudo apt-get update -q; sudo apt-get install -y -q qemu-system-x86 xorriso adb zstd imagemagick ovmf >/dev/null
sudo chmod 666 /dev/kvm 2>/dev/null; ACC=tcg; [ -w /dev/kvm ] && ACC=kvm; note "Acceleration : $ACC"
if [ ! -s bliss.iso ]; then
  curl -fsSL "https://sourceforge.net/projects/blissos-x86/rss?path=/Official/BlissOS15" -o rss.xml
  grep -oE 'https://[^<"]+\.iso/download' rss.xml | sort -u > rapport/iso_disponibles.txt
  U=$(grep -iE 'foss' rapport/iso_disponibles.txt | grep -viE 'v3|surface|gapps' | sort -V | tail -1); [ -n "$U" ] || { note "ECHEC : aucune ISO FOSS trouvee"; exit 1; }
  note "ISO : $U"; curl -fL --retry 5 -o bliss.iso "$U" || { rm -f bliss.iso; note "ECHEC : telechargement"; exit 1; }
fi
sha256sum bliss.iso | tee -a rapport/resume.md; xorriso -indev bliss.iso -find / -type f 2>/dev/null | head -60 > rapport/contenu_iso.txt; cat rapport/contenu_iso.txt
xorriso -osirrox on -indev bliss.iso -extract /initrd.img initrd.img -extract /kernel noyau_bliss 2>/dev/null; chmod u+w initrd.img noyau_bliss
# modules HALK ajoutes a l'initrd par concatenation
mkdir -p a/lib/modules; tar -C a/lib/modules --zstd -xf sortie/modules.tar.zst; (cd a; find . | cpio -o -H newc 2>/dev/null | gzip) > mod.gz; cat initrd.img mod.gz > initrd-halk.img
ECHECS=0
# part d'un coeur donnee a chaque fil pour obtenir la vitesse d'un Atom N450 (PassMark mono-fil 279, 352 avec ses deux fils), selon le processeur du serveur
case "$(lscpu)" in *7763*) N450=1400;; *9V74*) N450=1200;; *9V45*) N450=900;; *6975P*) N450=1000;; *8573C*) N450=1350;; *) N450=1200;; esac
note "Banc d'essai du serveur : $(python3 -c "
import time
def f():
    a=time.perf_counter(); s=0
    for i in range(20000000): s+=i*i%7
    return time.perf_counter()-a
print(round(min(f() for _ in range(3)),2),'s')")"
note "Atom N450 simule : $N450/10000 de $(lscpu | sed -n 's/^Model name: *//p')"
essai(){ # nom processeur memoire noyau initrd delai
  local n=$1 s; s=$(date +%s); rm -f mon ser; echo "--- essai $n"
  local amorce=(-kernel "$4" -initrd "$5" -append "root=/dev/ram0 console=ttyS0 HWACCEL=0 androidboot.selinux=permissive androidboot.enable_console=1 halk.essai=1 SLEEP_STATE=none sysrq_always_enabled ignore_loglevel DEBUG= ${7:-}")
  [ "$4" = disque ] && amorce=(-boot c)
  qemu-system-x86_64 -name halk,debug-threads=on -accel ${ACC_ESSAI:-$ACC} -cpu "$2" -smp 2 -m "$3" -display none -vga ${VGA:-virtio} -chardev socket,id=ser,path=ser,server=on,wait=off,logfile=rapport/$n-serie.txt -serial chardev:ser -monitor unix:mon,server,nowait \
    -nic user,model=e1000,hostfwd=tcp::5555-:5555 -device virtio-tablet-pci -audiodev ${SON:-none,id=a} ${CARTE:--device intel-hda -device hda-duplex,audiodev=a} ${8:--cdrom bliss.iso} "${amorce[@]}" & local p=$! ok=non
  if [ -n "${BRIDE:-}" ]; then for x in $(seq 60); do [ "$(grep -l "^CPU [0-9]" /proc/$p/task/*/comm 2>/dev/null | wc -l)" -ge 2 ] && break; sleep .5; done; sleep 1; C=/sys/fs/cgroup/halk; echo +cpu | sudo tee /sys/fs/cgroup/cgroup.subtree_control >/dev/null; sudo mkdir -p $C; echo $p | sudo tee $C/cgroup.procs >/dev/null; sudo mkdir -p $C/v; echo threaded | sudo tee $C/v/cgroup.type >/dev/null; echo +cpu | sudo tee $C/cgroup.subtree_control >/dev/null
    for t in /proc/$p/task/*; do grep -q "^CPU [0-9]" $t/comm && echo ${t##*/} | sudo tee $C/v/cgroup.threads; done; echo "$((BRIDE*2)) 20000" | sudo tee $C/v/cpu.max; note "$n : fils brides $(wc -l < $C/v/cgroup.threads), limite $(cat $C/v/cpu.max)"; fi
  while [ $(( $(date +%s) - s )) -lt "$6" ] && kill -0 $p 2>/dev/null; do sleep 10; adb connect 127.0.0.1:5555 >/dev/null 2>&1
    [ "$(timeout 20 adb -s 127.0.0.1:5555 shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && { ok=oui; break; }; done
  note "| $n | $2 | $3 Mo | demarre : $ok | $(( $(date +%s) - s )) s |"
  [ $n = wifi ] && { adb -s 127.0.0.1:5555 root; sleep 6; adb connect 127.0.0.1:5555; sleep 2; timeout 30 adb -s 127.0.0.1:5555 shell 'mkdir -p /mnt/halktest; mount -t ext4 $(blkid /dev/block/[hmnsv]* | grep HALKTEST | cut -d: -f1 | head -1) /mnt/halktest; setsid sh -c "sh /mnt/halktest/essai.sh 2>&1 | cat > /mnt/halktest/sortie.txt; sync" >/dev/null 2>&1 < /dev/null &'; sleep 250; }
  if [ $ok = oui ]; then sleep ${ATTENTE:-60}; adb -s 127.0.0.1:5555 root >/dev/null; sleep 6; adb connect 127.0.0.1:5555 >/dev/null; A="timeout 25 adb -s 127.0.0.1:5555 shell"; $A settings put system screen_off_timeout 1800000
    { $A uname -a; $A getprop ro.build.version.release; $A getprop ro.build.version.sdk; $A cat /proc/meminfo; $A cat /sys/module/halk_sse4/parameters/count /sys/module/halk_sse4/parameters/exceptions; $A cat /sys/module/halk_sse4/parameters/histo; $A cat /proc/vmstat; $A dumpsys meminfo; $A ps -A -o RSS,LABEL,NAME; } > rapport/$n-android.txt 2>&1
    $A cat /data/local/tmp/lmkd.txt > rapport/$n-lmkd.txt 2>&1; $A cat /data/local/tmp/temps.txt > rapport/$n-temps.txt; $A cat /data/local/tmp/amorcage.txt > rapport/$n-amorcage.txt
    note "$n : empreinte de l'identifiant $($A settings get secure android_id | sha256sum | cut -c1-10)"
    note "$n : lancements d'Android rates $($A logcat -d | grep -c 'JNI_CreateJavaVM failed'), delai $($A getprop ro.hw_timeout_multiplier | tr -d '\r')"
    note "$n : interface redessinee $($A logcat -d | grep -c 'Config changes=80000000') fois"
    note "$n : chien de garde $($A logcat -d | grep -c 'WATCHDOG KILLING'), services tues par lmkd $($A logcat -d | grep 'lowmemorykiller: Kill' | grep -cE 'oom_score_adj (-|[0-9] |[0-9][0-9] |1[0-9][0-9] )')"
    [ -n "${BRIDE:-}" ] && $A 'cat /proc/[0-9]*/stat 2>/dev/null' > rapport/$n-cpu1.txt
    [ -n "${BRIDE:-}" ] && note "$n : premiere ouverture des Parametres, comme un utilisateur : $(timeout 90 adb -s 127.0.0.1:5555 shell 'am start -W -a android.settings.SETTINGS' | grep -E 'LaunchState|TotalTime' | tr -d '\r' | tr '\n' ' ')"
    [ -n "${BRIDE:-}" ] && { $A 'cat /proc/[0-9]*/stat 2>/dev/null' > rapport/$n-cpu2.txt; note "$n : processeur pendant cette ouverture (centiemes de s) : $(python3 scripts/cpu.py rapport/$n-cpu1.txt rapport/$n-cpu2.txt)"; }
    [ -f scripts/essai-profil ] && { $A input keyevent HOME; sleep 15; timeout 170 adb -s 127.0.0.1:5555 shell 'am force-stop com.android.settings; atrace --async_start -b 16384 gfx view am dalvik res wm; am start -W -a android.settings.SETTINGS; sleep 3; ps -T -o TID,TIME,CMD -p $(pidof com.android.settings); atrace --async_stop -z -o /data/local/tmp/t.z >/dev/null' > rapport/$n-profil.txt; timeout 100 adb -s 127.0.0.1:5555 pull /data/local/tmp/t.z rapport/$n-trace.z; adb -s 127.0.0.1:5555 root; sleep 8; adb connect 127.0.0.1:5555; sleep 3; note "$n : b43 $(timeout 200 adb -s 127.0.0.1:5555 shell 'id -u; S=; su 0 true 2>/dev/null && S="su 0"; $S halk-b43 essai 5 2>&1 | tail -2' | tr -d '\r' | tr '\n' ' ')"; }
    [ -n "${BRIDE:-}" ] && { for x in 1 2; do note "$n : Parametres ouverts en $(timeout 90 adb -s 127.0.0.1:5555 shell 'am force-stop com.android.settings; am start -W -a android.settings.SETTINGS' | grep -E 'TotalTime' | tr -d '\r')"; done; $A sync; }
    $A cat /proc/uptime /proc/loadavg /proc/pressure/memory > rapport/$n-charge.txt 2>&1
    $A dumpsys SurfaceFlinger > rapport/$n-sf.txt 2>&1
    $A top -b -n 2 -d 5 -m 20 >> rapport/$n-charge.txt 2>&1
    note "$n : defauts de page $($A cat /proc/vmstat | tr -d "\r" | grep -E "^(pgmajfault|pswpin|pswpout|workingset_refault_file|workingset_refault_anon) " | tr "\n" " ")"
    note "$n : $($A logcat -d | grep -c 'ANR in') ANR, $($A logcat -d | grep -c 'Fatal signal\|FATAL EXC') plantages, SSE4 $($A cat /sys/module/halk_sse4/parameters/count)"
    grep -a 'halk_sse4: ech' rapport/$n-serie.txt > rapport/$n-ech.txt
    $A logcat -d > rapport/$n-logcat.txt 2>&1; note "MemAvailable : $(grep -m1 MemAvailable rapport/$n-android.txt)"; fi
  [ $ok = oui ] && [ -n "${USAGE:-}" ] && { timeout 1500 python3 scripts/usage.py $n; cat rapport/$n-usage.md >> rapport/resume.md; for m in "stable : BON" "Clavier : texte recu" "Page web : affichee"; do grep -q "$m" rapport/$n-usage.md || { note "$n : ECHEC ($m)"; ECHECS=$((ECHECS+1)); }; done; grep -qE "ECHEC \||\| OUI \|" rapport/$n-usage.md && { note "$n : une application a echoue"; ECHECS=$((ECHECS+1)); }; $A logcat -d > rapport/$n-logcat-usage.txt 2>&1; $A cat /data/local/tmp/pilotes.txt > rapport/$n-pilotes.txt; }
  [ $ok = oui ] && [ -n "${CLES:-}" ] && for f in vfat exfat ntfs; do python3 -c "import socket,time; s=socket.socket(socket.AF_UNIX); s.connect('mon'); time.sleep(1); s.sendall(b'device_add usb-storage,bus=ue.0,drive=u$f,id=c$f\n'); time.sleep(2)"; sleep 20
    o=ECHEC; for u in $($A sm list-volumes public | tr -d '\r' | awk '$2=="mounted"{print $3}'); do D=content://com.android.externalstorage.documents/document/$u%3Abonjour.txt # comme l'application Fichiers
      $A "content read --uri $D" </dev/null 2>/dev/null | grep -q "bonjour $f" && { $A "echo ecrit | content write --uri $D" </dev/null; [ "$($A "content read --uri $D" </dev/null | head -c 5)" = ecrit ] && o=ecrit; break; }; done
    if [ "$o" = ecrit ]; then note "cle $f : lue et ecrite"; else note "cle $f : ECHEC ($($A sm list-volumes public | tr -d '\r' | tr '\n' ' '))"; ECHECS=$((ECHECS+1)); fi; done
  [ $ok = oui ] && [ -n "${VEILLE:-}" ] && { timeout -k 5 $((900+VEILLE*25)) python3 scripts/veille.py $n $VEILLE ${MODE_VEILLE:-}; cat rapport/$n-veille.md >> rapport/resume.md; grep -q 'VEILLE : BON' rapport/$n-veille.md || ECHECS=$((ECHECS+1)); }
  if [ $ok = oui ]; then timeout 20 adb -s 127.0.0.1:5555 shell true || { note "$n : FIGE apres le demarrage"; python3 scripts/gel.py rapport/$n-gel.txt; }; fi
  [ $ok = non ] && python3 scripts/console.py ser rapport/$n-diagnostic.txt
  python3 - "$n" <<'P'
import socket,sys,time
try:
    s=socket.socket(socket.AF_UNIX);s.connect('mon');time.sleep(1);s.sendall(f'screendump {sys.argv[1]}.ppm\n'.encode());time.sleep(3)
except Exception as e: print(e)
P
  convert $n.ppm rapport/$n.png 2>/dev/null; local lum; lum=$(convert $n.ppm -colorspace Gray -format '%[fx:int(1000*standard_deviation)]' info: 2>/dev/null || echo 0)
  if [ "${lum:-0}" -ge 15 ]; then note "$n : affichage correct ($lum)"; else note "$n : ECRAN NOIR ($lum)"; ECHECS=$((ECHECS+1)); fi; [ $ok = oui ] || ECHECS=$((ECHECS+1)); kill $p 2>/dev/null; wait $p 2>/dev/null; sed -i '/type=13[0-9][0-9] audit/d' rapport/$n-serie.txt; note "$n : refus SELinux hors console d'essai $(grep 'avc:  denied' rapport/$n-serie.txt | grep -vcE 'scontext=u:r:(su|shell|halk)|default_prop')"; [ -s $n.wav ] && { python3 scripts/son.py $n.wav | tee -a rapport/resume.md | tee son.txt; grep -q PRESENT son.txt || ECHECS=$((ECHECS+1)); }; rm -f $n.wav; grep -aE "Kernel panic|not syncing|Call Trace" rapport/$n-serie.txt | head -5 | tee -a rapport/resume.md; }
note "| Essai | Processeur | Memoire | Resultat | Duree |"; note "|---|---|---|---|---|"
bash scripts/composants.sh > rapport/composants.log 2>&1 || { note "ECHEC : composants Rust"; tail -30 rapport/composants.log; exit 0; }
bash scripts/image.sh > rapport/image.log 2>&1 || { note "ECHEC : fabrication de l'image"; tail -20 rapport/image.log; exit 0; }
[ -n "${IMAGE_SEULE:-}" ] && { mkdir -p livraison-usb; mv img/halk.img livraison-usb/HALK.img; note "image fabriquee, sans essais"; exit 0; }
V="-drive file=img/halk.img,format=raw,if=none,id=h,cache=unsafe,snapshot=on"
cp /usr/share/OVMF/OVMF_VARS_4M.fd vars.fd
# marque du boitier : sans elle, Android-x86 reconnait QEMU et ne lance pas les services des vrais ordinateurs
B="-smbios type=3,manufacturer=Essai"; E="-smbios type=1,product=HALK-ESSAI $B"; EV="-smbios type=1,product=HALK-ESSAI-VEILLE $B"
n450(){
  qemu-img create -q -f qcow2 -b halk.img -F raw img/n450.qcow2
  W="-drive file=img/n450.qcow2,format=qcow2,if=none,id=h,cache=unsafe,throttling.bps-read=25000000,throttling.bps-write=10000000,throttling.iops-total=1500 -device virtio-blk,drive=h -smbios type=1,product=HALK-ESSAI-LEGER $B"
  for i in 1 2; do BRIDE=$N450 essai n450-demarrage$i n270,+lm,+syscall,+lahf_lm,+cx16 1024 disque - 900 "" "$W"; done
  sudo modprobe nbd max_part=8; sudo qemu-nbd -r -c /dev/nbd0 img/n450.qcow2; sleep 3; mkdir -p t; sudo mount -o ro /dev/nbd0p1 t && { for r in t/rapport/*.txt; do sudo cp "$r" "rapport/cle-$(basename "$r")"; done; ls t/rapport; sudo umount t; }; sudo qemu-nbd -d /dev/nbd0; sudo chmod a+r rapport/*; note "Rapport ecrit sur la cle : $(ls rapport/cle-* 2>/dev/null | wc -l) fichier(s)"; rm -f img/n450.qcow2; }
deux_demarrages(){ # le deuxieme demarrage reprend les reglages (son...) enregistres par le premier
  qemu-img create -q -f qcow2 -b halk.img -F raw img/deux.qcow2; local D="-drive file=img/deux.qcow2,format=qcow2,if=none,id=h,cache=unsafe -device ide-hd,drive=h $E" x
  for x in bios-ide-1go bios-ide-2e-demarrage; do USAGE=1 SON=wav,id=a,path=$x.wav essai $x Nehalem 1024 disque - 300 "" "$D"; done; rm -f img/deux.qcow2; }
cles(){ # cles USB branchees en marche : lecture et ecriture comme une application
  sudo apt-get install -y -q exfatprogs ntfs-3g dosfstools >/dev/null; local f u o p=""; : > cles.txt
  for f in vfat exfat ntfs; do truncate -s 300M img/$f.img; case $f in vfat) mkfs.vfat -F32 img/$f.img;; exfat) mkfs.exfat img/$f.img;; ntfs) mkfs.ntfs -F -Q img/$f.img;; esac >/dev/null
    mkdir -p t; sudo mount -o loop img/$f.img t && { echo "bonjour $f" | sudo tee t/bonjour.txt >/dev/null; sudo umount t; }; p="$p -drive file=img/$f.img,format=raw,if=none,id=u$f"; done
  CLES=1 essai cles-usb Nehalem 1024 disque - 300 "" "$V -device ide-hd,drive=h $E -device usb-ehci,id=ue $p"; }
wifi(){ # point d'acces WPA2 simule dans la machine, Android s'y connecte
  bash scripts/wifi-hote.sh wifi && bash scripts/disque-essai.sh wifi img/wifi.img 200M
  essai wifi Nehalem 2048 disque - 200 "" "$V -device ide-hd,drive=h $E -drive file=img/wifi.img,format=raw,if=virtio,cache=unsafe"
  mkdir -p t; sudo mount -o loop img/wifi.img t && { sudo cp t/sortie.txt rapport/wifi-sortie.txt; sudo cp t/ap/hostapd.log rapport/wifi-hostapd.txt; sudo chmod a+r rapport/*; sudo umount t; }
  sed -n '/== ping/,/== mauvais/p' rapport/wifi-sortie.txt | grep -q ' 0% packet loss' && note "Wi-Fi WPA2 : connecte ($(head -1 rapport/wifi-sortie.txt))" || { note "Wi-Fi WPA2 : ECHEC"; ECHECS=$((ECHECS+1)); }; }
if [ -f scripts/mode-rapide ]; then # mise au point : un seul essai, rien n'est livre
lscpu | grep -E "Model name|MHz" | tee -a rapport/resume.md
  if [ -f scripts/essai-droits ]; then # SELinux : releve de tous les refus, sur les differents materiels
    H="-device ahci,id=a0 -device ide-hd,drive=h,bus=a0.0"
    USAGE=1 SON=wav,id=a,path=bios-ide-1go.wav essai bios-ide-1go Nehalem 1024 disque - 300 "" "$V -device ide-hd,drive=h $E"
    VGA=std MODE_VEILLE=leger VEILLE=3 essai veille-secours Nehalem 1024 disque - 300 "" "$V $H -smbios type=1,product=HALK-ESSAI-VEILLE-SECOURS $B"
    VGA=std VEILLE=3 essai veille-sata Nehalem 1024 disque - 300 "" "$V $H $EV"
    wifi
    note "Refus SELinux : $(cat rapport/*-serie.txt | grep -c 'avc:  denied')"; note "Echecs : $ECHECS, mode rapide"; exit 0; fi
  if [ -f scripts/essai-premier ]; then W="$V,throttling.bps-read=25000000,throttling.bps-write=10000000,throttling.iops-total=1500 -device virtio-blk,drive=h -smbios type=1,product=HALK-ESSAI-LEGER $B"
    for i in 1 2 3; do BRIDE=$N450 essai n450-premier$i n270,+lm,+syscall,+lahf_lm,+cx16 1024 disque - 900 "" "$W"; done; note "Mode rapide : aucune image livree"; exit 0; fi
  [ -f scripts/essai-usage ] && { USAGE=1 SON=wav,id=a,path=bios-ide-1go.wav essai bios-ide-1go Nehalem 1024 disque - 300 "" "$V -device ide-hd,drive=h $E"; note "Echecs : $ECHECS, mode rapide"; exit 0; }
  if [ -f scripts/essai-veille ]; then P="-drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd -drive if=pflash,format=raw,file=vars.fd"; X="-device qemu-xhci -device usb-storage,drive=h,bootindex=1"; H="-device ahci,id=a0 -device ide-hd,drive=h,bus=a0.0"
    N="-device nec-usb-xhci,msix=off,msi=on -device usb-storage,drive=h,bootindex=1" # l'emulation MSI-X de QEMU ne survit pas a la veille (meme blocage avec le noyau d'Ubuntu)
    VGA=std VEILLE=5 essai veille-sata Nehalem 1024 disque - 300 "" "$V $H $EV"
    VGA=std MODE_VEILLE=leger VEILLE=10 CARTE="-device AC97,audiodev=a" essai veille-secours Nehalem 1024 disque - 300 "" "$V $H -smbios type=1,product=HALK-ESSAI-VEILLE-SECOURS $B"
    qemu-img create -q -f qcow2 -b halk.img -F raw img/n450.qcow2; W="-drive file=img/n450.qcow2,format=qcow2,if=none,id=h,cache=unsafe,throttling.bps-read=25000000,throttling.bps-write=10000000,throttling.iops-total=1500 -device virtio-blk,drive=h -smbios type=1,product=HALK-ESSAI-LEGER $B"
    for i in 1 2; do BRIDE=$N450 essai n450-premier$i n270,+lm,+syscall,+lahf_lm,+cx16 1024 disque - 900 "" "$W"; done; note "Mode rapide"; exit 0; fi
  [ -f scripts/essai-wifi ] && wifi
  n450
  [ -f scripts/essai-tcg ] && ACC_ESSAI=tcg,thread=multi essai n450-tcg n270,+lm,+syscall,+lahf_lm,+cx16 1024 disque - 1500 "" "$V -device ide-hd,drive=h $E"
  note "Mode rapide : aucune image livree"; exit 0
fi
deux_demarrages
VGA=std USAGE=1 SON=wav,id=a,path=virtualbox-secours-1go.wav CARTE="-device AC97,audiodev=a" essai virtualbox-secours-1go Nehalem 1024 disque - 200 "" "$V -device ahci,id=a0 -device ide-hd,drive=h,bus=a0.0 -smbios type=1,product=HALK-ESSAI-SECOURS $B"
VGA=std essai uefi-usb-2go Nehalem 2048 disque - 200 "" "$V -device qemu-xhci -device usb-storage,drive=h,bootindex=1 $E -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd -drive if=pflash,format=raw,file=vars.fd"
VGA=std essai uefi-secours-2go Nehalem 2048 disque - 200 "" "$V -device qemu-xhci -device usb-storage,drive=h,bootindex=1 -smbios type=1,product=HALK-ESSAI-SECOURS $B -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd -drive if=pflash,format=raw,file=vars.fd"
n450
ACC_ESSAI=tcg,thread=multi essai n450-bios-usb n270,+lm,+syscall,+lahf_lm,+cx16 1024 disque - 1500 "" "$V -device usb-ehci,id=u -device usb-storage,bus=u.0,drive=h,bootindex=1 $E"
VGA=std MODE_VEILLE=leger VEILLE=10 CARTE="-device AC97,audiodev=a" essai veille-secours Nehalem 1024 disque - 300 "" "$V -device ahci,id=a0 -device ide-hd,drive=h,bus=a0.0 -smbios type=1,product=HALK-ESSAI-VEILLE-SECOURS $B"
VGA=std VEILLE=100 essai veille-usb Nehalem 1024 disque - 300 "" "$V -device usb-ehci,id=u -device usb-storage,bus=u.0,drive=h,bootindex=1 $EV"
cles
wifi
essai port-adb-ferme Nehalem 1024 disque - 90 "" "$V -device ide-hd,drive=h"; ECHECS=$((ECHECS-1)) # adb doit rester muet : "non" attendu
note "Echecs : $ECHECS"; [ $ECHECS -eq 0 ] || { note "IMAGE NON LIVREE"; exit 0; }
mkdir -p livraison-usb livraison-virtualbox
qemu-img convert -O vdi img/halk.img livraison-virtualbox/HALK.vdi; mv img/halk.img livraison-usb/HALK.img; cp LISEZMOI.txt livraison-usb/; cp LISEZMOI.txt livraison-virtualbox/; ls -la livraison-* | tee -a rapport/resume.md
exit 0
