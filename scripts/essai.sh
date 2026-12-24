#!/system/bin/sh
# Hors essai automatique : ferme le port adb reseau, ouvert par defaut dans BlissOS
if grep -q halk.essai=1 /proc/cmdline || grep -q HALK-ESSAI /sys/class/dmi/id/product_name; then echo halk > /sys/power/wake_lock; exit 0; fi
settings put global adb_enabled 0; settings put global adb_wifi_enabled 0
setprop service.adb.tcp.port -1; setprop persist.adb.tcp.port ""; stop adbd
