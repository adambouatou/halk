#!/system/bin/sh
# Interface HALK. materiel : dit ce que l'ordinateur possede, pour ne pas montrer de bouton inutile. secours : rend l'accueil et les barres d'origine d'Android.
case $1 in
  materiel) existe(){ for f in $1; do [ -e "$f" ] && echo 1 && return; done; echo 0; }
    setprop halk.materiel.bluetooth "$(existe '/sys/class/bluetooth/hci*')"; setprop halk.materiel.lumiere "$(existe '/sys/class/backlight/*')"; setprop halk.materiel.wifi "$(existe '/sys/class/net/*/wireless')";;
  secours) log -t halk "interface : accueil d'origine"; cmd overlay disable --user 0 org.halk.cadre; pm disable-user --user 0 org.halk.shell; cmd package set-home-activity com.android.launcher3/.uioverrides.QuickstepLauncher; settings delete global heads_up_notifications_enabled; sleep 1; pkill -f com.android.systemui; input keyevent HOME;;
  normal) log -t halk "interface : HALK"; setprop halk.interface.secours 0; pm enable org.halk.shell; cmd overlay enable --user 0 org.halk.cadre; cmd package set-home-activity org.halk.shell/.Bureau;;
esac
exit 0
