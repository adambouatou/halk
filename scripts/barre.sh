#!/system/bin/sh
# La barre des taches change de hauteur, mais Android n'en tient compte qu'a la premiere application ouverte et gele alors l'ecran.
# On fait refaire ce calcul des que la barre existe.
i=0; while [ $i -lt 40 ]; do dumpsys window windows | grep -q 'Window{.* Taskbar}' && break; i=$((i+1)); sleep 3; done
sleep 2; wm density reset; log -t halk "barre des taches prise en compte apres $i essais"
