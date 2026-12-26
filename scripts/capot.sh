#!/bin/bash
# Capot : fermer l'ordinateur portable le met en veille, l'ouvrir le reveille (Android ne le fait pas d'origine)
set -euo pipefail; cd "$(dirname "$0")/.."; S=${ANDROID_HOME:-/usr/local/lib/android/sdk}; B=$(ls -d "$S"/build-tools/*/ | sort -V | tail -1); W=$(mktemp -d)
mkdir -p "$W/res/values"; cat > "$W/AndroidManifest.xml" <<'X'
<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="org.halk.capot" android:versionCode="1" android:versionName="1">
  <uses-sdk android:minSdkVersion="32" android:targetSdkVersion="32" />
  <overlay android:targetPackage="android" android:priority="900" android:isStatic="true" />
  <application android:hasCode="false" />
</manifest>
X
echo '<resources><bool name="config_lidControlsSleep">true</bool></resources>' > "$W/res/values/bools.xml"
sudo cp "$(sudo find arbre -name framework-res.apk | head -1)" "$W/fr.apk"; sudo chmod a+r "$W/fr.apk"
"$B/aapt2" compile --dir "$W/res" -o "$W/r.zip"; "$B/aapt2" link -I "$W/fr.apk" --manifest "$W/AndroidManifest.xml" -o "$W/a.apk" "$W/r.zip"; "$B/zipalign" -f 4 "$W/a.apk" "$W/b.apk"
keytool -genkeypair -keystore "$W/k" -storepass halkhalk -keypass halkhalk -alias h -keyalg RSA -keysize 2048 -validity 10000 -dname CN=HALK >/dev/null 2>&1
"$B/apksigner" sign --ks "$W/k" --ks-pass pass:halkhalk --min-sdk-version 32 "$W/b.apk"
D=arbre/system/product/overlay; sudo mkdir -p $D; sudo install -m 644 "$W/b.apk" $D/HalkCapot.apk; ls -la $D/HalkCapot.apk
