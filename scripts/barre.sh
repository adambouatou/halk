#!/system/bin/sh
# La barre des taches change la hauteur utile de l'ecran, mais Android n'en tient compte qu'a la premiere application ouverte et gele alors l'ecran.
# On fait refaire ce calcul des que la barre existe, et on verifie qu'il a bien eu lieu (la hauteur annoncee aux applications change).
h() { am get-config | grep -oE -m1 'h[0-9]+dp' | head -1; }
a=$(h); i=0; while [ $i -lt 40 ]; do dumpsys window windows | grep -q 'Window{.* Taskbar}' && break; i=$((i+1)); sleep 3; done
n=0; b=$a; while [ $n -lt 10 ]; do sleep 2; b=$(h); [ "$b" != "$a" ] && break; wm density reset; n=$((n+1)); sleep 2; b=$(h); [ "$b" != "$a" ] && break; done
log -t halk "barre des taches : $a puis $b, attente $i, calculs demandes $n"
