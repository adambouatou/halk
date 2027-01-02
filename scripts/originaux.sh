#!/bin/bash
# Garde les programmes d'Android juste avant les corrections de HALK : les images d'essai repartent d'eux, et non d'une version deja corrigee.
set -euo pipefail; cd "$(dirname "$0")/.."; sudo apt-get update -q; sudo apt-get install -y -q xorriso adb zstd imagemagick >/dev/null
sed '/^bash scripts\/interface.sh construire/,$d; s/^bash scripts\/firmware.sh$//; s/^bash scripts\/capot.sh$//' scripts/image.sh > scripts/image-debut.sh; touch scripts/sans-affichage-halk; bash scripts/image-debut.sh
mkdir -p originaux; for d in framework app priv-app product/app product/priv-app system_ext/app system_ext/priv-app system_ext/framework; do sudo find arbre/system/$d -maxdepth 2 \( -name '*.apk' -o -name '*.jar' \) -size +0 2>/dev/null; done | grep -vE 'WebView|Webview|webview|TrichromeLib|android_icu' | while read -r f; do sudo cp "$f" originaux/; done
sudo chown -R "$USER" originaux; rm -f bliss.iso.tmp; sudo cp -r arbre/system/etc/permissions originaux/permissions; sudo chown -R "$USER" originaux; ls -laS originaux | head -150; du -sm originaux
