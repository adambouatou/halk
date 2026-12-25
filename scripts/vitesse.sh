#!/system/bin/sh
# Delai avant l'alerte "ne repond pas" selon le processeur : Atom des netbooks (N270 a N2800 : famille 6, modeles 28, 38, 53, 54) x 10, autres x 2, x 4 sous 2 coeurs
f=$(grep -m1 '^cpu family' /proc/cpuinfo | tr -dc 0-9); m=$(grep -m1 '^model[[:space:]]*:' /proc/cpuinfo | tr -dc 0-9); c=$(grep -c '^processor' /proc/cpuinfo)
d=2; [ "$c" -lt 2 ] && d=4
[ "$f" = 6 ] && case $m in 28|38|53|54) d=10;; esac
setprop ro.hw_timeout_multiplier $d
