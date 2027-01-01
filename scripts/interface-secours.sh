#!/system/bin/sh
# Interface HALK. materiel : dit ce que l'ordinateur possede, pour ne pas montrer de bouton inutile. secours : rend l'accueil et les barres d'origine d'Android.
# les regles de securite interdisent a cette commande de tuer un programme ou de changer l'habillage : elle demande tout a Android (pm, am), et garde l'habillage de HALK
accueil(){ am start -a android.intent.action.MAIN -c android.intent.category.HOME >/dev/null; }
case $1 in
  materiel) existe(){ for f in $1; do [ -e "$f" ] && echo 1 && return; done; echo 0; }
    # l'accueil d'origine reste installe pour le secours, mais eteint : sa barre passerait devant celle de HALK
    if pm list packages -e | grep -q org.halk.shell; then pm list packages -d | grep -q com.android.launcher3 || pm disable-user --user 0 com.android.launcher3; fi
    setprop halk.materiel.bluetooth "$(existe '/sys/class/bluetooth/hci*')"; setprop halk.materiel.lumiere "$(existe '/sys/class/backlight/*')"; setprop halk.materiel.wifi "$(existe '/sys/class/net/*/wireless')";;
  secours) [ "$(getprop halk.interface.secours)" = 1 ] || { setprop halk.interface.secours 1; exit 0; } # cette valeur relance cette commande (halk.rc) et empeche HALK de s'afficher
    log -t halk "interface : accueil d'origine"; settings put global halk_panneaux -1; settings delete global heads_up_notifications_enabled; pm disable-user --user 0 org.halk.shell
    am crash org.halk.shell; sleep 3; pm enable com.android.launcher3; cmd package set-home-activity com.android.launcher3/.uioverrides.QuickstepLauncher; sleep 1; accueil; sleep 5; halk-barre;;
  normal) log -t halk "interface : HALK"; setprop halk.interface.secours 0; pm disable-user --user 0 com.android.launcher3; pm enable org.halk.shell; am crash org.halk.shell; cmd package set-home-activity org.halk.shell/.Bureau; sleep 3; accueil;;
esac
exit 0
