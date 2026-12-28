#!/bin/bash
# Construit l'application d'essai, signee avec la cle d'essai publique d'AOSP (celle des applications du systeme de l'image)
set -euo pipefail; cd "$(dirname "$0")"; S=${ANDROID_HOME:-/usr/local/lib/android/sdk}; B=$(ls -d $S/build-tools/3*/ | sort -V | tail -1); J=$(ls -d $S/platforms/android-3[2-9]*/android.jar | sort -V | head -1); W=$(mktemp -d); O=$PWD/essai.apk
(cd ../verre; cargo test --release -- --nocapture)
mkdir -p $W/c; javac -nowarn --release 11 -cp "$J" -d $W/c java/org/halk/essai/*.java; "$B/d8" --release --min-api 32 --lib "$J" --output $W $(find $W/c -name '*.class')
"$B/aapt2" link --manifest AndroidManifest.xml -I "$J" -A assets -0 halk -0 png -o $W/a.apk
(cd $W; zip -q a.apk classes.dex); "$B/zipalign" -f -p 4 $W/a.apk $W/z.apk
for f in platform.pk8 platform.x509.pem; do curl -fsSL --retry 5 "https://android.googlesource.com/platform/build/+/refs/heads/android12L-release/target/product/security/$f?format=TEXT" | base64 -d > $W/$f; done
"$B/apksigner" sign --key $W/platform.pk8 --cert $W/platform.x509.pem --min-sdk-version 32 --out "$O" $W/z.apk; "$B/apksigner" verify --min-sdk-version 32 "$O"; ls -la "$O"
