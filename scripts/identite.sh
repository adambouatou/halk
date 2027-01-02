#!/bin/bash
# Le systeme s'appelle HALK partout : nom de la machine, marque et version. Les mentions de licence, elles, restent (Parametres, A propos, Logiciels libres).
set -euo pipefail; A=${1:-arbre}
sudo find "$A" -name '*.prop' -type f -exec sed -i -E '/^ro\.bliss\./d; /^ro\.lineage\./d; s#Android-x86/bliss_x86_64#HALK/halk_x86_64#g; s#^(ro\.product\.([a-z_]+\.)?brand)=.*#\1=HALK#; s#^(ro\.product\.([a-z_]+\.)?manufacturer)=.*#\1=HALK#; s#^(ro\.product\.([a-z_]+\.)?model)=.*#\1=HALK PC#; s#^ro\.build\.(user|host)=.*#ro.build.\1=halk#; s#^(ro\.build\.display\.id)=.*#\1=HALK#' {} +
for p in brand manufacturer; do sudo grep -q "^ro.product.$p=" "$A/system/build.prop" || echo "ro.product.$p=HALK" | sudo tee -a "$A/system/build.prop" >/dev/null; done; sudo grep -q '^ro.product.model=' "$A/system/build.prop" || echo 'ro.product.model=HALK PC' | sudo tee -a "$A/system/build.prop" >/dev/null
# ro.product.name n'est pas change : Android en tire ro.hardware, donc le nom de ses fichiers de demarrage
# programmes et reglages propres a BlissOS, sans usage dans HALK
sudo rm -rf "$A/system/addon.d" "$A/system/media/bootanimation.zip"; for f in backuptool.sh backuptool.functions backuptool_ab.sh backuptool_ab.functions backuptool_postinstall.sh; do sudo rm -f "$A/system/bin/$f"; done
sudo find "$A" -name 'init.bliss-updater.rc' -print -delete; sudo find "$A" -name 'privapp_whitelist_com.blissos.updater.xml' -print -delete
echo "noms restants :"; sudo grep -rIihE '^[^#]*(bliss|android-x86)' --include='*.prop' "$A" | sort | uniq -c || true
