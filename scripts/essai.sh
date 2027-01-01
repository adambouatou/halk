#!/system/bin/sh
# Premier demarrage : reglages alleges (une seule fois, l'utilisateur peut les changer)
if [ ! -e /data/halk/regle ]; then
  for k in window_animation_scale transition_animation_scale animator_duration_scale; do settings put global $k 0.5; done
  settings put global window_animation_scale 0; settings put global transition_animation_scale 0
  settings put secure immersive_mode_confirmations confirmed
  for a in com.android.gallery3d com.android.music; do for d in READ WRITE; do pm grant $a android.permission.${d}_EXTERNAL_STORAGE; done; done
  settings put system screen_off_timeout 300000
  # couleur du theme fixee d'avance (fond HALK) : sinon Android refait tout le theme deux fois a chaque demarrage
  settings put secure theme_customization_overlay_packages '{"android.theme.customization.system_palette":"11303F","android.theme.customization.accent_color":"11303F","android.theme.customization.color_source":"preset"}'
  # liste de surveillance reseau de Google : calculait l'empreinte de toutes les applications au demarrage
  settings put global network_watchlist_enabled 0
  touch /data/halk/regle
fi
# couleurs de HALK : elles sont fixes, dans l'habillage du systeme. Le calcul d'Android (Monet, option 800) et son resultat sont retires
if [ ! -e /data/halk/couleurs ]; then
  settings put secure systemui/flags/800 '{"type":"boolean","value":false}'
  ( i=0; while [ $i -lt 12 ]; do sleep 5; i=$((i+1)); for o in $(cmd overlay list android | sed -n 's/^\[x\] \(com.android.systemui:[a-z]*\).*/\1/p'); do cmd overlay disable --user 0 $o; i=9; done; done; cmd overlay list android | grep -q '^\[x\] com.android.systemui:' || touch /data/halk/couleurs ) &
fi
# Hors essai automatique : ferme le port adb reseau, ouvert par defaut dans BlissOS
if grep -q halk.essai=1 /proc/cmdline || grep -q HALK-ESSAI /sys/class/dmi/id/product_name; then
  setprop service.adb.listen_addrs tcp:5555; setprop ctl.restart adbd
  # disque d'essai (etiquette HALKTEST) : commandes executees en root, seulement en machine virtuelle d'essai
  d=$(blkid /dev/block/[hmnsv]* | grep HALKTEST | cut -d: -f1 | head -1)
  if [ -n "$d" ] && [ "$(getenforce)" != Enforcing ]; then mkdir -p /mnt/halktest; mount -t ext4 "$d" /mnt/halktest && sh /mnt/halktest/essai.sh > /mnt/halktest/sortie.txt 2>&1; sync; fi
  exit 0
fi
settings put global adb_enabled 0; settings put global adb_wifi_enabled 0
setprop service.adb.tcp.port -1; setprop persist.adb.tcp.port ""; stop adbd
