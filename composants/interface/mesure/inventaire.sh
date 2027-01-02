#!/bin/bash
# Inventaire en images de tout ce que l'on peut voir : sert a trouver les restes d'Android. QUOI=avant : image complete telle quelle ; apres : avec les corrections du depot.
set -uo pipefail; cd "$(dirname "$0")/../../.."; mkdir -p rapport; M=composants/interface/mesure; note(){ echo "$*" | tee -a rapport/resume.md; }; sudo chmod 666 /dev/kvm
[ "$QUOI" = avant ] || bash scripts/image-essai.sh > rapport/image.txt 2>&1 || { note 'ECHEC image'; tail -40 rapport/image.txt; exit 1; }
S=127.0.0.1:5555; A="timeout 60 adb -s $S shell"
qemu-system-x86_64 -name halk -accel kvm -cpu n270,+lm,+syscall,+lahf_lm,+cx16 -smp 2 -m 1024 -display none -vga none -device virtio-vga,xres=1024,yres=600,edid=off -serial file:rapport/serie.txt -qmp unix:qmp,server,nowait -netdev user,id=n0,hostfwd=tcp::5555-:5555 -device e1000,netdev=n0,id=c0 -netdev user,id=n1,net=10.9.0.0/24,restrict=on -device e1000,netdev=n1,id=c1 -device virtio-tablet-pci -audiodev none,id=a -device intel-hda -device hda-duplex,audiodev=a \
  -drive file=HALK.img,format=raw,if=none,id=h,cache=unsafe,snapshot=on -device virtio-blk,drive=h -smbios type=1,product=HALK-ESSAI-LEGER -smbios type=3,manufacturer=Essai -boot c & P=$!
for i in $(seq 50); do sleep 6; adb connect $S >/dev/null 2>&1; [ "$($A getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; done; note "demarre apres $((i*6)) s, SELinux $($A getenforce)"; [ $i = 50 ] && { (cd . && python3 -c "import sys; sys.path.insert(0,'composants/interface/mesure'); from mesure import *; photo('bloque')"); $A 'logcat -d' > rapport/logcat.txt; kill $P; exit 1; }
adb -s $S root; sleep 8; adb connect $S; sleep 25; $A 'settings put system screen_off_timeout 1800000'

timeout 3000 python3 - <<'P' 2>&1 | tee rapport/journal.txt
import sys; sys.path.insert(0,'composants/interface/mesure'); from mesure import *
n=[0]
def vu(t,a=3): time.sleep(a); n[0]+=1; photo(f'{n[0]:02d}-{t}')
def droit(x,y): b=lambda d:[{'type':'btn','data':{'button':'right','down':d}}]; qmp('input-send-event',events=abs_(x,y)+b(True)); time.sleep(.05); qmp('input-send-event',events=b(False)); time.sleep(1)
W=lambda c: sh('am start -W '+c)
open('rapport/paquets.txt','w').write(sh('pm list packages -f -s; echo; pm list packages -3; echo; cmd package list features; echo; service list; echo; getprop; echo; dumpsys activity services | grep ServiceRecord; echo; ps -A -o PID,RSS,NAME,ARGS; free -m; cat /proc/meminfo; dumpsys input | head -400; settings list secure; settings list global; settings list system'))
open('rapport/memoire.txt','w').write(sh('dumpsys -t 60 meminfo',90))
vu('bureau',1)
W('-a android.settings.SETTINGS'); vu('parametres',4)
for i in range(5): sh('input swipe 500 480 500 120 300'); vu(f'parametres-bas-{i}',1.5)
for t,a in (('a-propos','-a android.settings.DEVICE_INFO_SETTINGS'),('ecran','-a android.settings.DISPLAY_SETTINGS'),('son','-a android.settings.SOUND_SETTINGS'),('wifi','-a android.settings.WIFI_SETTINGS'),('reseau','-a android.settings.WIRELESS_SETTINGS'),('bluetooth','-a android.settings.BLUETOOTH_SETTINGS'),('applications','-a android.settings.MANAGE_APPLICATIONS_SETTINGS'),('langue','-a android.settings.LOCALE_SETTINGS'),('clavier','-a android.settings.HARD_KEYBOARD_SETTINGS'),('saisie','-a android.settings.INPUT_METHOD_SETTINGS'),('securite','-a android.settings.SECURITY_SETTINGS'),('confidentialite','-a android.settings.PRIVACY_SETTINGS'),('accessibilite','-a android.settings.ACCESSIBILITY_SETTINGS'),('stockage','-a android.settings.INTERNAL_STORAGE_SETTINGS'),('date','-a android.settings.DATE_SETTINGS'),('gestes','-n com.android.settings/.SubSettings -e :settings:show_fragment com.android.settings.gestures.GestureSettings'),('systeme','-n com.android.settings/.SubSettings -e :settings:show_fragment com.android.settings.system.SystemDashboardFragment'),('notifications','-a android.settings.NOTIFICATION_SETTINGS'),('fond','-a android.settings.WALLPAPER_SETTINGS'),('developpeur','-a android.settings.APPLICATION_DEVELOPMENT_SETTINGS'),('autorisations','-a android.intent.action.MANAGE_PERMISSIONS')): W(a); vu('reglage-'+t,3)
sh('am force-stop com.android.settings')
# boites de dialogue et elements du systeme
W('-a android.intent.action.SEND -t text/plain -e android.intent.extra.TEXT essai'); vu('partage'); sh('input keyevent BACK')
W('-a android.intent.action.VIEW -d https://example.org'); vu('ouvrir-avec',4); sh('input keyevent BACK')
W('-a android.intent.action.DELETE -d package:com.amaze.filemanager'); vu('desinstaller'); sh('input keyevent BACK')
W('-a android.intent.action.RINGTONE_PICKER'); vu('sonnerie'); sh('input keyevent BACK')
sh('pm revoke org.eu.droid_ng.jellyfish android.permission.CAMERA; pm revoke com.amaze.filemanager android.permission.READ_EXTERNAL_STORAGE'); W('-n org.eu.droid_ng.jellyfish/acr.browser.lightning.MainActivity'); vu('navigateur',6)
W('-a android.content.pm.action.REQUEST_PERMISSIONS -n com.android.permissioncontroller/.permission.ui.GrantPermissionsActivity --esa android.content.pm.extra.REQUEST_PERMISSIONS_NAMES android.permission.CAMERA'); vu('permission'); sh('input keyevent BACK')
sh('am crash com.android.calculator2'); W('-n com.android.calculator2/.Calculator'); time.sleep(3); sh('am crash com.android.calculator2'); vu('plantage'); sh('input keyevent HOME')
W('-a android.intent.action.SET_ALARM'); vu('alarme',5); clic(300,300); vu('alarme-clic',2); sh('am start -a android.intent.action.SHOW_TIMERS'); vu('minuteur'); sh('input keyevent HOME')
W('-a android.intent.action.VIEW -t text/plain -n com.android.htmlviewer/.HTMLViewerActivity -d file:///system/etc/hosts'); vu('texte'); sh('input keyevent HOME')
W('-n com.android.documentsui/.files.FilesActivity'); vu('documents',5); droit(500,300); vu('documents-clic-droit',1); sh('input keyevent BACK; input keyevent HOME')
W('-n com.android.calculator2/.Calculator'); time.sleep(4); [tape(k) for k in '1234']; droit(600,200); vu('calculatrice-clic-droit',1); sh('input keyevent HOME')
W('-a android.settings.SETTINGS'); time.sleep(3); sh('input keyevent SEARCH'); vu('recherche-parametres',3); [tape(k) for k in 'wifi']; vu('recherche-parametres-texte',3); sh('input keyevent HOME')
e=lambda k,d:[{'type':'key','data':{'down':d,'key':{'type':'qcode','data':k}}}]
qmp('input-send-event',events=e('alt',True)); time.sleep(.1); tape('tab'); vu('alt-tab',1.5); tape('tab'); vu('alt-tab-2',1); qmp('input-send-event',events=e('alt',False)); vu('alt-tab-fin',1.5)
qmp('input-send-event',events=e('meta_l',True)); time.sleep(.1); tape('slash'); vu('super-slash',2); qmp('input-send-event',events=e('meta_l',False)); sh('input keyevent BACK; input keyevent HOME')
sh('cmd notification post -t Titre essai "Texte de la notification"'); vu('notification',1); 
sh('input keyevent KEYCODE_APP_SWITCH'); vu('recents',2); sh('input keyevent HOME'); sh('input keyevent KEYCODE_ASSIST'); vu('assistant',2); sh('input keyevent HOME')
sh('wm user-rotation lock 1'); vu('rotation',3); sh('wm user-rotation lock 0'); time.sleep(3)
sh('locksettings set-pin 1234; input keyevent SLEEP'); time.sleep(3); sh('input keyevent WAKEUP'); vu('verrou',3); tape('spc'); vu('verrou-code',2); [tape(k) for k in '1234']; tape('ret'); time.sleep(3); sh('locksettings clear --old 1234')
open('rapport/logcat.txt','w').write(sh('logcat -d')); open('rapport/textes.txt','w').write(sh("grep -rliaE 'bliss|android-x86' /system /vendor /product /system_ext 2>/dev/null | head -400",300))
P
kill $P; exit 0
# depuis les programmes d'origine
