#!/bin/bash
# Demarre Android 12L (BlissOS 15) sur le noyau HALK, puis mesure et photographie
set -uo pipefail; cd "$(dirname "$0")/.."; mkdir -p rapport
note(){ echo "$*" | tee -a rapport/resume.md "${GITHUB_STEP_SUMMARY:-/dev/null}"; }
sudo apt-get update -q; sudo apt-get install -y -q qemu-system-x86 xorriso adb zstd imagemagick >/dev/null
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
essai(){ # nom processeur memoire noyau initrd delai
  local n=$1 s; s=$(date +%s); rm -f mon ser; echo "--- essai $n"
  qemu-system-x86_64 -accel ${ACC_ESSAI:-$ACC} -cpu "$2" -smp 2 -m "$3" -display none -vga virtio -chardev socket,id=ser,path=ser,server=on,wait=off,logfile=rapport/$n-serie.txt -serial chardev:ser -monitor unix:mon,server,nowait \
    -nic user,model=e1000,hostfwd=tcp::5555-:5555 -device virtio-tablet-pci -audiodev none,id=a -device intel-hda -device hda-duplex,audiodev=a ${8:--cdrom bliss.iso} -kernel "$4" -initrd "$5" \
    -append "root=/dev/ram0 console=ttyS0 HWACCEL=0 androidboot.selinux=permissive androidboot.enable_console=1 halk.essai=1 SLEEP_STATE=none sysrq_always_enabled ignore_loglevel DEBUG= ${7:-}" & local p=$! ok=non
  while [ $(( $(date +%s) - s )) -lt "$6" ] && kill -0 $p 2>/dev/null; do sleep 10; adb connect 127.0.0.1:5555 >/dev/null 2>&1
    [ "$(timeout 8 adb -s 127.0.0.1:5555 shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && { ok=oui; break; }; done
  note "| $n | $2 | $3 Mo | demarre : $ok | $(( $(date +%s) - s )) s |"
  if [ $ok = oui ]; then sleep 60; A="timeout 25 adb -s 127.0.0.1:5555 shell"
    { $A uname -a; $A getprop ro.build.version.release; $A getprop ro.build.version.sdk; $A cat /proc/meminfo; $A cat /sys/module/halk_sse4/parameters/count; $A dumpsys meminfo; $A ps -A -o RSS,NAME; } > rapport/$n-android.txt 2>&1
    $A cat /data/local/tmp/lmkd.txt > rapport/$n-lmkd.txt 2>&1
    $A cat /proc/uptime /proc/loadavg /proc/pressure/memory > rapport/$n-charge.txt 2>&1
    $A top -b -n 2 -d 5 -m 12 >> rapport/$n-charge.txt 2>&1
    $A logcat -d > rapport/$n-logcat.txt 2>&1; note "MemAvailable : $(grep -m1 MemAvailable rapport/$n-android.txt)"; fi
  if [ $ok = oui ]; then timeout 20 adb -s 127.0.0.1:5555 shell true || { note "$n : FIGE apres le demarrage"; python3 scripts/gel.py rapport/$n-gel.txt; }; fi
  [ $ok = non ] && python3 scripts/console.py ser rapport/$n-diagnostic.txt
  python3 - "$n" <<'P'
import socket,sys,time
try:
    s=socket.socket(socket.AF_UNIX);s.connect('mon');time.sleep(1);s.sendall(f'screendump {sys.argv[1]}.ppm\n'.encode());time.sleep(3)
except Exception as e: print(e)
P
  convert $n.ppm rapport/$n.png 2>/dev/null; kill $p 2>/dev/null; wait $p 2>/dev/null; grep -aE "Kernel panic|not syncing|Call Trace" rapport/$n-serie.txt | head -5 | tee -a rapport/resume.md; }
note "| Essai | Processeur | Memoire | Resultat | Duree |"; note "|---|---|---|---|---|"
bash scripts/image.sh > rapport/image.log 2>&1 || { note "ECHEC : fabrication de l'image"; tail -20 rapport/image.log; exit 0; }
D="-drive file=img/halk.img,format=raw,if=virtio,cache=unsafe"
essai disque-2go Nehalem 2048 sortie/bzImage initrd-halk.img 300 "SRC=HALK" "$D"
essai disque-1go Nehalem 1024 sortie/bzImage initrd-halk.img 300 "SRC=HALK" "$D"
essai disque-1go-llvmpipe Nehalem 1024 sortie/bzImage initrd-halk.img 300 "SRC=HALK MESA_LLVMPIPE=1" "$D"
ACC_ESSAI=tcg,thread=multi essai n450-emule n270,+lm,+syscall,+lahf_lm,+cx16 1024 sortie/bzImage initrd-halk.img 1500 "SRC=HALK" "$D"
exit 0
