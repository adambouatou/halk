#!/bin/bash
# Ecran d'attente fixe "HALK" a la place de "Tablet is starting..." : son animation prenait presque un coeur pendant le demarrage
set -euo pipefail; cd "$(dirname "$0")/.."; S=${ANDROID_HOME:-/usr/local/lib/android/sdk}; B=$(ls -d "$S"/build-tools/*/ | sort -V | tail -1); W=$(mktemp -d)
mkdir -p "$W/res/layout"; cat > "$W/AndroidManifest.xml" <<'X'
<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="org.halk.demarre" android:versionCode="1" android:versionName="1">
  <uses-sdk android:minSdkVersion="32" android:targetSdkVersion="32" />
  <overlay android:targetPackage="com.android.settings" android:priority="900" android:isStatic="true" />
  <application android:hasCode="false" />
</manifest>
X
cat > "$W/res/layout/fallback_home_finishing_boot.xml" <<'X'
<FrameLayout xmlns:android="http://schemas.android.com/apk/res/android" android:layout_width="match_parent" android:layout_height="match_parent" android:background="#ff0a1a24">
  <TextView android:layout_width="wrap_content" android:layout_height="wrap_content" android:layout_gravity="center" android:text="HALK" android:textSize="40sp" android:letterSpacing="0.3" android:textColor="#ffe6f2f7" />
</FrameLayout>
X
sudo cp "$(sudo find arbre -name framework-res.apk | head -1)" "$W/fr.apk"; sudo chmod a+r "$W/fr.apk"
"$B/aapt2" compile --dir "$W/res" -o "$W/r.zip"; "$B/aapt2" link -I "$W/fr.apk" --manifest "$W/AndroidManifest.xml" -o "$W/a.apk" "$W/r.zip"; "$B/zipalign" -f 4 "$W/a.apk" "$W/b.apk"
keytool -genkeypair -keystore "$W/k" -storepass halkhalk -keypass halkhalk -alias h -keyalg RSA -keysize 2048 -validity 10000 -dname CN=HALK >/dev/null 2>&1
"$B/apksigner" sign --ks "$W/k" --ks-pass pass:halkhalk --min-sdk-version 32 "$W/b.apk"
D=arbre/system/product/overlay; sudo mkdir -p $D; sudo install -m 644 "$W/b.apk" $D/HalkDemarre.apk; ls -la $D/HalkDemarre.apk
