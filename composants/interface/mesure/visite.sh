#!/bin/bash
# Mise au point : parcourt l'interface dans Android et photographie chaque ecran. Aucune mesure de vitesse.
set -uo pipefail; cd "$(dirname "$0")/../../.."; mkdir -p rapport; M=composants/interface/mesure; note(){ echo "$*" | tee -a rapport/resume.md; }; sudo chmod 666 /dev/kvm
bash scripts/image-essai.sh > rapport/image.txt 2>&1 || { note 'ECHEC image'; tail -40 rapport/image.txt; exit 1; }
A="timeout 60 adb -s 127.0.0.1:5555 shell"; X=${ECRAN:-xres=1024,yres=600}
qemu-system-x86_64 -name halk -accel kvm -cpu n270,+lm,+syscall,+lahf_lm,+cx16 -smp 2 -m 1024 -display none -vga none -device virtio-vga,$X,edid=off -serial file:rapport/serie.txt -qmp unix:qmp,server,nowait -nic user,model=e1000,hostfwd=tcp::5555-:5555 -device virtio-tablet-pci -audiodev none,id=a -device intel-hda -device hda-duplex,audiodev=a \
  -drive file=HALK.img,format=raw,if=none,id=h,cache=unsafe,snapshot=on -device virtio-blk,drive=h -smbios type=1,product=HALK-ESSAI-LEGER -smbios type=3,manufacturer=Essai -boot c & P=$!
for i in $(seq 40); do sleep 8; adb connect 127.0.0.1:5555 >/dev/null 2>&1; [ "$($A getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; done; note "demarre apres $((i*8)) s, SELinux $($A getenforce)"
python3 - <<'P'
import sys; sys.path.insert(0,'composants/interface/mesure'); from mesure import *
P=[0]; sp.run('adb -s 127.0.0.1:5555 root; sleep 6; adb connect 127.0.0.1:5555; sleep 2',shell=True)
def vue(n): P[0]+=1; photo('%02d-%s'%(P[0],n))
time.sleep(10); sh('setprop persist.sys.locale fr-FR; settings put system time_12_24 24; stop; start'); time.sleep(20)
for _ in range(60):
    if sh('getprop init.svc.bootanim').strip()=='stopped' and 'PRET' in sh('logcat -d -s HALK:*'): break
    time.sleep(3)
sp.run('adb -s 127.0.0.1:5555 unroot; sleep 6; adb connect 127.0.0.1:5555; sleep 2',shell=True); time.sleep(12); vue('depart'); sh('settings put system screen_off_timeout 1800000; settings put system time_12_24 24'); open('rapport/logcat-1.txt','w').write(sh('logcat -d'))
sh('input keyevent HOME'); time.sleep(4); vue('bureau'); clic(36,566); time.sleep(1.5); vue('menu'); q=lambda x,y: qmp('input-send-event',events=abs_(x,y)); q(170,375); time.sleep(.6); vue('survol'); [ (tape(c),time.sleep(.15)) for c in 'par' ]; time.sleep(.6); vue('recherche'); tape('esc'); time.sleep(1)
clic(830,566); time.sleep(1.5); vue('rapide'); tape('tab'); tape('tab'); time.sleep(.6); vue('rapide-clavier'); tape('esc'); time.sleep(1)
sh("cmd notification post -S bigtext -t 'Téléchargement terminé' essai1 'Vacances.jpg, 3,1 Mo'"); time.sleep(1.5); vue('carte'); time.sleep(6); sh("cmd notification post -t 'Copie terminée' essai2 '12 fichiers dans Documents'"); time.sleep(7); clic(987,566); time.sleep(1.5); vue('notifications'); tape('esc'); time.sleep(1)
clic(917,566); time.sleep(1.5); vue('calendrier'); tape('pgdn'); time.sleep(.6); vue('calendrier-suivant'); tape('esc'); time.sleep(1)
def droit(x,y): b=lambda d:[{'type':'btn','data':{'button':'right','down':d}}]; qmp('input-send-event',events=abs_(x,y)+b(True)); time.sleep(.05); qmp('input-send-event',events=b(False))
droit(100,566); time.sleep(1.5); vue('clic-droit-barre'); tape('esc'); time.sleep(1); droit(600,250); time.sleep(1.5); vue('clic-droit-bureau'); tape('esc'); time.sleep(1); clic(36,566); time.sleep(1); droit(170,375); time.sleep(1.5); vue('clic-droit-menu'); tape('esc'); time.sleep(1)
sh('am start -W -a android.settings.SETTINGS'); time.sleep(6); vue('parametres'); clic(830,566); time.sleep(1.5); vue('rapide-sur-parametres'); tape('print'); time.sleep(6); vue('apres-capture'); sh('screencap -p /data/local/tmp/c.png'); sp.run('adb -s 127.0.0.1:5555 pull /data/local/tmp/c.png rapport/capture-android.png; f=$(adb -s 127.0.0.1:5555 shell ls -t /sdcard/Pictures/Screenshots | head -1 | tr -d "\\r"); echo "capture : $f" >> rapport/resume.md; adb -s 127.0.0.1:5555 pull "/sdcard/Pictures/Screenshots/$f" rapport/capture-halk.png',shell=True)
tape('esc'); time.sleep(1); clic(987,566); time.sleep(1.5); vue('notifications-capture'); tape('esc'); time.sleep(1)
def super_(k): e=lambda d:[{'type':'key','data':{'down':d,'key':{'type':'qcode','data':'meta_l'}}}]; qmp('input-send-event',events=e(True)); time.sleep(.1); tape(k); time.sleep(.1); qmp('input-send-event',events=e(False)); time.sleep(2)
super_('a'); vue('super-a'); tape('esc'); time.sleep(1); super_('n'); vue('super-n'); tape('esc'); time.sleep(1); super_('c'); vue('super-c'); tape('esc'); time.sleep(1); touche('meta_l'); time.sleep(1.5); vue('super'); tape('esc'); time.sleep(1); super_('2'); time.sleep(4); vue('super-2')
# etape 2 : volume et menu d'extinction, par les vraies touches
touche('volumeup'); time.sleep(.8); vue('volume'); time.sleep(3); vue('volume-parti'); sh('input keyevent --longpress 26'); time.sleep(2); vue('extinction-bouton'); tape('right'); time.sleep(.5); vue('extinction-clavier'); tape('esc'); time.sleep(1)
sh('input keyevent HOME'); time.sleep(3); clic(100,566); time.sleep(3); touche('volumedown'); time.sleep(.8); vue('volume-sur-application'); time.sleep(3)
droit(600,30); time.sleep(.5); sh('input keyevent HOME'); time.sleep(3); droit(600,250); time.sleep(1); clic(640,270+16); time.sleep(7); vue('theme'); clic(987,566); time.sleep(1.5); vue('theme-notifications'); tape('esc'); time.sleep(1); clic(36,566); time.sleep(1.5); vue('theme-menu'); tape('esc')
sp.run('adb -s 127.0.0.1:5555 root; sleep 6; adb connect 127.0.0.1:5555; sleep 2',shell=True)
for n,c in (('logcat','logcat -d'),('sf','dumpsys SurfaceFlinger'),('fenetres','dumpsys window'),('memoire','dumpsys meminfo org.halk.shell; run-as x; showmap $(pidof org.halk.shell) 2>&1 | sort -k3 -n -r | head -60'),('notifs','dumpsys notification --noredact | head -80'),('taches','dumpsys activity activities | head -80'),('habillage','cmd overlay lookup --user 0 android android:dimen/status_bar_height; cmd overlay lookup --user 0 android android:bool/config_lidControlsSleep; cmd overlay dump org.halk.cadre; dumpsys package org.halk.cadre | head -20; getprop | grep halk; ls -laZ /dev/__properties__ | grep halk')): open('rapport/%s.txt'%n,'w').write(sh(c,90))
sh('uiautomator dump /data/local/tmp/u.xml'); open('rapport/accessibilite.xml','w').write(sh('cat /data/local/tmp/u.xml'))
P
kill $P; grep -hE " HALK +:|AndroidRuntime|avc:  denied" rapport/logcat.txt rapport/logcat-1.txt | sort -u | cut -c1-260 | tail -120 > rapport/essentiel.txt; note "plantages $(grep -c 'FATAL EXC' rapport/logcat.txt)"
# signature
# base 29 dec
# base 2
# base 1er janvier
# construction 53320693293
