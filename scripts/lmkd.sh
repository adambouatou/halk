p=$(pidof lmkd); echo "lmkd=$p"; cat /proc/$p/status | grep -E "State|Threads|ctxt"; ls -l /proc/$p/fd
i=0; while [ $i -lt 60 ]; do cat /proc/$p/syscall; i=$((i+1)); done | sort | uniq -c | sort -rn | head -20
getprop | grep -iE "lmk|low_ram"; which strace; cat /proc/zoneinfo | grep -E "Node|min |low |high |present"; ls /sys/kernel/mm/lru_gen; cat /sys/kernel/mm/lru_gen/enabled; ls -l /dev/memcg | head -30
