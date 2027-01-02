#!/bin/bash
# Corrige des defauts d'Android et de ses applications qui arretent le systeme ou une application (voir corriger.py). Seuls les fichiers de code touches sont remplaces, le reste est garde a l'octet pres. La signature est refaite ensuite par signature.sh.
set -euo pipefail; cd "$(dirname "$0")/.."; A=${1:-arbre}; S=${ANDROID_HOME:-/usr/local/lib/android/sdk}; B=$(ls -d "$S"/build-tools/3*/ | sort -V | tail -1); W=$(mktemp -d); : > corriges.txt
curl -fsSL --retry 5 -o "$W/apktool.jar" https://github.com/iBotPeaches/Apktool/releases/download/v2.9.3/apktool_2.9.3.jar; echo "7956eb04194300ce0d0a84ad18771eebc94b89fb8d1ddcce8ea4c056818646f4  $W/apktool.jar" | sha256sum -c -
for n in services.jar SystemUI.apk DocumentsUI.apk Settings.apk Gallery2.apk Jellyfish.apk DeskClock.apk; do f=$(sudo find "$A/system" -name $n -type f); [ "$(echo "$f" | wc -w)" = 1 ]; X="$W/$n.d"; mkdir "$X"; sudo cp "$f" "$X/$n"; [ ! -s "originaux/$n" ] || sudo cp "originaux/$n" "$X/$n"; sudo chown "$USER" "$X/$n"; chmod u+rw "$X/$n"
  [ $n = services.jar ] || c="$("$B/apksigner" verify --print-certs --min-sdk-version 32 "$X/$n" | grep -oE 'certificate SHA-256 digest: [0-9a-f]+' | head -1 | awk '{print $NF}')"
  java -Xmx4g -jar "$W/apktool.jar" d -r -q -api 32 "$X/$n" -o "$X/d"; python3 scripts/corriger.py $n "$X/d" > "$X/faits"; [ $n != Gallery2.apk ] || python3 scripts/theme-galerie.py verifie "$X/$n" || echo ressources >> "$X/faits"; [ $n != DocumentsUI.apk ] || python3 scripts/theme-galerie.py documents "$X/$n" || echo ressources >> "$X/faits"; [ -s "$X/faits" ] || { echo "$n : deja corrige"; continue; }
  java -Xmx4g -jar "$W/apktool.jar" b -q -api 32 "$X/d" -o "$X/n"; python3 - "$X/$n" "$X/n" "$X/faits" "$X/r" <<'P'
import sys, zipfile
o, n, faits, r = sys.argv[1:]; N = zipfile.ZipFile(n); O = zipfile.ZipFile(o)
L = {l.strip() for l in open(faits) if l.strip()}; dex = {(l[len('smali'):].lstrip('_') or 'classes') + '.dex' for l in L if l != 'ressources'}; print('   ', sorted(L))
sys.path.insert(0, 'scripts'); T = __import__('theme-galerie')
with zipfile.ZipFile(r, 'w') as R:
    for i in O.infolist():
        d = O.read(i); j = zipfile.ZipInfo(i.filename, i.date_time); j.compress_type = i.compress_type; j.external_attr = i.external_attr
        if i.filename in dex: v = N.read(i.filename); assert v != d; print('   ', i.filename, d[:8], '->', v[:8], len(d), '->', len(v)); d = v; dex.discard(i.filename)
        if i.filename == 'resources.arsc' and 'ressources' in L: d = T.documents(d) if 'DocumentsUI' in o else T.change(d)
        R.writestr(j, d)
    if o.endswith('services.jar'): k = sum(1 for x in O.namelist() if x.startswith('classes') and x.endswith('.dex')) + 1; R.writestr(f'classes{k}.dex', open('sortie-interface/halk-serveur.dex', 'rb').read()); print('    code HALK : classes%d.dex' % k)
assert not dex, dex
P
  [ $n = services.jar ] && cp "$X/$n" services-origine.jar; "$B/zipalign" -f -p 4 "$X/r" "$X/z"
  sudo install -o 0 -g 0 -m 644 "$X/z" "$f"; d=$(dirname "$f")/oat; if sudo test -d "$d"; then if [ $n = services.jar ]; then sudo find "$d" -name 'services.*' -type f -print -delete; else sudo find "$d" -type f -delete; fi; fi; [ $n = services.jar ] || echo "$f $c" >> corriges.txt; echo "$n : corrige"; done
# videos : le decodeur trouvait d'abord la version ARM de ces bibliotheques (celle des applications de telephone) et s'arretait ; la bonne version est mise devant
for v in android.hardware.graphics.{common@1.0,common@1.1,mapper@2.0,mapper@2.1} libbase libc++ libcgrouprc libcutils libhardware libhidlbase liblog libprocessgroup libsync libutils libvndksupport; do sudo test -e "$A/system/vendor/lib64/$v.so" || sudo install -o 0 -g 0 -m 644 "$A/system/lib64/$v.so" "$A/system/vendor/lib64/$v.so"; done
echo "ANDROID CORRIGE"
