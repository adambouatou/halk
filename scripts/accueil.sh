#!/bin/bash
# Ecran d'accueil : Launcher3 plantait quand l'interface repondait trop tard (liste des applications recentes absente). On ajoute le controle manquant.
# Signature : cle d'essai publique d'AOSP, la meme que celle de l'application d'origine.
set -euo pipefail; cd "$(dirname "$0")/.."; S=${ANDROID_HOME:-/usr/local/lib/android/sdk}; B=$(ls -d "$S"/build-tools/*/ | sort -V | tail -1); W=$(mktemp -d)
A=$(sudo find arbre -name Launcher3QuickStep.apk); [ -n "$A" ]; sudo cp "$A" "$W/o.apk"; sudo chmod a+r "$W/o.apk"
curl -fsSL --retry 5 -o "$W/apktool.jar" https://github.com/iBotPeaches/Apktool/releases/download/v2.9.3/apktool_2.9.3.jar
echo "7956eb04194300ce0d0a84ad18771eebc94b89fb8d1ddcce8ea4c056818646f4  $W/apktool.jar" | sha256sum -c -
U=https://android.googlesource.com/platform/build/+/refs/heads/android12L-release/target/product/security
for f in testkey.pk8 testkey.x509.pem; do curl -fsSL --retry 5 "$U/$f?format=TEXT" | base64 -d > "$W/$f"; done
C="$("$B/apksigner" verify --print-certs --min-sdk-version 32 "$W/o.apk" | grep -oE 'SHA-256 digest: [0-9a-f]+' | head -1 | cut -d' ' -f3)"
[ "$C" = "$(openssl x509 -in "$W/testkey.x509.pem" -outform DER | sha256sum | cut -d' ' -f1)" ] || { echo "signature d'origine differente : accueil laisse tel quel"; exit 1; }
java -jar "$W/apktool.jar" d -r -q "$W/o.apk" -o "$W/l"
python3 - "$(find "$W/l" -name SystemUiProxy.smali)" <<'P'
import sys,re
p=sys.argv[1]; s=open(p).read(); i=s.index('.method public getRecentTasks(II)'); j=s.index('.end method',i); m=s[i:j]
a='    invoke-static {p1}, Ljava/util/Arrays;->asList([Ljava/lang/Object;)Ljava/util/List;'
assert m.count(a)==1 and ':cond_0\n' in m
open(p,'w').write(s[:i]+m.replace(a,'    if-eqz p1, :cond_0\n\n'+a)+s[j:]); print('controle ajoute')
P
java -jar "$W/apktool.jar" b -q "$W/l" -o "$W/n.apk"; "$B/zipalign" -f -p 4 "$W/n.apk" "$W/z.apk"
"$B/apksigner" sign --key "$W/testkey.pk8" --cert "$W/testkey.x509.pem" --min-sdk-version 32 "$W/z.apk"; "$B/apksigner" verify --min-sdk-version 32 "$W/z.apk"
sudo install -o 0 -g 0 -m 644 "$W/z.apk" "$A"; d=$(dirname "$A")/oat; if sudo test -d "$d"; then sudo find "$d" -type f -delete; fi; echo "ACCUEIL CORRIGE : $(stat -c %s "$W/o.apk") -> $(stat -c %s "$W/z.apk") octets"
