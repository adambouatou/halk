#!/bin/bash
# Parametres de HALK, Alt+Tab, et absence des elements d'Android et du tactile. QUOI=avant : image complete telle quelle ; apres : avec les corrections du depot.
set -uo pipefail; cd "$(dirname "$0")/../../.."; mkdir -p rapport; M=composants/interface/mesure; note(){ echo "$*" | tee -a rapport/resume.md; }; sudo chmod 666 /dev/kvm
[ "$QUOI" = avant ] || bash scripts/image-essai.sh > rapport/image.txt 2>&1 || { note 'ECHEC image'; tail -40 rapport/image.txt; exit 1; }
S=127.0.0.1:5555; A="timeout 60 adb -s $S shell"
qemu-system-x86_64 -name halk -accel kvm -cpu n270,+lm,+syscall,+lahf_lm,+cx16 -smp 2 -m 1024 -display none -vga none -device virtio-vga,xres=1024,yres=600,edid=off -serial file:rapport/serie.txt -qmp unix:qmp,server,nowait -netdev user,id=n0,hostfwd=tcp::5555-:5555 -device e1000,netdev=n0,id=c0 -netdev user,id=n1,net=10.9.0.0/24,restrict=on -device e1000,netdev=n1,id=c1 -device virtio-tablet-pci -audiodev none,id=a -device intel-hda -device hda-duplex,audiodev=a \
  -drive file=HALK.img,format=raw,if=none,id=h,cache=unsafe,snapshot=on -device virtio-blk,drive=h -smbios type=1,product=HALK-ESSAI-LEGER -smbios type=3,manufacturer=Essai -boot c & P=$!
for i in $(seq 50); do sleep 6; adb connect $S >/dev/null 2>&1; [ "$($A getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; done; note "demarre apres $((i*6)) s, SELinux $($A getenforce)"; [ $i = 50 ] && { (cd . && python3 -c "import sys; sys.path.insert(0,'composants/interface/mesure'); from mesure import *; photo('bloque')"); $A 'logcat -d' > rapport/logcat.txt; kill $P; exit 1; }
adb -s $S root; sleep 8; adb connect $S; sleep 25; $A 'settings put system screen_off_timeout 1800000'


timeout 2400 python3 - <<'P' 2>&1 | tee rapport/journal.txt
import sys; sys.path.insert(0,'composants/interface/mesure'); from mesure import *
def note(b,n,t=''): l=('BON   ' if b else 'ECHEC ')+n+(' : '+str(t) if t!='' else ''); print(l,flush=True); open('rapport/resume.md','a').write(l+'\n')
e=lambda k,d:[{'type':'key','data':{'down':d,'key':{'type':'qcode','data':k}}}]
devant=lambda: (re.findall(r'mResumedActivity: .* ([\w.]+/[\w.$]+)|ResumedActivity: .* ([\w.]+/[\w.$]+)',sh('dumpsys activity activities')) or [('?','')])[0]
Q='org.halk.parametres'
def pid(): return sh('pidof '+Q).strip()
sh('logcat -c'); open('rapport/memoire.txt','w').write(sh('dumpsys -t 60 meminfo; free -m',90)); open('rapport/paquets.txt','w').write(sh('pm list packages -f; getprop; ps -A -o PID,RSS,NAME; settings list secure; settings list system; settings list global'))
A={'reseau':'WIFI_SETTINGS','bluetooth':'BLUETOOTH_SETTINGS','affichage':'DISPLAY_SETTINGS','son':'SOUND_SETTINGS','applis':'MANAGE_APPLICATIONS_SETTINGS','clavier':'HARD_KEYBOARD_SETTINGS','heure':'DATE_SETTINGS','vie':'PRIVACY_SETTINGS','stockage':'INTERNAL_STORAGE_SETTINGS','batterie':'BATTERY_SAVER_SETTINGS','apropos':'DEVICE_INFO_SETTINGS'}
def bas(n,k=3):
    for i in range(k): va(700,400); [ (qmp('input-send-event',events=[{'type':'btn','data':{'button':'wheel-down','down':d}}]),time.sleep(.03)) for _ in range(8) for d in (True,False)]; time.sleep(.8); photo(f'{n}-bas{i}')
va=lambda x,y: qmp('input-send-event',events=abs_(x,y))
def pages(s):
    for n,a in A.items(): sh(f'am start -W -a android.settings.{a}'); time.sleep(4 if n in('applis','heure','stockage') else 2.5); photo(f'{s}-{n}'); d=''.join(devant()); note(Q in d,f'{s} {n} : page de HALK',d); n in ('clavier','apropos','vie','affichage') and s=='en' and bas(f'{s}-{n}',2)
pages('en'); sh('am start -W -a android.settings.SETTINGS'); time.sleep(2); photo('en-accueil')
sh('am start -W -a android.settings.APPLICATION_DETAILS_SETTINGS -d package:com.amaze.filemanager'); time.sleep(3); photo('en-une-application'); bas('en-une-application',2)
# reglages qui agissent
sh('am start -W -a android.settings.DISPLAY_SETTINGS'); time.sleep(2)
echecs=[l for l in sh('logcat -d').splitlines() if 'ECHEC' in l or ('AndroidRuntime' in l and 'Process:' in l)]; note(not echecs,'aucune erreur dans le journal',echecs[:8])
# fenetre etroite, theme clair, francais
qmp('input-send-event',events=e('meta_l',True)); tape('left'); qmp('input-send-event',events=e('meta_l',False)); time.sleep(3); photo('etroite'); qmp('input-send-event',events=e('meta_l',True)); tape('up'); qmp('input-send-event',events=e('meta_l',False)); time.sleep(2)
sh('cmd uimode night no'); time.sleep(4); pages('clair'); sh('cmd uimode night yes'); time.sleep(3)
sh('settings put system system_locales fr-FR; setprop persist.sys.locale fr-FR; stop; start'); time.sleep(20)
for i in range(60):
    if sh('getprop sys.boot_completed; pidof org.halk.shell').split()[1:]: break
    time.sleep(3)
time.sleep(30); pages('fr'); k=sh('dumpsys input | grep -iE "KeyboardLayout|french"'); note('french' in k,'en francais, le clavier est AZERTY',k.strip()[:200])
# Alt+Tab
for c in ('com.android.calculator2/.Calculator','com.android.deskclock/.DeskClock'): sh('am start -W -n '+c); time.sleep(3)
avant=''.join(devant()); qmp('input-send-event',events=e('alt',True)); time.sleep(.1); tape('tab'); time.sleep(1); photo('alt-tab-1'); tape('tab'); time.sleep(.7); photo('alt-tab-2'); tape('tab'); time.sleep(.3); qmp('input-send-event',events=e('alt',False)); time.sleep(2); photo('alt-tab-3'); note(''.join(devant())!=avant,'Alt+Tab change de fenetre',(avant,''.join(devant())))
avant=''.join(devant()); qmp('input-send-event',events=e('alt',True)); time.sleep(.05); tape('tab'); time.sleep(.05); qmp('input-send-event',events=e('alt',False)); time.sleep(2); note(''.join(devant())!=avant,'Alt+Tab tres rapide',(avant,''.join(devant())))
qmp('input-send-event',events=e('meta_l',True)); time.sleep(.05); tape('slash'); qmp('input-send-event',events=e('meta_l',False)); time.sleep(2); photo('super-barre')
# ecran : il ne tourne pas
sh('wm user-rotation lock 1; settings put system user_rotation 1'); time.sleep(3); r=sh('dumpsys display | grep -m1 -oE "rotation [0-9]"; dumpsys window displays | grep -oE "mCurrentRotation=ROTATION_[0-9]+|mRotation=[0-9]" | head -1'); photo('rotation'); note('90' not in r and 'mRotation=1' not in r,'l ecran ne tourne pas',r); sh('wm user-rotation free; settings put system user_rotation 0')
# saisie : aucun clavier a l'ecran
sh('am start -W -a android.settings.DEVICE_INFO_SETTINGS'); time.sleep(2); clic(650,300); time.sleep(1); tape('a'); time.sleep(1); photo('saisie'); r=sh('dumpsys input_method | grep -E "mCurMethodId|mInputShown|mCurId"'); note('org.halk.shell' in r and 'mInputShown=true' not in r,'saisie de HALK, sans clavier a l ecran',r.replace('\n',' ')[:300])
l=[x for x in sh('pm list packages').split() if re.search('bliss|latin|tscal|music|com.android.phone$',x)]; note(not l,'programmes retires',l); g=[x for x in sh('getprop').splitlines() if re.search('bliss|android-x86',x,re.I) and 'halk' not in x]; note(not g,'aucun nom de BlissOS dans les proprietes',g)
open('rapport/logcat.txt','w').write(sh('logcat -d')); n=sorted({l.split('Process: ')[1].split(',')[0] for l in sh('logcat -d').splitlines() if 'AndroidRuntime' in l and 'Process: ' in l}); note(not n,'aucun arret d application',n)
P
kill $P; exit 0
