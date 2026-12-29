#!/bin/bash
# Applications qui s'arretaient seules : la version de l'image et la version officielle la plus recente, dans les memes conditions.
set -uo pipefail; cd "$(dirname "$0")/../../.."; mkdir -p rapport neuf; note(){ echo "$*" | tee -a rapport/resume.md; }; sudo chmod 666 /dev/kvm; S=127.0.0.1:5555; A="timeout 90 adb -s $S shell"; B=$(ls -d $ANDROID_HOME/build-tools/3*/ | sort -V | tail -1)
curl -fsSL -H "Authorization: Bearer ${GH_TOKEN:-}" https://api.github.com/repos/TeamAmaze/AmazeFileManager/releases?per_page=4 | python3 -c "import json,sys; [print(r['tag_name'],r['published_at'],a['name'],a['browser_download_url']) for r in json.load(sys.stdin) for a in r['assets']]" | tee rapport/amaze-versions.txt
curl -fsSL "https://f-droid.org/api/v1/packages/com.machiav3lli.fdroid" | tee rapport/neo-versions.txt; echo
u=$(grep -E 'fdroid.*\.apk|play.*\.apk|\.apk' rapport/amaze-versions.txt | awk '{print $4}' | grep -i fdroid | head -1); [ -n "$u" ] || u=$(awk '{print $4}' rapport/amaze-versions.txt | grep 'apk$' | head -1); curl -fsSL -o neuf/amaze.apk "$u"
c=$(python3 -c "import json; print(json.load(open('rapport/neo-versions.txt'))['suggestedVersionCode'])"); curl -fsSL -o neuf/neo.apk "https://f-droid.org/repo/com.machiav3lli.fdroid_$c.apk"
for f in neuf/*.apk; do note "$f : $("$B/aapt2" dump badging $f | head -1 | cut -c1-140) $(sha256sum $f | cut -c1-64) signataire $("$B/apksigner" verify --print-certs $f | grep -oE 'SHA-256 digest: [0-9a-f]+' | head -1)"; "$B/aapt2" dump badging $f | grep -E "native-code|sdkVersion"; done
qemu-system-x86_64 -name halk -accel kvm -cpu n270,+lm,+syscall,+lahf_lm,+cx16 -smp 2 -m 1024 -display none -vga none -device virtio-vga,xres=1024,yres=600,edid=off -qmp unix:qmp,server,nowait -netdev user,id=n0,hostfwd=tcp::5555-:5555 -device e1000,netdev=n0,id=c0 -device virtio-tablet-pci -audiodev none,id=a -device intel-hda -device hda-duplex,audiodev=a \
  -drive file=HALK.img,format=raw,if=none,id=h,cache=unsafe,snapshot=on -device virtio-blk,drive=h -smbios type=1,product=HALK-ESSAI-LEGER -smbios type=3,manufacturer=Essai -boot c & P=$!
for i in $(seq 50); do sleep 6; adb connect $S >/dev/null 2>&1; [ "$($A getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; done; adb -s $S root; sleep 8; adb connect $S; sleep 40; $A 'settings put system screen_off_timeout 1800000'
photo(){ timeout 60 adb -s $S exec-out screencap -p > rapport/$1.png; }
arrets(){ $A 'logcat -d -b crash' | grep -c "Process: $1"; }
ancien_amaze(){ for i in $(seq 40); do $A "am start -n com.amaze.filemanager/.ui.activities.MainActivity >/dev/null; sleep 0.$((RANDOM%10)); sleep $((i%4)); input keyevent HOME; sleep 1; [ $((i%5)) = 0 ] && am force-stop com.amaze.filemanager"; done; note "Amaze $1 : 40 ouvertures quittees aussitot, arrets $(arrets com.amaze.filemanager)"; $A 'am start -n com.amaze.filemanager/.ui.activities.MainActivity'; sleep 6; photo amaze-$1; $A 'logcat -b crash -c'; }
droits(){ $A 'appops set com.amaze.filemanager MANAGE_EXTERNAL_STORAGE allow; appops set com.machiav3lli.fdroid REQUEST_INSTALL_PACKAGES allow; dumpsys deviceidle whitelist +com.machiav3lli.fdroid; pm grant com.machiav3lli.fdroid android.permission.POST_NOTIFICATIONS' >/dev/null 2>&1; }
touche(){ $A 'uiautomator dump /data/local/tmp/u.xml >/dev/null 2>&1; cat /data/local/tmp/u.xml' > u.xml; python3 - "$1" <<'P'
import re,sys
x=open('u.xml').read(); L=[(t or d,b) for t,d,b in re.findall(r'<node[^>]*? text="([^"]*)"[^>]*? content-desc="([^"]*)"[^>]*? bounds="([^"]*)"',x)]
print('ECRAN', [a for a,b in L if a][:40], file=open('rapport/ecrans.txt','a'))
for m in sys.argv[1].split('|'):
    for a,b in L:
        if a.lower()==m.lower(): p=list(map(int,re.findall(r'\d+',b))); print((p[0]+p[2])//2,(p[1]+p[3])//2); sys.exit()
P
}
neo(){ $A 'logcat -b crash -c; monkey -p com.machiav3lli.fdroid -c android.intent.category.LAUNCHER 1'; sleep 12; for i in $(seq 9); do c=$(touche "Finish|Done|Next|Continue|Skip|OK"); [ -n "$c" ] && $A "input tap $c"; sleep 4; done; photo neo-$1-entree; c=$(touche "Sync repositories|Sync|Synchronize repositories|Sync all"); [ -n "$c" ] && $A "input tap $c"
  for i in $(seq 40); do sleep 9; echo "$1 $i $($A 'dumpsys meminfo com.machiav3lli.fdroid' | grep -E 'Dalvik Heap|TOTAL PSS' | tr -s ' ' | tr '\n' ' ')" >> rapport/neo-memoire.txt; [ $((i%8)) = 0 ] && { photo neo-$1-$i; touche rien; $A 'input swipe 500 450 500 150 200; sleep 2; input keyevent HOME; sleep 1; monkey -p com.machiav3lli.fdroid -c android.intent.category.LAUNCHER 1'; }; done; photo neo-$1; note "F-Droid $1 : arrets $(arrets com.machiav3lli.fdroid), $(grep "^$1" rapport/neo-memoire.txt | grep -oE 'Dalvik Heap( [0-9]+){8}' | awk '{print $9}' | sort -n | tail -1) Ko de memoire Java au plus"; $A 'logcat -b crash -d' > rapport/neo-$1-arrets.txt; $A 'am force-stop com.machiav3lli.fdroid'; }
amaze(){ $A 'logcat -b crash -c'; for i in $(seq 30); do $A "am start -n com.amaze.filemanager/.ui.activities.MainActivity >/dev/null; sleep $((i%3)).$((RANDOM%10)); input tap 28 28; sleep 0.6; input tap 120 $((200+RANDOM%330)); sleep 0.$((RANDOM%10)); input keyevent $([ $((i%2)) = 0 ] && echo HOME || echo BACK); sleep 0.5; am start -a android.settings.SETTINGS >/dev/null; sleep 1"; [ $i = 9 ] && photo amaze-$1-9; done; note "Amaze $1 : 30 parcours rapides, arrets $(arrets com.amaze.filemanager)"; $A 'logcat -b crash -d' > rapport/amaze-$1-arrets.txt; $A 'am start -n com.amaze.filemanager/.ui.activities.MainActivity'; sleep 6; photo amaze-$1; }
droits
v=${VARIANTE:-ancien-192}; note "== $v"
[ ${v#*-} = 192 ] || { $A "setprop dalvik.vm.heapgrowthlimit ${v#*-}m; stop; start"; sleep 60; for i in $(seq 40); do adb connect $S >/dev/null; [ "$($A getprop sys.boot_completed | tr -d '\r')" = 1 ] && break; sleep 5; done; sleep 40; }
[ ${v%-*} = neuf ] && note "installation : $(adb -s $S install -r neuf/amaze.apk 2>&1 | tail -1) / $(adb -s $S install -r neuf/neo.apk 2>&1 | tail -1)"
$A 'pm list packages | grep -E "amaze|fdroid"; settings put global package_verifier_enable 0'; droits; neo $v
$A 'logcat -b crash -c'; for i in $(seq 60); do $A "am force-stop com.amaze.filemanager; am start -n com.amaze.filemanager/.ui.activities.MainActivity >/dev/null; sleep $((i%30/10)).$((i%10)); input keyevent HOME; sleep 1.5"; done; note "Amaze $v : 60 departs a froid quittes entre 0 et 3 s, arrets $(arrets com.amaze.filemanager)"; $A 'logcat -b crash -d' > rapport/amaze-$v-arrets.txt
$A 'logcat -d' | gzip > rapport/logcat.txt.gz; kill $P; cat rapport/resume.md
