#!/system/bin/sh
# Essais seulement : suit lmkd depuis le demarrage
grep -q halk.essai=1 /proc/cmdline || grep -qx HALK-ESSAI /sys/class/dmi/id/product_name || exit 0
if [ "$(getenforce)" = Enforcing ]; then # les plantages sont recopies sur la console, meme si Android ne demarre pas
  logcat -b crash,system,main -v brief '*:E' | head -n 1500 | while read -r l; do echo "journal: $l" > /dev/kmsg; done; exit 0; fi
echo 40000 > /sys/module/halk_sse4/parameters/trace
mkdir -p /data/local/tmp; o=/data/local/tmp/lmkd.txt; echo "debut" > $o; chmod 666 $o
logcat -v uptime -s lowmemorykiller:V lmkd:V | head -n 400 >> $o &
setsid logcat -v uptime -b main,system,events | grep -E 'SystemServerTiming|SystemServiceManager|Zygote  |PackageManager|Start proc|dex2oat took|boot_progress|ANR|Displayed|Watchdog|PackageDexOpt|ActivityManager: Slow' > /data/local/tmp/amorcage.txt &
setsid /system/bin/halk-temps > /data/local/tmp/temps.txt 2>&1 &
i=0; while [ $i -lt 45 ]; do p=$(pidof lmkd); echo "@ $(cut -d' ' -f1 /proc/uptime) pid=$p $(cat /proc/$p/syscall) fd=$(ls /proc/$p/fd | wc -l) $(grep MemAvail /proc/meminfo)" >> $o; i=$((i+1)); sleep 1; done
ls -l /proc/$p/fd >> $o; for f in /proc/$p/fdinfo/*; do echo $f; cat $f; done >> $o; getprop | grep -iE "lmk|low_ram|sleep.state" >> $o
q=/data/local/tmp/pilotes.txt; { lsmod; echo; cat /proc/asound/cards; ls /dev/snd; cat /proc/sys/kernel/modprobe; cat /sys/bus/hdaudio/devices/*/modalias; ls /system/lib/modules /lib/modules; echo "essai modprobe :"; modprobe snd-hda-codec-generic; echo "retour $?"; dmesg | grep -iE "snd|hda|ac97|modul|sound"; } > $q 2>&1; chmod 644 $q /data/local/tmp/*.txt
