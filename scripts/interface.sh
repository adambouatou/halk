#!/bin/bash
# Interface HALK : construit l'application (cle d'essai publique d'AOSP, celle du systeme de l'image), ses reglages d'Android, et les pose dans l'image.
# usage : interface.sh construire | interface.sh poser arbre
set -euo pipefail; cd "$(dirname "$0")/.."; S=${ANDROID_HOME:-/usr/local/lib/android/sdk}; B=$(ls -d $S/build-tools/3*/ | sort -V | tail -1); O=$PWD/sortie-interface; I=composants/interface
construire(){ mkdir -p $O; W=$(mktemp -d); J=$(ls -d $S/platforms/android-3[2-9]*/android.jar | sort -V | head -1)
  # toutes les classes d'Android 12L, y compris celles que Google reserve au systeme : pour compiler seulement
  [ -s $O/android-tout.jar ] || curl -fsSL --retry 5 -o $O/android-tout.jar https://repo1.maven.org/maven2/org/robolectric/android-all/12.1-robolectric-8229987/android-all-12.1-robolectric-8229987.jar
  (cd $I/verre; cargo test --release); (cd $I/pont; cargo test --release)
  N=$(ls -d ${ANDROID_NDK_LATEST_HOME:-$S/ndk/*}/toolchains/llvm/prebuilt/linux-x86_64/bin | tail -1); rustup target add x86_64-linux-android
  (cd $I/pont; CARGO_TARGET_X86_64_LINUX_ANDROID_LINKER=$N/x86_64-linux-android31-clang RUSTFLAGS="-C target-cpu=core2 -C target-feature=-sse4.1,-sse4.2,-popcnt" cargo build --release --target x86_64-linux-android)
  mkdir -p $W/c $W/lib/x86_64; cp $I/pont/target/x86_64-linux-android/release/libhalkverre_pont.so $W/lib/x86_64/libhalkverre.so
  javac -nowarn --release 11 -cp $O/android-tout.jar:"$J" -d $W/c $I/android/java/org/halk/shell/*.java; "$B/d8" --release --min-api 32 --lib $O/android-tout.jar --lib "$J" --output $W $(find $W/c -name '*.class')
  "$B/aapt2" compile --dir $I/android/res -o $W/i.zip; "$B/aapt2" link --manifest $I/android/AndroidManifest.xml -I "$J" -A $I/android/assets -0 jpg -0 png -0 ttf -o $W/a.apk $W/i.zip; cp $W/a.apk $O/ressources.apk; (cd $W; zip -q a.apk classes.dex; zip -q -0 a.apk lib/x86_64/libhalkverre.so); "$B/zipalign" -f -p 4 $W/a.apk $W/z.apk
  for f in platform.pk8 platform.x509.pem; do curl -fsSL --retry 5 "https://android.googlesource.com/platform/build/+/refs/heads/android12L-release/target/product/security/$f?format=TEXT" | base64 -d > $W/$f; done
  signe(){ "$B/apksigner" sign --key $W/platform.pk8 --cert $W/platform.x509.pem --min-sdk-version 32 --out $2 $1; "$B/apksigner" verify --min-sdk-version 32 $2; }
  signe $W/z.apk $O/HalkShell.apk
  # reglages d'Android : pas de barre d'etat, pas de barre de navigation d'origine. Ils peuvent etre retires par le secours.
  mkdir -p $W/r/values; cat > $W/r/values/v.xml <<'V'
<resources><dimen name="status_bar_height">0px</dimen><dimen name="status_bar_height_default">0px</dimen><dimen name="status_bar_height_portrait">0px</dimen><dimen name="status_bar_height_landscape">0px</dimen><dimen name="quick_qs_offset_height">0px</dimen><bool name="config_showNavigationBar">false</bool></resources>
V
  cat > $W/m.xml <<'V'
<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="org.halk.cadre" android:versionCode="1" android:versionName="1"><uses-sdk android:minSdkVersion="32" android:targetSdkVersion="32"/><overlay android:targetPackage="android" android:priority="950" android:isStatic="false"/><application android:hasCode="false"/></manifest>
V
  "$B/aapt2" compile --dir $W/r -o $W/r.zip; "$B/aapt2" link -I "$J" --manifest $W/m.xml -o $W/o.apk $W/r.zip --no-resource-deduping 2>/dev/null || "$B/aapt2" link -I "$J" --manifest $W/m.xml -o $W/o.apk $W/r.zip; "$B/zipalign" -f 4 $W/o.apk $W/oz.apk; signe $W/oz.apk $O/HalkCadre.apk
  # Super et une lettre : Android en reserve plusieurs (Super+A, Super+E...). Elles reviennent a HALK ; Super+B ouvre toujours le navigateur. Regle fixe : lue des le debut du demarrage
  rm -rf $W/r; mkdir -p $W/r/xml $W/r/values; # le demarrage attendait 30 s le fond d'ecran d'Android ; le bureau HALK le dessine lui-meme en attendant
  echo '<resources><bool name="config_checkWallpaperAtBoot">false</bool></resources>' > $W/r/values/v.xml; echo '<bookmarks><bookmark category="android.intent.category.APP_BROWSER" shortcut="b"/></bookmarks>' > $W/r/xml/bookmarks.xml; sed 's/org.halk.cadre/org.halk.touches/; s/isStatic="false"/isStatic="true"/' $W/m.xml > $W/m2.xml
  "$B/aapt2" compile --dir $W/r -o $W/r2.zip; "$B/aapt2" link -I "$J" --manifest $W/m2.xml -o $W/t.apk $W/r2.zip; "$B/zipalign" -f 4 $W/t.apk $W/tz.apk; signe $W/tz.apk $O/HalkTouches.apk
  # barre de titre des fenetres : dessin de HALK sur la barre d'Android
  sed 's/org.halk.cadre/org.halk.fenetres/; s/isStatic="false"/isStatic="true" android:resourcesMap="@xml\/remplace"/' $W/m.xml > $W/m3.xml; "$B/aapt2" compile --dir composants/fenetres/res -o $W/r3.zip; "$B/aapt2" link -I "$J" --manifest $W/m3.xml -o $W/f.apk $W/r3.zip --no-resource-deduping; "$B/zipalign" -f 4 $W/f.apk $W/fz.apk; signe $W/fz.apk $O/HalkFenetres.apk
  # couleurs HALK et tailles d'en-tete des applications fournies
  rm -rf $O/habillage; mkdir -p $O/habillage; for h in composants/habillage/*/; do t=$(basename $h); n=org.halk.style.$(echo $t | tr . _); sed "s/org.halk.cadre/$n/; s/targetPackage=\"android\"/targetPackage=\"$t\"/; s/isStatic=\"false\"/isStatic=\"true\"/" $W/m.xml > $W/mh.xml; [ $t != com.android.documentsui ] || sed -i 's/<overlay /<overlay android:targetName="DocumentsUICustomization" /' $W/mh.xml; "$B/aapt2" compile --dir $h -o $W/h.zip; "$B/aapt2" link -I "$J" --manifest $W/mh.xml -o $W/h.apk $W/h.zip --no-resource-deduping; "$B/zipalign" -f 4 $W/h.apk $W/hz.apk; signe $W/hz.apk $O/habillage/$n.apk; done
  # le petit programme de cette barre, commun a toutes les applications
  mkdir -p $W/f $W/fd; javac -nowarn --release 11 -cp $O/android-tout.jar:"$J" -d $W/f composants/fenetres/java/org/halk/fenetres/*.java; "$B/d8" --release --min-api 32 --lib $O/android-tout.jar --lib "$J" --output $W/fd $(find $W/f -name '*.class'); rm -f $O/halk-fenetres.jar; (cd $W/fd; zip -q -0 $O/halk-fenetres.jar classes.dex)
  # Parametres de HALK, a la place de ceux d'Android
  P=composants/parametres; mkdir -p $W/pc $W/pd; "$B/aapt2" compile --dir $P/res -o $W/p.zip; "$B/aapt2" link --manifest $P/AndroidManifest.xml -I "$J" -A $P/assets -0 png -o $W/p.apk $W/p.zip; javac -nowarn --release 11 -cp $O/android-tout.jar:"$J" -d $W/pc $P/java/org/halk/parametres/*.java; "$B/d8" --release --min-api 32 --lib $O/android-tout.jar --lib "$J" --output $W/pd $(find $W/pc -name '*.class'); (cd $W/pd; zip -q $W/p.apk classes.dex); "$B/zipalign" -f -p 4 $W/p.apk $W/pz.apk; signe $W/pz.apk $O/HalkParametres.apk
  # fenetres a la souris : code ajoute au serveur d'Android par corriger.sh
  mkdir -p $W/m $W/s $W/sd; javac -nowarn --release 11 -cp $O/android-tout.jar:"$J" -d $W/m $(find composants/serveur/modeles -name '*.java'); javac -nowarn --release 11 -cp $W/m:$O/android-tout.jar:"$J" -d $W/s $(find composants/serveur/java -name '*.java'); "$B/d8" --release --min-api 32 --lib $O/android-tout.jar --lib "$J" --classpath $W/m --output $W/sd $(find $W/s -name '*.class'); cp $W/sd/classes.dex $O/halk-serveur.dex; ls -la $O; }
poser(){ A=$1; D=$A/system/product/overlay; sudo mkdir -p $A/system/priv-app/HalkShell $D/config; sudo install -m 644 $O/HalkShell.apk $A/system/priv-app/HalkShell/HalkShell.apk; sudo mkdir -p $A/system/priv-app/HalkParametres; sudo install -m 644 $O/HalkParametres.apk $A/system/priv-app/HalkParametres/HalkParametres.apk; sudo install -m 644 $O/HalkCadre.apk $D/HalkCadre.apk; sudo install -m 644 $O/HalkTouches.apk $D/HalkTouches.apk; sudo install -m 644 $O/HalkFenetres.apk $D/HalkFenetres.apk
  sudo rm -f $D/org.halk.style.*; for h in $O/habillage/*.apk; do sudo install -m 644 $h $D/$(basename $h); done
  sudo install -m 644 $O/halk-fenetres.jar $A/system/framework/halk-fenetres.jar; sudo mkdir -p $A/system/etc/halk; sudo rm -rf $A/system/etc/halk/fenetres; sudo cp -r composants/fenetres/systeme $A/system/etc/halk/fenetres; sudo chown -R 0:0 $A/system/etc/halk; sudo chmod -R u=rwX,go=rX $A/system/etc/halk
  # ajoute ce programme a la liste du code commun, et au prechargement (une seule copie en memoire pour toutes les applications)
  sudo python3 - $A <<'V'
import sys; a=sys.argv[1]; p=a+'/system/etc/classpaths/bootclasspath.pb'; d=open(p,'rb').read(); j=b'/system/framework/halk-fenetres.jar'
if j not in d: e=bytes([0x0a,len(j)])+j+b'\x10\x01'; open(p,'ab').write(bytes([0x0a,len(e)])+e)
p=a+'/system/etc/preloaded-classes'; s=open(p).read(); c=[l for l in s.split('\n') if not l.startswith('org.halk.')]; i=max(k for k,l in enumerate(c) if l and not l.startswith('#'))+1
open(p,'w').write('\n'.join(c[:i]+['org.halk.fenetres.Titre','org.halk.fenetres.Titre$Barre','org.halk.fenetres.Titre$Bouton','org.halk.fenetres.Titre$Muet']+c[i:])); print('CODE COMMUN : halk-fenetres.jar ajoute')
V
  # des que ce fichier existe, Android ne lit plus que lui : les autres reglages de HALK y sont donc aussi
  echo '<config><overlay package="org.halk.capot" mutable="false" enabled="true"/><overlay package="org.halk.demarre" mutable="false" enabled="true"/><overlay package="org.halk.touches" mutable="false" enabled="true"/><overlay package="org.halk.fenetres" mutable="false" enabled="true"/>'$(for h in $O/habillage/*.apk; do echo "<overlay package=\"$(basename $h .apk)\" mutable=\"false\" enabled=\"true\"/>"; done)'<overlay package="org.halk.cadre" mutable="true" enabled="true"/></config>' | sudo tee $D/config/config.xml >/dev/null
  sudo install -o 0 -g 2000 -m 755 scripts/interface-secours.sh $A/system/bin/halk-interface
  # touche Super : elle ouvre le menu
  sudo sed -i -E 's/^key +125 .*/key 125   META_LEFT/; s/^key +126 .*/key 126   META_RIGHT/; s/^key +99 .*/key 99    TV_TIMER_PROGRAMMING/' $A/system/usr/keylayout/Generic.kl; sudo grep -nE '^key +(99|125|126) ' $A/system/usr/keylayout/Generic.kl
  # deux icones possibles pour l'accueil : HALK est choisi d'office, Launcher3 reste pour le secours
  P=$A/system/etc/preferred-apps; sudo mkdir -p $P; sudo tee $P/halk.xml >/dev/null <<'V'
<preferred-activities><item name="org.halk.shell/.Bureau" match="100000" always="true" set="1"><set name="org.halk.shell/.Bureau"/><filter><action name="android.intent.action.MAIN"/><cat name="android.intent.category.HOME"/><cat name="android.intent.category.DEFAULT"/></filter></item></preferred-activities>
V
  sudo mkdir -p $A/system/etc/permissions; sudo tee $A/system/etc/permissions/privapp-permissions-halk.xml >/dev/null <<V
<permissions><privapp-permissions package="org.halk.shell">$(sed -n 's/.*uses-permission android:name="\([^"]*\)".*/<permission name="\1"\/>/p' $I/android/AndroidManifest.xml | tr -d '\n')</privapp-permissions></permissions>
V
  sudo tee $A/system/etc/permissions/privapp-permissions-halk-parametres.xml >/dev/null <<V
<permissions><privapp-permissions package="org.halk.parametres">$(grep -o 'uses-permission android:name="[^"]*"' composants/parametres/AndroidManifest.xml | sed 's/uses-permission android:name=\("[^"]*"\)/<permission name=\1\/>/' | tr -d '\n')</privapp-permissions></permissions>
V
  echo "INTERFACE POSEE"; }
dessiner(){ mkdir -p $I/dessin/src/test/resources/com/android/tools; printf 'android_resource_apk=%s\nandroid_merged_manifest=%s\nandroid_merged_assets=%s\nandroid_custom_package=org.halk.shell\n' $O/ressources.apk $PWD/$I/android/AndroidManifest.xml $PWD/$I/android/assets > $I/dessin/src/test/resources/com/android/tools/test_config.properties; (cd $I/dessin; gradle --no-daemon -q test || { grep -hE -A14 "<failure|^Caused" build/test-results/test/*.xml | head -60; exit 1; }); }
"$@"
