#!/system/bin/sh
# Essais seulement : suit lmkd depuis le demarrage
grep -q halk.essai=1 /proc/cmdline || grep -q HALK-ESSAI /sys/class/dmi/id/product_name || exit 0
echo 40000 > /sys/module/halk_sse4/parameters/trace
mkdir -p /data/local/tmp; o=/data/local/tmp/lmkd.txt; echo "debut" > $o; chmod 666 $o
logcat -v uptime -s lowmemorykiller:V lmkd:V | head -n 400 >> $o &
logcat -v uptime -b main,system,events | grep -E 'SystemServerTiming|SystemServiceManager|Zygote  |PackageManager|Start proc|dex2oat took|boot_progress|ANR|Displayed|Watchdog|PackageDexOpt|ActivityManager: Slow' > /data/local/tmp/amorcage.txt &
( while [ "$(getprop sys.boot_completed)" != 1 ]; do echo "@ $(cat /proc/uptime) $(grep -E '^(MemFree|MemAvailable|SwapFree)' /proc/meminfo | tr -s ' ' | cut -d' ' -f2 | tr '\n' ' ') $(grep -E '^(pgpgin|workingset_refault_file|pswpin) ' /proc/vmstat | cut -d' ' -f2 | tr '\n' ' ')"; sleep 10; done
  echo "== processeur au demarrage complet $(cat /proc/uptime)"; cat /proc/stat | head -1
  cat /proc/[0-9]*/stat 2>/dev/null | sed -E 's/^([0-9]+) \((.*)\) . /\1 \2 /; ' | awk '{n=NF; print $(n-38)+$(n-37), $2, $3}' | sort -rn | head -40
  echo "== lectures"; for p in /proc/[0-9]*; do echo "$(grep ^read_bytes $p/io 2>/dev/null | cut -d' ' -f2) $(cat $p/comm 2>/dev/null)"; done | sort -rn | head -25 ) > /data/local/tmp/temps.txt 2>&1 &
i=0; while [ $i -lt 45 ]; do p=$(pidof lmkd); echo "@ $(cut -d' ' -f1 /proc/uptime) pid=$p $(cat /proc/$p/syscall) fd=$(ls /proc/$p/fd | wc -l) $(grep MemAvail /proc/meminfo)" >> $o; i=$((i+1)); sleep 1; done
ls -l /proc/$p/fd >> $o; for f in /proc/$p/fdinfo/*; do echo $f; cat $f; done >> $o; getprop | grep -iE "lmk|low_ram|sleep.state" >> $o
q=/data/local/tmp/pilotes.txt; { lsmod; echo; cat /proc/asound/cards; ls /dev/snd; cat /proc/sys/kernel/modprobe; cat /sys/bus/hdaudio/devices/*/modalias; ls /system/lib/modules /lib/modules; echo "essai modprobe :"; modprobe snd-hda-codec-generic; echo "retour $?"; dmesg | grep -iE "snd|hda|ac97|modul|sound"; } > $q 2>&1; chmod 644 $q /data/local/tmp/*.txt
