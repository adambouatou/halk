#!/bin/bash
# Retire les habillages de BlissOS que l'interface HALK n'utilise pas (polices, formes d'icones, dessins du signal, barres de navigation d'origine) : Android les relisait un par un a chaque demarrage.
set -euo pipefail; A=${1:-arbre}; D=$A/system/product/overlay; n=0
for d in $(sudo ls $D); do case $d in Font*|IconPack*|IconShape*|*Signal|*WiFi|Navbar*|DisplayCutout*|OneHandedMode*|NavigationBarModeGestural*|NavigationBarNoHint*|GesturalNavigation*|AndroidBlackTheme|CustomPixelLauncherOverlay) sudo rm -rf "${D:?}/${d:?}"; n=$((n+1));; esac; done
for x in CtsShimPrebuilt CtsShimPrivPrebuilt; do for r in app priv-app; do [ -d "$A/system/$r/$x" ] && { sudo rm -rf "${A:?}/system/$r/$x"; n=$((n+1)); }; done; done
echo "$n paquets inutiles retires"; sudo ls $D | tr '\n' ' '
