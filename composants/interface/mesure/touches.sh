#!/bin/bash
# Raccourcis clavier des applications de telephone, avec une petite application qui note les gestes recus. QUOI=avant : image complete telle quelle ; apres : avec les corrections du depot.
set -uo pipefail; cd "$(dirname "$0")/../../.."; mkdir -p rapport; M=composants/interface/mesure; note(){ echo "$*" | tee -a rapport/resume.md; }; sudo chmod 666 /dev/kvm
[ "$QUOI" = avant ] || bash scripts/image-essai.sh > rapport/image.txt 2>&1 || { note 'ECHEC image'; tail -40 rapport/image.txt; exit 1; }
S=127.0.0.1:5555; A="timeout 60 adb -s $S shell"
qemu-system-x86_64 -name halk -accel kvm -cpu n270,+lm,+syscall,+lahf_lm,+cx16 -smp 2 -m 1024 -display none -vga none -device virtio-vga,xres=1024,yres=600,edid=off -serial file:rapport/serie.txt -qmp unix:qmp,server,nowait -netdev user,id=n0,hostfwd=tcp::5555-:5555 -device e1000,netdev=n0,id=c0 -netdev user,id=n1,net=10.9.0.0/24,restrict=on -device e1000,netdev=n1,id=c1 -device virtio-tablet-pci -audiodev none,id=a -device intel-hda -device hda-duplex,audiodev=a \
  -drive file=HALK.img,format=raw,if=none,id=h,cache=unsafe,snapshot=on -device virtio-blk,drive=h -smbios type=1,product=HALK-ESSAI-LEGER -smbios type=3,manufacturer=Essai -boot c & P=$!
for i in $(seq 50); do sleep 6; adb connect $S >/dev/null 2>&1; [ "$($A getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; done; note "demarre apres $((i*6)) s, SELinux $($A getenforce)"; [ $i = 50 ] && { (cd . && python3 -c "import sys; sys.path.insert(0,'composants/interface/mesure'); from mesure import *; photo('bloque')"); $A 'logcat -d' > rapport/logcat.txt; kill $P; exit 1; }
adb -s $S root; sleep 8; adb connect $S; sleep 25; $A 'settings put system screen_off_timeout 1800000'


S=${ANDROID_HOME:-/usr/local/lib/android/sdk}; B=$(ls -d "$S"/build-tools/3*/ | sort -V | tail -1); J=$(ls -d "$S"/platforms/android-3[2-9]*/android.jar | sort -V | head -1); W=$(mktemp -d); mkdir $W/c; javac -nowarn --release 11 -cp $J -d $W/c composants/interface/mesure/appli/java/org/halk/essai/*.java; "$B/d8" --min-api 26 --lib $J --output $W $(find $W/c -name '*.class'); "$B/aapt2" link --manifest composants/interface/mesure/appli/AndroidManifest.xml -I $J -o $W/a.apk; (cd $W; zip -q a.apk classes.dex); "$B/zipalign" -f 4 $W/a.apk $W/z.apk; keytool -genkeypair -keystore $W/k -storepass halkhalk -keypass halkhalk -alias h -keyalg RSA -keysize 2048 -validity 1000 -dname CN=essai >/dev/null 2>&1; "$B/apksigner" sign --ks $W/k --ks-pass pass:halkhalk $W/z.apk; $A install -r $W/z.apk >/dev/null 2>&1 || adb -s 127.0.0.1:5555 install -r $W/z.apk
timeout 1800 python3 - <<'P' 2>&1 | tee rapport/journal.txt
import sys; sys.path.insert(0,'composants/interface/mesure'); from mesure import *
def note(b,n,t=''): l=('BON   ' if b else 'ECHEC ')+n+(' : '+str(t) if t!='' else ''); print(l,flush=True); open('rapport/resume.md','a').write(l+'\n')
e=lambda k,d:[{'type':'key','data':{'down':d,'key':{'type':'qcode','data':k}}}]
def recu(f,a=1.2): sh('logcat -c'); f(); time.sleep(a); return [l.split('ESSAI   : ')[-1].split('ESSAI : ')[-1].strip() for l in sh('logcat -d -s ESSAI:*').splitlines() if 'ESSAI' in l]
def tenu(ks,t=.6): [qmp('input-send-event',events=e(k,True)) for k in ks]; time.sleep(t); photo('tenu-'+'-'.join(ks)); [qmp('input-send-event',events=e(k,False)) for k in ks]
def genre(g): sh(f'am force-stop org.halk.essai; mkdir -p /data/data/org.halk.essai/files; printf "genre\\t{g}\\n" > /data/data/org.halk.essai/files/halk-touches.tsv; chmod -R 777 /data/data/org.halk.essai/files; restorecon -R /data/data/org.halk.essai'); sh('am start -W -n org.halk.essai/.Page'); time.sleep(4)
sh('am start -W -n org.halk.essai/.Page'); time.sleep(4); photo('0-ouverte')
def voit(n,k,mot,f=None): r=recu(f or (lambda: tape(k))); note(any(mot in x for x in r),n,r[-6:])
genre(0); photo('1-video'); voit('video : bas = suivante','down','SUIVANTE'); voit('video : haut = precedente','up','PRECEDENTE'); voit('video : J = suivante','j','SUIVANTE'); voit('video : espace = clic','spc','CLIC'); voit('video : L = double clic','l','DOUBLE'); voit('video : droite','right','DROITE')
va=lambda x,y: qmp('input-send-event',events=abs_(x,y))
va(500,300); time.sleep(.3); voit('video : molette = suivante','','SUIVANTE',lambda: (qmp('input-send-event',events=[{'type':'btn','data':{'button':'wheel-down','down':True}}]),qmp('input-send-event',events=[{'type':'btn','data':{'button':'wheel-down','down':False}}])))
r=recu(lambda: clic(400,350)); note(any('src 1002' in x for x in r) and any('CLIC' in x for x in r),'video : le clic de souris est un doigt',r)
tape('f1'); time.sleep(1); photo('2-aide-video'); tape('f2'); time.sleep(.6); clic(700,420); time.sleep(.6); photo('3-place'); tape('g'); time.sleep(.8); photo('4-aide-touche'); tape('f1'); time.sleep(.5); voit('touche ajoutee : G clique a la place choisie','g','CLIC 6')
clic(300,108); time.sleep(1); [tape(k) for k in 'jkl']; time.sleep(1); photo('5-texte'); r=sh('uiautomator dump /sdcard/u.xml >/dev/null; cat /sdcard/u.xml'); note('text="jkl"' in r,'dans un texte, les lettres s ecrivent',re.findall(r'text="([^"]*)" resource-id="" class="android.widget.EditText',r))
genre(1); photo('6-fil'); voit('fil : 3 = bouton du milieu','3','CLIC 50'); voit('fil : droite','right','DROITE'); voit('fil : bas defile','down','DOIGTS'); tape('f1'); time.sleep(.8); photo('7-aide-fil'); tape('esc'); time.sleep(.5)
genre(2); voit('jeu a glisser : haut','up','SUIVANTE'); voit('jeu a glisser : D = droite','d','GAUCHE')
genre(3); r=recu(lambda: tenu(['w'])); note(any('ACTION_DOWN' in x for x in r) and any('ACTION_UP' in x for x in r),'manette : avancer',r); r=recu(lambda: tenu(['w','right'])); note(any('DOIGTS 2' in x for x in r),'manette : avancer et tourner la vue en meme temps, deux doigts',r[:8]); r=recu(lambda: (qmp('input-send-event',events=e('w',True)),time.sleep(.3),clic(700,300),time.sleep(.2),qmp('input-send-event',events=e('w',False)))); note(any('DOIGTS 2' in x for x in r),'manette : avancer et cliquer a la souris, deux doigts',r[:8]); tape('f1'); time.sleep(.8); photo('8-aide-manette'); tape('f1'); time.sleep(.4)
r=recu(lambda: (qmp('input-send-event',events=[{'type':'btn','data':{'button':'wheel-up','down':True}}]),qmp('input-send-event',events=[{'type':'btn','data':{'button':'wheel-up','down':False}}]))); note(any('PINCE' in x for x in r),'manette : molette = zoom',r[-4:])
genre(4); voit('simple : page bas defile','pgdn','SUIVANTE'); sh('cmd uimode night no'); time.sleep(4); tape('f1'); time.sleep(1); photo('9-aide-clair'); sh('cmd uimode night yes'); genre(0)
open('rapport/logcat.txt','w').write(sh('logcat -d'))
P
kill $P; exit 0
