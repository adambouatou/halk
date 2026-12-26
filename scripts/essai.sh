#!/system/bin/sh
# Premier demarrage : reglages alleges (une seule fois, l'utilisateur peut les changer)
if [ ! -e /data/halk-regle ]; then
  for k in window_animation_scale transition_animation_scale animator_duration_scale; do settings put global $k 0.5; done
  settings put global window_animation_scale 0; settings put global transition_animation_scale 0
  settings put secure immersive_mode_confirmations confirmed
  for a in com.android.gallery3d com.android.music; do for d in READ WRITE; do pm grant $a android.permission.${d}_EXTERNAL_STORAGE; done; done
  # couleur du theme fixee d'avance (fond HALK) : sinon Android refait tout le theme deux fois a chaque demarrage
  settings put secure theme_customization_overlay_packages '{"android.theme.customization.system_palette":"11303F","android.theme.customization.accent_color":"11303F","android.theme.customization.color_source":"preset"}'
  # liste de surveillance reseau de Google : calculait l'empreinte de toutes les applications au demarrage
  settings put global network_watchlist_enabled 0
  touch /data/halk-regle
fi
# La barre des taches change de hauteur, mais Android n'en tient compte qu'a la premiere application ouverte et gele alors l'ecran.
# On fait refaire ce calcul des que la barre existe.
(i=0; while [ $i -lt 40 ]; do dumpsys window windows | grep -q 'Window{.* Taskbar}' && break; i=$((i+1)); sleep 3; done; sleep 2; wm density reset; log -t halk "barre des taches prise en compte apres $i essais") &
# Hors essai automatique : ferme le port adb reseau, ouvert par defaut dans BlissOS
if grep -q halk.essai=1 /proc/cmdline || grep -q HALK-ESSAI /sys/class/dmi/id/product_name; then
  echo halk > /sys/power/wake_lock
  setprop service.adb.listen_addrs tcp:5555; setprop ctl.restart adbd
  # disque d'essai (etiquette HALKTEST) : commandes executees en root, seulement en machine virtuelle d'essai
  d=$(blkid /dev/block/[hmnsv]* | grep HALKTEST | cut -d: -f1 | head -1)
  if [ -n "$d" ]; then mkdir -p /mnt/halktest; mount -t ext4 "$d" /mnt/halktest && sh /mnt/halktest/essai.sh > /mnt/halktest/sortie.txt 2>&1; sync; fi
  exit 0
fi
settings put global adb_enabled 0; settings put global adb_wifi_enabled 0
setprop service.adb.tcp.port -1; setprop persist.adb.tcp.port ""; stop adbd
