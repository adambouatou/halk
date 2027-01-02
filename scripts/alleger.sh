#!/bin/bash
# Retire les habillages de BlissOS que l'interface HALK n'utilise pas (polices, formes d'icones, dessins du signal, barres de navigation d'origine) : Android les relisait un par un a chaque demarrage.
# Un habillage nomme dans le code d'Android est toujours garde : sans lui, l'interface d'Android s'arrete.
set -euo pipefail; A=${1:-arbre}; D=$A/system/product/overlay; n=0; W=$(mktemp -d)
for a in SystemUI.apk Settings.apk Launcher3QuickStep.apk services.jar framework.jar; do f=$(sudo find "$A/system" -name $a -type f); [ "$(echo "$f" | wc -w)" = 1 ]; sudo unzip -p "$f" 'classes*.dex' | grep -a -oE '[a-z][a-zA-Z0-9_]*(\.[a-zA-Z0-9_]+){2,}' | sort -u; done > $W/noms.txt; [ "$(wc -l < $W/noms.txt)" -gt 5000 ]
for d in $(sudo ls $D); do case $d in Font*|IconPack*|IconShape*|*Signal|*WiFi|Navbar*|DisplayCutout*|NavigationBarNoHint*|GesturalNavigation*|OneHandedMode*|NavigationBarModeGestural*|AndroidBlackTheme|CustomPixelLauncherOverlay)
  p=$(sudo find "$D/$d" -name '*.apk' | while read -r f; do sudo aapt dump badging "$f" 2>/dev/null </dev/null | sed -n "s/^package: name='\([^']*\)'.*/\1/p"; done | sort -u); if [ -z "$p" ] || echo "$p" | grep -qxFf $W/noms.txt; then echo "garde : $d ($p)"; continue; fi
  sudo rm -rf "${D:?}/${d:?}"; n=$((n+1));; esac; done
for x in CtsShimPrebuilt CtsShimPrivPrebuilt; do for r in app priv-app; do [ -d "$A/system/$r/$x" ] && { sudo rm -rf "${A:?}/system/$r/$x"; n=$((n+1)); }; done; done
echo "$n paquets inutiles retires"; sudo ls $D | tr '\n' ' '; rm -rf "${W:?}"
# pilotes graphiques jamais utilises : HALK a les siens (gralloc.default, hwcomposer.default). Chaque programme qui affiche essayait pourtant les trois « minigbm » l'un apres l'autre, et l'un d'eux chargeait 110 Mo de code 3D (Gallium, LLVM) : la barre arrivait 20 % plus tard sur 1 Go
for l in lib64 lib; do sudo test -s "$A/system/vendor/$l/hw/gralloc.default.so"; done; sudo test -s "$A/system/vendor/lib64/hw/hwcomposer.default.so"
sudo find "$A" -name 'android.hardware.graphics.mapper@4.0-impl.minigbm*.so' -print -delete
! sudo find "$A" -name 'android.hardware.graphics.mapper@4.0-impl*' | grep -q .
# applications et services sans usage sur un ordinateur HALK : pages et outils de BlissOS, clavier a l'ecran, reglage d'ecran tactile, telephonie mobile, sauvegarde vers un autre appareil, lecteur d'origine
for x in BlissUpdater BlissEthernetManagerApp TSCalibration2 LatinIME Music MusicFX ANGLE BackupRestoreConfirmation SharedStorageBackup CellBroadcastServiceModulePlatform ONS MmsService TeleService BluetoothMidiService CameraExtensionsProxy ThemePicker QuickAccessWallet StorageManager org.fitchfamily.android.gsmlocation; do t=0; for d in system/app system/priv-app system/product/app system/product/priv-app system/system_ext/app system/system_ext/priv-app; do if sudo test -d "$A/$d/$x"; then sudo rm -rf "${A:?}/$d/${x:?}"; t=1; fi; done; [ $t = 1 ] && echo "retire : $x" || echo "deja absent : $x"; done
# puce de telephone : plus rien ne lui parle
sudo find "$A" -name '*.rc' -path '*init*' -exec grep -lE '^service (vendor\.)?ril-daemon' {} + | while read -r f; do echo "rild : $f"; [ "$(sudo grep -c '^service ' "$f")" = 1 ] && sudo rm "$f" || sudo sed -i '/^service .*ril-daemon/,/^$/d' "$f"; done
# plus de capteur d'empreintes ni de telephonie annonces aux applications
sudo find "$A" \( -name 'android.hardware.fingerprint.xml' -o -name 'android.software.sip*.xml' -o -name 'android.software.connectionservice.xml' -o -name 'com.nxp*.xml' -o -name '*nfc*.xml' \) -path '*permissions*' -print -delete
