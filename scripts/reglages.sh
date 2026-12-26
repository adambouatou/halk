#!/bin/bash
# Parametres : dessines par le processeur (voir logiciel.py). Signature : cle d'essai publique d'AOSP, la meme que l'original.
set -euo pipefail; cd "$(dirname "$0")/.."; S=${ANDROID_HOME:-/usr/local/lib/android/sdk}; B=$(ls -d "$S"/build-tools/*/ | sort -V | tail -1); W=$(mktemp -d)
A=$(sudo find arbre -name Settings.apk | head -1); [ -n "$A" ]; sudo cp "$A" "$W/o.apk"; sudo chown "$USER" "$W/o.apk"; chmod u+rw "$W/o.apk"
for f in platform.pk8 platform.x509.pem; do curl -fsSL --retry 5 "https://android.googlesource.com/platform/build/+/refs/heads/android12L-release/target/product/security/$f?format=TEXT" | base64 -d > "$W/$f"; done
C="$("$B/apksigner" verify --print-certs --min-sdk-version 32 "$W/o.apk" | grep -oE 'SHA-256 digest: [0-9a-f]+' | head -1 | cut -d' ' -f3)"
[ "$C" = "$(openssl x509 -in "$W/platform.x509.pem" -outform DER | sha256sum | cut -d' ' -f1)" ] || { echo "signature d'origine differente : Parametres laisses tels quels"; exit 1; }
(cd "$W"; unzip -q -o o.apk AndroidManifest.xml); python3 scripts/logiciel.py "$W/AndroidManifest.xml"; (cd "$W"; zip -q o.apk AndroidManifest.xml)
"$B/zipalign" -f -p 4 "$W/o.apk" "$W/z.apk"; "$B/apksigner" sign --key "$W/platform.pk8" --cert "$W/platform.x509.pem" --min-sdk-version 32 "$W/z.apk"; "$B/apksigner" verify --min-sdk-version 32 "$W/z.apk"
sudo install -o 0 -g 0 -m 644 "$W/z.apk" "$A"; echo "PARAMETRES SANS OPENGL"
