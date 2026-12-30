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
