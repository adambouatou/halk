#!/system/bin/sh
# Essais : releve de memoire toutes les 10 s, puis temps processeur par processus
while [ "$(getprop sys.boot_completed)" != 1 ]; do echo "@ $(cat /proc/uptime) $(grep -E '^(MemFree|MemAvailable|SwapFree)' /proc/meminfo | tr -s ' ' | cut -d' ' -f2 | tr '\n' ' ') $(grep -E '^(pgpgin|workingset_refault_file|pswpin) ' /proc/vmstat | cut -d' ' -f2 | tr '\n' ' ')"; sleep 10; done
echo "== processeur au demarrage complet $(cat /proc/uptime)"; head -1 /proc/stat
cat /proc/[0-9]*/stat 2>/dev/null | sed -E 's/^([0-9]+) \((.*)\) . /\1 \2 /' | awk '{n=NF; print $(n-38)+$(n-37), $2, $3}' | sort -rn | head -40
echo "== lectures"; for p in /proc/[0-9]*; do echo "$(grep ^read_bytes $p/io 2>/dev/null | cut -d' ' -f2) $(cat $p/comm 2>/dev/null)"; done | sort -rn | head -25
