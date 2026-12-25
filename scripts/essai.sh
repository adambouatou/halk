#!/system/bin/sh
# Premier demarrage : reglages alleges (une seule fois, l'utilisateur peut les changer)
if [ ! -e /data/halk-regle ]; then
  for k in window_animation_scale transition_animation_scale animator_duration_scale; do settings put global $k 0.5; done
  settings put global window_animation_scale 0; settings put global transition_animation_scale 0
  settings put secure immersive_mode_confirmations confirmed
  for a in com.android.gallery3d player.phonograph.plus; do for d in READ WRITE; do pm grant $a android.permission.${d}_EXTERNAL_STORAGE; done; done
  touch /data/halk-regle
fi
# Hors essai automatique : ferme le port adb reseau, ouvert par defaut dans BlissOS
if grep -q halk.essai=1 /proc/cmdline || grep -q HALK-ESSAI /sys/class/dmi/id/product_name; then echo halk > /sys/power/wake_lock; exit 0; fi
settings put global adb_enabled 0; settings put global adb_wifi_enabled 0
setprop service.adb.tcp.port -1; setprop persist.adb.tcp.port ""; stop adbd
