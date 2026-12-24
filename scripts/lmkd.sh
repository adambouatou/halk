#!/system/bin/sh
# Essais seulement : suit lmkd depuis le demarrage
grep -q halk.essai=1 /proc/cmdline || exit 0
mkdir -p /data/local/tmp; o=/data/local/tmp/lmkd.txt; echo "debut" > $o; chmod 666 $o
logcat -v uptime -s lowmemorykiller:V lmkd:V | head -n 400 >> $o &
i=0; while [ $i -lt 90 ]; do p=$(pidof lmkd); echo "@ $(cut -d' ' -f1 /proc/uptime) pid=$p $(cat /proc/$p/syscall) fd=$(ls /proc/$p/fd | wc -l) $(grep MemAvail /proc/meminfo)" >> $o; i=$((i+1)); sleep 1; done
ls -l /proc/$p/fd >> $o; for f in /proc/$p/fdinfo/*; do echo $f; cat $f; done >> $o; getprop | grep -iE "lmk|low_ram|sleep.state" >> $o
