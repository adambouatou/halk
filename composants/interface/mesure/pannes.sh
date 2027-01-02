#!/bin/bash
# Reproduit une a une les pannes corrigees dans Android, puis le plein ecran d'une photo et d'une video, et verifie les signatures.
set -uo pipefail; cd "$(dirname "$0")/../../.."; mkdir -p rapport; M=composants/interface/mesure; note(){ echo "$*" | tee -a rapport/resume.md; }; sudo chmod 666 /dev/kvm
bash scripts/image-essai.sh > rapport/image.txt 2>&1 || { note 'ECHEC image'; tail -40 rapport/image.txt; exit 1; }; sudo apt-get install -y -q ffmpeg >/dev/null
ffmpeg -loglevel error -f lavfi -i testsrc2=s=640x360:r=25:d=40 -c:v libx264 -preset ultrafast -pix_fmt yuv420p video.mp4
S=127.0.0.1:5555; A="timeout 60 adb -s $S shell"
qemu-system-x86_64 -name halk -accel kvm -cpu n270,+lm,+syscall,+lahf_lm,+cx16 -smp 2 -m 1024 -display none -vga none -device virtio-vga,xres=1024,yres=600,edid=off -serial file:rapport/serie.txt -qmp unix:qmp,server,nowait -netdev user,id=n0,hostfwd=tcp::5555-:5555 -device e1000,netdev=n0,id=c0 -netdev user,id=n1,net=10.9.0.0/24,restrict=on -device e1000,netdev=n1,id=c1 -device virtio-tablet-pci -audiodev none,id=a -device intel-hda -device hda-duplex,audiodev=a \
  -drive file=HALK.img,format=raw,if=none,id=h,cache=unsafe,snapshot=on -device virtio-blk,drive=h -smbios type=1,product=HALK-ESSAI-LEGER -smbios type=3,manufacturer=Essai -boot c & P=$!
for i in $(seq 50); do sleep 6; adb connect $S >/dev/null 2>&1; [ "$($A getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; done; note "demarre apres $((i*6)) s, SELinux $($A getenforce)"; [ $i = 50 ] && { (cd . && python3 -c "import sys; sys.path.insert(0,'composants/interface/mesure'); from mesure import *; photo('bloque')"); $A 'logcat -d' > rapport/logcat.txt; kill $P; exit 1; }
adb -s $S root; sleep 8; adb connect $S; sleep 25; $A 'settings put system screen_off_timeout 1800000'; adb -s $S push video.mp4 /sdcard/Movies/video.mp4
timeout 1200 python3 - <<'P' 2>&1 | tee rapport/journal.txt
import sys; sys.path.insert(0,'composants/interface/mesure'); from mesure import *
def note(b,n,t=''): l=('BON   ' if b else 'ECHEC ')+n+(' : '+t if t else ''); print(l,flush=True); open('rapport/resume.md','a').write(l+'\n')
coeur=lambda: sh('pidof system_server').strip(); mort=lambda: [l for l in sh('logcat -d').splitlines() if 'FATAL EXC' in l or re.search(r'AndroidRuntime.*Process: ',l)]
def essai(n,f):
    a,m=coeur(),len(mort()); f(); time.sleep(6); b=coeur(); q=mort()[m:]; note(a==b and a!='' and not q,n,'' if a==b and not q else f'{a} puis {b} {q[:2]}'); photo('panne-'+re.sub(r'\W+','-',n)[:30])
def cable(on,c='c1'): qmp('set_link',name=c,up=on); time.sleep(5)
E='org.blissos.ethernetmanager'
def filaire(): sh(f'monkey -p {E} -c android.intent.category.LAUNCHER 1'); time.sleep(6); cable(False); cable(True)
essai('reseau filaire ouvert, cable retire puis remis',filaire)
def filaire2(): sh('input keyevent HOME'); time.sleep(2); sh(f'kill -9 $(pidof {E})'); time.sleep(2); cable(False); cable(True)
essai('reseau filaire arrete, cable retire puis remis',filaire2)
essai('partage de connexion par USB',lambda: sh('svc usb setFunctions rndis; svc usb setFunctions'))
essai('page Partage de connexion',lambda: sh('am start -W -n com.android.settings/.TetherSettings'))
essai('page Utilisation de la batterie',lambda: sh('am start -W -n com.android.settings/.Settings\\$PowerUsageSummaryActivity; am start -W -a android.intent.action.POWER_USAGE_SUMMARY; am start -W -n "com.android.settings/.SubSettings" -e ":settings:show_fragment" com.android.settings.fuelgauge.PowerUsageAdvanced'))
essai('page Urgence',lambda: sh('am start -W -n "com.android.settings/.SubSettings" -e ":settings:show_fragment" com.android.settings.emergency.EmergencyDashboardFragment'))
essai('page Geste d urgence',lambda: sh('am start -W -n "com.android.settings/.SubSettings" -e ":settings:show_fragment" com.android.settings.emergency.EmergencyGestureSettings'))
def droit(x,y): b=lambda d:[{'type':'btn','data':{'button':'right','down':d}}]; qmp('input-send-event',events=abs_(x,y)+b(True)); time.sleep(.05); qmp('input-send-event',events=b(False)); time.sleep(1)
def docs(): sh('monkey -p com.android.documentsui -c android.intent.category.LAUNCHER 1'); time.sleep(5); clic(28,28); time.sleep(2); photo('documents'); [droit(x,y) for x,y in ((120,400),(120,480),(120,530),(60,300))]
essai('clic droit dans la colonne de Documents',docs)
# le calendrier ouvre la page des alarmes
sh('input keyevent HOME'); time.sleep(3); clic(917,566); time.sleep(1.5); clic(800,497); time.sleep(5); note(devant()=='com.android.deskclock','calendrier : le bouton Alarmes ouvre l\'horloge',devant()); photo('alarmes')
# plein ecran
barre=lambda: 'isVisible=true' in ''.join(re.findall(r'Window #\d+ Window\{\w+ u0 Barre HALK\}.*?(isVisible=\w+)',sh('dumpsys window windows'),re.S)[:1])
sh('input keyevent HOME'); time.sleep(3); note(barre(),'barre visible sur le bureau'); tape('print'); time.sleep(6); sh('content call --uri content://media --method scan_volume --arg external_primary'); time.sleep(4)
def ouvre(quoi,mime,c): u=re.findall(r'_id=(\d+)',sh(f'content query --uri content://media/external/{quoi}/media --projection _id')); sh(f'am start -W -a android.intent.action.VIEW -d content://media/external/{quoi}/media/{u[-1] if u else 0} -t {mime} -n com.android.gallery3d/{c} --grant-read-uri-permission')
ouvre('images','image/png','.app.GalleryActivity'); time.sleep(12); note(not barre(),'photo : barre effacee'); photo('photo-plein-ecran'); clic(500,300); time.sleep(2); note(barre(),'photo : un clic ramene la barre'); photo('photo-clic'); print('vue',re.findall(r'(?:Window #\d+ .*gallery.*|isVisible=\w+|vsysui=.*|fl=.*)',sh('dumpsys window windows'))[:12]); sh('input tap 500 300'); time.sleep(2); photo('photo-doigt'); print('doigt',barre()); clic(500,300); time.sleep(5); photo('photo-clic2'); print('clic2',barre()); tape('esc'); time.sleep(3); photo('photo-esc'); print('esc',barre(),devant()); sh('input keyevent HOME'); time.sleep(3); note(barre(),'retour au bureau : barre presente')
def video():
    sh('logcat -c'); ouvre('video','video/mp4','.app.MovieActivity'); time.sleep(8); photo('video-1'); time.sleep(1.5); photo('video-2'); d=sp.run('compare -metric AE rapport/video-1.png rapport/video-2.png null: 2>&1',shell=True,capture_output=True,text=True).stdout; l=sh('logcat -d'); note('gralloc-mapper' not in l and 'MediaPlayer: Error' not in l and float((re.findall(r'[\d.e+]+',d) or ['0'])[0])>5000,'video : elle se lit et bouge',d[:30])
video(); time.sleep(3); note(not barre(),'video : barre effacee'); photo('video-plein-ecran'); clic(500,300); time.sleep(1.2); note(barre(),'video : un clic ramene la barre'); photo('video-clic'); time.sleep(7); note(not barre(),'video : la barre repart seule'); sh('input keyevent HOME'); time.sleep(3); note(barre(),'retour au bureau apres la video'); photo('fin')
# page d'une application dans Parametres, selection a la souris dans un dossier vide, retouche d'une photo
essai('page Batterie',lambda: sh('am start -W -a android.intent.action.POWER_USAGE_SUMMARY'))
essai('utilisation de la batterie',lambda: sh('am start -W -n com.android.settings/.SubSettings -e :settings:show_fragment com.android.settings.fuelgauge.PowerUsageAdvanced'))
essai('page d une application, ligne Batterie',lambda: sh('am start -W -a android.settings.APPLICATION_DETAILS_SETTINGS -d package:com.android.deskclock'))
def vide():
    sh('mkdir -p /sdcard/Vide'); sh('am start -W -a android.intent.action.VIEW -d content://com.android.externalstorage.documents/document/primary%3AVide -t vnd.android.document/directory -n com.android.documentsui/.files.FilesActivity'); time.sleep(5); b=lambda d:[{'type':'btn','data':{'button':'left','down':d}}]
    qmp('input-send-event',events=abs_(500,300)+b(True)); [ (time.sleep(.05), qmp('input-send-event',events=abs_(500+20*k,300+10*k))) for k in range(12) ]; photo('selection'); qmp('input-send-event',events=b(False)); time.sleep(1)
essai('selection a la souris dans un dossier vide',vide)
def retouche(): u=re.findall(r'_id=(\d+)',sh('content query --uri content://media/external/images/media --projection _id')); sh(f'am start -W -a android.intent.action.EDIT -d content://media/external/images/media/{u[-1]} -t image/png -n com.android.gallery3d/.filtershow.FilterShowActivity --grant-read-uri-permission'); time.sleep(8)
# choix de sonnerie : il s'ouvre, montre sa liste, et peut etre quitte pendant qu'il la charge
sonnerie=lambda: sh('am start -n com.android.deskclock/.ringtone.RingtonePickerActivity --ei extra_title 17039370 --ei extra_default_ringtone_name 17039370 --eu extra_default_ringtone_uri content://settings/system/alarm_alert --eu extra_ringtone_uri content://settings/system/alarm_alert --el extra_alarm_id 1')
def quitte():
    for k in range(8): sh('am force-stop com.android.deskclock'); sonnerie(); time.sleep(.15*k); sh('input keyevent HOME'); time.sleep(1.5)
essai('choix de sonnerie quitte pendant son chargement',quitte)
essai('choix de sonnerie',sonnerie); note('RingtonePickerActivity' in sh('dumpsys activity activities | grep -m1 ResumedActivity'),'choix de sonnerie ouvert'); sh('input keyevent HOME'); time.sleep(2)
essai('retouche d une photo',retouche); note(devant()=='com.android.gallery3d','retouche : la page reste ouverte',devant())
# signatures : une application signee avec la cle d'essai publique ne doit rien obtenir
note('com.android.shell' in sh('pm list packages com.android.shell'),'gestionnaire de paquets actif'); c=sh('dumpsys package org.halk.shell | grep -m1 -A2 signatures; dumpsys package android | grep -m1 signatures'); print(c)
open('rapport/logcat.txt','w').write(sh('logcat -d')); open('rapport/seinfo.txt','w').write(sh('logcat -d -b crash')+sh('ps -AZ | grep -E "platform_app|system_app|mediaprovider|network_stack|halk"'))
P
cat > essai-cle.sh <<'K'
# une petite application signee avec la cle publique d'AOSP demande un droit reserve au systeme
B=$(ls -d ${ANDROID_HOME:-/usr/local/lib/android/sdk}/build-tools/3*/ | sort -V | tail -1); J=$(ls -d ${ANDROID_HOME:-/usr/local/lib/android/sdk}/platforms/android-3[2-9]*/android.jar | sort -V | head -1); W=$(mktemp -d)
for f in platform.pk8 platform.x509.pem; do curl -fsSL --retry 5 "https://android.googlesource.com/platform/build/+/refs/heads/android12L-release/target/product/security/$f?format=TEXT" | base64 -d > $W/$f; done
m(){ echo "<manifest xmlns:android=\"http://schemas.android.com/apk/res/android\" package=\"$1\" $2 android:versionCode=\"1\"><uses-sdk android:minSdkVersion=\"32\" android:targetSdkVersion=\"32\"/><uses-permission android:name=\"android.permission.INTERNAL_SYSTEM_WINDOW\"/><application android:hasCode=\"false\"/></manifest>" > $W/m.xml; "$B/aapt2" link --manifest $W/m.xml -I $J -o $W/a.apk; "$B/zipalign" -f 4 $W/a.apk $W/$1.apk; "$B/apksigner" sign --key $W/platform.pk8 --cert $W/platform.x509.pem --min-sdk-version 32 $W/$1.apk; adb -s $S install $W/$1.apk 2>&1 | tail -1; }
export S; r=$(m essai.cle ''); d=$($A 'dumpsys package essai.cle' | grep 'INTERNAL_SYSTEM_WINDOW: granted=true'); [ -z "$d" ] && note "BON   cle publique d'essai : installation « $r », droit du systeme refuse" || note "ECHEC cle publique d'essai : droit accorde"
r=$(m essai.partage 'android:sharedUserId="android.uid.system"'); echo "$r" | grep -q Success && note "ECHEC cle publique d'essai : entree dans le systeme" || note "BON   cle publique d'essai : entree dans le systeme refusee ($(echo "$r" | cut -c1-120))"
K
. ./essai-cle.sh; cat rapport/resume.md; kill $P
# galerie
# base 29 dec
# base 2
# fenetre vide
# numero d'urgence
# applications
# base 1er janvier
# construction 53189855087

# 2 janvier
# retour
# texte
