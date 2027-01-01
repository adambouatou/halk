#!/system/bin/sh
# Interface HALK. materiel : dit ce que l'ordinateur possede, pour ne pas montrer de bouton inutile. secours : rend l'accueil et les barres d'origine d'Android.
# les regles de securite interdisent a cette commande de tuer un programme d'Android : Android le fait lui-meme
arrete(){ am force-stop $1; }
# redemarre l'interface d'Android et attend qu'elle soit la
systeme(){ sleep 1; a=$(pidof com.android.systemui); am crash com.android.systemui; i=0; while [ $i -lt 25 ]; do sleep 1; i=$((i+1)); b=$(pidof com.android.systemui); [ -n "$b" ] && [ "$b" != "$a" ] && dumpsys window windows | grep -q ' StatusBar}' && break; done; sleep 2; }
case $1 in
  materiel) existe(){ for f in $1; do [ -e "$f" ] && echo 1 && return; done; echo 0; }
    # l'accueil d'origine reste installe pour le secours, mais eteint : sa barre passerait devant celle de HALK
    if pm list packages -e | grep -q org.halk.shell; then pm list packages -d | grep -q com.android.launcher3 || pm disable-user --user 0 com.android.launcher3; fi
    setprop halk.materiel.bluetooth "$(existe '/sys/class/bluetooth/hci*')"; setprop halk.materiel.lumiere "$(existe '/sys/class/backlight/*')"; setprop halk.materiel.wifi "$(existe '/sys/class/net/*/wireless')";;
  # l'interface d'Android (barre d'etat, navigation) doit repartir avant l'accueil d'origine : les deux posent une barre au meme endroit, et la seconde arrivee s'arrete
  secours) [ "$(getprop halk.interface.secours)" = 1 ] || { setprop halk.interface.secours 1; exit 0; } # cette valeur relance cette commande (halk.rc) et empeche HALK de s'afficher
    log -t halk "interface : accueil d'origine"; settings put global halk_panneaux -1; cmd overlay disable --user 0 org.halk.cadre; pm disable-user --user 0 org.halk.shell; arrete org.halk.shell; settings delete global heads_up_notifications_enabled; systeme; pm enable com.android.launcher3; cmd package set-home-activity com.android.launcher3/.uioverrides.QuickstepLauncher; sleep 1; input keyevent HOME; sleep 5; halk-barre;;
  normal) log -t halk "interface : HALK"; setprop halk.interface.secours 0; pm disable-user --user 0 com.android.launcher3; arrete com.android.launcher3; cmd overlay enable --user 0 org.halk.cadre; systeme; pm enable org.halk.shell; arrete org.halk.shell; cmd package set-home-activity org.halk.shell/.Bureau; sleep 2; input keyevent HOME;;
esac
exit 0
