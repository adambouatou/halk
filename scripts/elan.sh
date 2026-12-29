#!/system/bin/sh
# Demarrage : la barre des taches n'apparait qu'une fois l'interface d'Android (SystemUI) prete, car c'est elle qui sait si l'ecran est verrouille.
# Elle passe donc devant les taches de fond jusqu'a la fin du demarrage, puis reprend sa place normale.
[ "$(getprop sys.boot_completed)" = 1 ] && exit 0
p=$(logcat -b events -e ',com\.android\.systemui,service' -m 1 -s am_proc_start:I | sed -n 's/.*am_proc_start: \[0,\([0-9]*\),.*/\1/p' | tail -1)
[ -n "$p" ] && [ -d /proc/$p ] || exit 0
renice -n -12 -p $p; for t in /proc/$p/task/*; do renice -n -12 -p ${t##*/}; done
i=0; while [ "$(getprop sys.boot_completed)" != 1 ] && [ $i -lt 100 ]; do sleep 5; i=$((i+1)); done; sleep 45
# seuls les fils restes a -12 sont remis a zero : les autres ont choisi leur propre priorite
for t in /proc/$p/task/*; do s=$(cat $t/stat 2>/dev/null) || continue; set -- ${s##*) }; [ "${17}" = -12 ] && renice -n 0 -p ${t##*/}; done
exit 0
