#!/bin/bash
# Ou passe le temps de demarrage : releve de tout le processeur, du noyau a l'accueil, a pleine vitesse, puis duree a la vitesse d'un N450.
set -uo pipefail; cd "$(dirname "$0")/../../.."; mkdir -p rapport; note(){ echo "$*" | tee -a rapport/resume.md; }; sudo chmod 666 /dev/kvm; S=127.0.0.1:5555; A="timeout 60 adb -s $S shell"
note "$(lscpu | sed -n 's/^Model name: *//p')"
case "$(lscpu)" in *7763*) V=1400;; *9V74*) V=1200;; *9V45*) V=900;; *6975P*) V=1000;; *8573C*) V=1350;; *) V=1200;; esac
[ -n "${SANS_ESSAI:-}" ] || bash scripts/image-essai.sh > rapport/image.txt 2>&1 || { note 'ECHEC image'; tail -40 rapport/image.txt; exit 1; }
lance(){ # nom, type de machine, part de coeur (0 : pleine vitesse), image
  rm -f qmp mon; qemu-system-x86_64 -name halk,debug-threads=on -accel ${ACC:-kvm} -cpu n270,+lm,+syscall,+lahf_lm,+cx16 -smp 2 -m 1024 -display none -vga none -device virtio-vga,xres=1024,yres=600,edid=off -serial file:rapport/$1-serie.txt -monitor unix:mon,server,nowait -nic user,model=e1000,hostfwd=tcp::5555-:5555 -device virtio-tablet-pci -audiodev none,id=a -device intel-hda -device hda-duplex,audiodev=a \
    -drive file=$4,format=raw,if=none,id=h,cache=unsafe,snapshot=on,throttling.bps-read=25000000,throttling.bps-write=10000000,throttling.iops-total=1500 -device virtio-blk,drive=h -smbios type=1,product=$2 -smbios type=3,manufacturer=Essai -boot c & P=$!; T=$(date +%s)
  if [ $3 != 0 ]; then for x in $(seq 60); do [ "$(grep -l "^CPU [0-9]" /proc/$P/task/*/comm 2>/dev/null | wc -l)" -ge 2 ] && break; sleep .5; done; C=/sys/fs/cgroup/halk; echo +cpu | sudo tee /sys/fs/cgroup/cgroup.subtree_control >/dev/null; sudo mkdir -p $C; echo $P | sudo tee $C/cgroup.procs >/dev/null; sudo mkdir -p $C/v; echo threaded | sudo tee $C/v/cgroup.type >/dev/null; echo +cpu | sudo tee $C/cgroup.subtree_control >/dev/null
    for t in /proc/$P/task/*; do grep -q "^CPU [0-9]" $t/comm && echo ${t##*/} | sudo tee $C/v/cgroup.threads >/dev/null; done; echo "$3 10000" | sudo tee $C/v/cpu.max >/dev/null; fi
  for i in $(seq 250); do sleep 2; adb connect $S >/dev/null 2>&1; [ "$(timeout 10 adb -s $S shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; done; D=$(( $(date +%s)-T )); }
etapes(){ $A 'logcat -d -b events -v monotonic' | grep -aE 'boot_progress|sf_|wm_boot|sysui' > rapport/$1-etapes.txt; $A 'cat /proc/uptime; logcat -d -v monotonic' > rapport/$1-logcat.txt; $A 'cat /proc/[0-9]*/stat 2>/dev/null' > rapport/$1-cpu.txt; }
fin(){ kill $P; wait $P 2>/dev/null; sleep 2; }
if [ -z "${SANS_PROFIL:-}" ]; then
  cp HALK.img profil.img; L=$(bash scripts/boucle.sh profil.img); mkdir -p s2; sudo mount -t erofs -o ro ${L}p3 s2; sudo rsync -aHAX s2/ arbre2/; sudo umount s2
  N=$(ls -d ${ANDROID_NDK_LATEST_HOME:-$ANDROID_HOME/ndk/*}/simpleperf/bin/android/x86_64/simpleperf | tail -1); sudo install -o 0 -g 2000 -m 755 "$N" arbre2/system/bin/simpleperf
  printf '#!/system/bin/sh\nmkdir -p /data/halk; echo 0 > /proc/sys/kernel/kptr_restrict; echo -1 > /proc/sys/kernel/perf_event_paranoid; exec simpleperf record -a -e cpu-clock -f 997 --duration ${1:-40} -o /data/halk/perf.data > /data/halk/perf.txt 2>&1\n' | sudo tee arbre2/system/bin/halk-profil >/dev/null; sudo chmod 755 arbre2/system/bin/halk-profil
  printf 'on early-init\n    write /sys/module/halk_sse4/parameters/trace 1009\n\non post-fs-data\n    exec_background - root root -- /system/bin/halk-profil\n' | sudo tee arbre2/system/etc/init/profil.rc >/dev/null; sudo chmod 644 arbre2/system/etc/init/profil.rc
  sudo mkfs.erofs -zlz4 -C16384 --file-contexts=etiquettes.fc s2.img arbre2 >/dev/null; sudo dd if=s2.img of=${L}p3 bs=4M status=none; sync; sudo losetup -d $L; sudo rm -rf arbre2 s2.img
  lance profil HALK-ESSAI-PREPARATION 0 profil.img; note "profil, pleine vitesse : accueil apres $D s"; adb -s $S root; sleep 5; adb connect $S; sleep 30; $A 'cat /data/halk/perf.txt'; etapes profil
  R="timeout 300 adb -s $S shell simpleperf report -i /data/halk/perf.data"; $R --sort comm,pid > rapport/profil-programmes.txt 2>&1; $R --sort comm,tid,dso > rapport/profil-fils.txt 2>&1; $R --sort comm,dso,symbol > rapport/profil-fonctions.txt 2>&1; gzip -9 rapport/profil-fonctions.txt rapport/profil-fils.txt; head -40 rapport/profil-programmes.txt; fin
  # vrai processeur sans SSE4 (calcule par logiciel) : quels programmes demandent encore l'emulation du noyau
  ACC=tcg,thread=multi lance sse4 HALK-ESSAI-PREPARATION 0 profil.img; note "processeur sans SSE4 (simulation lente) : accueil apres $D s"; note "instructions emulees au demarrage : $($A cat /sys/module/halk_sse4/parameters/count | tr -d '\r'), exceptions : $($A cat /sys/module/halk_sse4/parameters/exceptions | tr -d '\r')"
  grep -a 'halk_sse4: ech' rapport/sse4-serie.txt | sed -E 's/^\[[^]]*\] //' > rapport/sse4.txt; gzip -9 rapport/sse4-serie.txt; fin; rm -f profil.img; fi
for n in 1 2 ${PASSAGES:-}; do lance n450-$n HALK-ESSAI-LEGER $V HALK.img; note "vitesse N450, passage $n : accueil apres $D s"; sleep 5; etapes n450-$n; fin; done
cat rapport/n450-1-etapes.txt
