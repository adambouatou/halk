#!/bin/bash
# Volume et menu d'extinction : delais releves a l'ecran, chaque bouton, clavier, ecran verrouille par un code, accueil de secours.
set -uo pipefail; cd "$(dirname "$0")/../../.."; mkdir -p rapport; M=composants/interface/mesure; note(){ echo "$*" | tee -a rapport/resume.md; }; sudo chmod 666 /dev/kvm
bash scripts/image-essai.sh > rapport/image.txt 2>&1 || { note 'ECHEC image'; tail -40 rapport/image.txt; exit 1; }
S=127.0.0.1:5555; A="timeout 60 adb -s $S shell"
qemu-system-x86_64 -name halk -accel kvm -cpu n270,+lm,+syscall,+lahf_lm,+cx16 -smp 2 -m 1024 -display none -vga none -device VGA,xres=1024,yres=600,edid=on -serial file:rapport/serie.txt -qmp unix:qmp,server,nowait -netdev user,id=n0,hostfwd=tcp::5555-:5555 -device e1000,netdev=n0,id=c0 -netdev user,id=n1,net=10.9.0.0/24,restrict=on -device e1000,netdev=n1,id=c1 -device virtio-tablet-pci -audiodev none,id=a -device intel-hda -device hda-duplex,audiodev=a \
  -drive file=HALK.img,format=raw,if=none,id=h,cache=unsafe,snapshot=on -device virtio-blk,drive=h -smbios type=1,product=HALK-ESSAI-VEILLE -smbios type=3,manufacturer=Essai -boot c & P=$!; echo $P > pid
for i in $(seq 50); do sleep 6; adb connect $S >/dev/null 2>&1; [ "$($A getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; done; note "demarre apres $((i*6)) s, SELinux $($A getenforce)"; [ $i = 50 ] && { (cd . && python3 -c "import sys; sys.path.insert(0,'composants/interface/mesure'); from mesure import *; photo('bloque')"); $A 'logcat -d' > rapport/logcat.txt; kill $P; exit 1; }
adb -s $S root; sleep 8; adb connect $S; sleep 25; $A 'settings put system screen_off_timeout 1800000'
# une application ordinaire, sans aucun droit
B=$(ls -d ${ANDROID_HOME:-/usr/local/lib/android/sdk}/build-tools/3*/ | sort -V | tail -1); J=$(ls -d ${ANDROID_HOME:-/usr/local/lib/android/sdk}/platforms/android-3[2-9]*/android.jar | sort -V | head -1); W=$(mktemp -d)
echo '<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="essai.simple" android:versionCode="1"><uses-sdk android:minSdkVersion="32" android:targetSdkVersion="32"/><application android:hasCode="false" android:debuggable="true"/></manifest>' > $W/m.xml; "$B/aapt2" link --manifest $W/m.xml -I $J -o $W/a.apk; "$B/zipalign" -f 4 $W/a.apk $W/z.apk; keytool -genkeypair -keystore $W/k -storepass essaiessai -alias a -keyalg RSA -dname CN=essai >/dev/null 2>&1; "$B/apksigner" sign --ks $W/k --ks-pass pass:essaiessai $W/z.apk; note "application ordinaire : $(adb -s $S install $W/z.apk 2>&1 | tail -1)"
timeout 3300 python3 - <<'P' 2>&1 | tee rapport/journal.txt
import sys; sys.path.insert(0,'composants/interface/mesure'); from mesure import *
sh0=sh
def sh(c,t=20): return sh0(c,t)
def note(b,n,t=''):
    if 'vivant' in globals() and not n.startswith('Eteindre') and not vivant(): b=False; t='la machine ne repond pas'
    l=('BON   ' if b else 'ECHEC ')+n+(' : '+str(t) if t!='' else ''); print(l,flush=True); open('rapport/resume.md','a').write(l+'\n')
def image(): qmp('screendump',filename='v.ppm'); d=open('v.ppm','rb').read(); return d[-1024*HAUT*3:]
def zone(d,x0,y0,x1,y1): return b''.join(d[(y*1024+x0)*3:(y*1024+x1)*3] for y in range(y0,y1,4))
def delai(z,geste): # temps entre la touche et la premiere image changee a l'ecran
    a=zone(image(),*z); t=geste()
    while time.time()-t<4:
        if zone(image(),*z)!=a: return (time.time()-t)*1000
    return 9999
def bas(k,d): qmp('input-send-event',events=[{'type':'key','data':{'down':d,'key':{'type':'qcode','data':k}}}]); return time.time()
def halk(): return re.findall(r': ((?:OUVRE|FERME) \S+)',sh('logcat -d -s HALK:*'))
def vide(): sh('logcat -c')
def son(): return sh('cmd media_session volume --stream 3 --get | grep -oE "volume is [0-9]+"').strip()
def eveil(): return (re.search(r'mWakefulness=(\w+)',sh('dumpsys power')) or [0,'?'])[1]
def verrou(): return 'mDreamingLockscreen=true' in sh('dumpsys window')
def dort(n,s=40): # vraie mise en veille : la machine virtuelle elle-meme est suspendue
    t=time.time(); v=''
    while time.time()-t<s and v!='suspended': time.sleep(.5); v=qmp('query-status').get('return',{}).get('status','')
    d=time.time()-t; time.sleep(3); qmp('system_wakeup'); time.sleep(6); sp.run('timeout 5 adb disconnect 127.0.0.1:5555; timeout 8 adb connect 127.0.0.1:5555',shell=True,capture_output=True); time.sleep(3)
    if v!='suspended': trace('bloque'); photo('bloque'); open('rapport/veille.txt','a').write(n+'\n'+sh('getprop | grep -iE "sleep|veille"; cat /sys/power/state /sys/power/mem_sleep; grep -r . /sys/power/suspend_stats; cat /sys/power/wake_lock; dmesg | tail -40; cat /proc/cmdline'))
    for _ in range(10):
        if eveil()=='Awake': break
        vivant()
    note(v=='suspended',n,f'{v} apres {d:.0f} s')
def vivant():
    for _ in range(12):
        if sh('echo vivant',8).strip()=='vivant': return True
        sp.run('timeout 5 adb disconnect 127.0.0.1:5555; timeout 8 adb connect 127.0.0.1:5555',shell=True,capture_output=True); time.sleep(3)
    return False
def trace(n): open('rapport/logcat-'+n+'.txt','w').write(sh('logcat -d -b all | tail -6000'))
VOL=(364,470,660,516); EXT=(264,150,760,450); X={'eteindre':338,'redemarrer':454,'veille':570,'verrouiller':686}
def menu():
    t0=bas('power',True); time.sleep(1.2); bas('power',False); time.sleep(1.5)
sh('setprop sleep.state none; setprop essai.veille x'); sh('input keyevent HOME'); time.sleep(4); qmp('input-send-event',events=abs_(900,100)); time.sleep(1)
d=[]
for i in range(12): d.append(delai(VOL,lambda: touche('volumeup' if i%2 else 'volumedown'))); time.sleep(4)
d.sort(); note(d[-1]<=150,'volume montre en 150 ms',f'{d[6]:.0f} ms en general, {d[-1]:.0f} ms au pire')
d=[]
for i in range(6): d.append(delai(EXT,lambda: bas('power',True))-500); time.sleep(.6); bas('power',False); time.sleep(1); tape('esc'); time.sleep(2)
d.sort(); note(d[-1]<=300,'menu d extinction montre 300 ms apres l appui long reconnu',f'{d[3]:.0f} ms en general, {d[-1]:.0f} ms au pire')
note(eveil()=='Awake','l appui long n eteint pas l ecran',eveil())
# volume : le chiffre suit la touche, le curseur se regle a la souris, le panneau reste tant qu on s en sert, puis part
vide(); a=son(); touche('volumeup'); time.sleep(.6); touche('volumeup'); time.sleep(.6); b=son(); note(a!=b,'la touche change le son',a+' puis '+b); clic(440,493); time.sleep(.5); c=son(); clic(590,493); time.sleep(.5); e=son(); note(c!=e,'le curseur regle le son',c+' puis '+e); photo('volume'); note(halk()==['OUVRE volume'],'le volume reste pendant qu on s en sert',halk()); time.sleep(3.5); note(halk()==['OUVRE volume','FERME volume'],'le volume part seul',halk())
# aucun panneau d'Android a la place ou en plus
w=lambda: re.findall(r'Window\{\w+ u\d+ ([^}]+)\}',sh('dumpsys window windows | grep "Window #"')); touche('volumeup'); time.sleep(.6); note(not [x for x in w() if 'olume' in x and 'HALK' not in x],'pas de volume d Android en double',w()); time.sleep(3)
menu(); photo('extinction'); note(halk()[-1:]==['OUVRE extinction'],'menu d extinction ouvert',halk()[-2:]); note(not [x for x in w() if 'lobalActions' in x or 'ActionsDialog' in x],'pas de menu d Android en double'); time.sleep(6); note(halk()[-1:]==['OUVRE extinction'] and not [x for x in w() if 'ctionsDialog' in x],'toujours seul apres 6 s')
clic(678,423); time.sleep(1); note(halk()[-1:]==['FERME extinction'],'bouton Annuler'); menu(); clic(60,80); time.sleep(1); note(halk()[-1:]==['FERME extinction'],'clic a cote'); menu(); tape('esc'); time.sleep(1); note(halk()[-1:]==['FERME extinction'],'touche Echap')
# avec un code : rien de HALK sur l ecran verrouille, Android garde ses propres panneaux
trace('veille'); sh('locksettings set-pin 1357'); menu(); clic(X['verrouiller'],292); time.sleep(4); vivant(); sh('input keyevent WAKEUP'); time.sleep(4); note(verrou(),'l ecran est verrouille'); photo('verrouille'); vide()
touche('volumeup'); time.sleep(1); photo('verrouille-volume'); note(not halk(),'verrouille : volume laisse a Android',halk()); time.sleep(4); menu(); photo('verrouille-extinction'); note(not halk(),'verrouille : menu laisse a Android',halk()); note(not [x for x in w() if 'ctionsDialog' in x],'verrouille : menu ferme, regle d Android gardee'); note(verrou(),'verrouille : toujours verrouille'); sh('input keyevent BACK'); time.sleep(1)
# une application ordinaire ne peut pas demander ces panneaux : sans le droit du systeme, la demande est refusee
tape('spc'); time.sleep(2); photo('code'); [ (tape(c),time.sleep(.3)) for c in '1357' ]; tape('ret'); time.sleep(5); vivant(); photo('deverrouille'); note(not verrou(),'deverrouille par le code'); sh('locksettings clear --old 1357'); time.sleep(2); sh('settings get global adb_enabled'); b=sh('dumpsys activity broadcasts | grep -A12 "org.halk.EXTINCTION" | head -40'); note('requiredPermission=android.permission.STATUS_BAR_SERVICE' in b and 'protectionLevel:signature' in sh('dumpsys package permission android.permission.STATUS_BAR_SERVICE | tr -d " "').replace('prot=','protectionLevel:'),'demande reservee aux programmes signes par le systeme',b[:300]); trace('refus')
# secours : les panneaux d Android reviennent
sh('halk-interface secours',70); time.sleep(45); vivant(); trace('secours'); photo('secours'); print('secours : coeur',sh('pidof system_server; getprop sys.boot_completed; uptime')); sh('input keyevent HOME'); time.sleep(5); menu(); photo('secours-extinction'); note(bool([x for x in w() if 'ctions' in x]),'secours : menu d Android',w()); sh('input keyevent BACK'); time.sleep(1); touche('volumeup'); time.sleep(1); photo('secours-volume'); trace('secours-2'); note('HALK' not in ' '.join(w()),'secours : plus rien de HALK a l ecran',w()); sh('halk-interface normal',70); time.sleep(20); note('Taskbar' not in w() and 'Barre HALK' in w(),'retour a HALK : plus rien de l accueil d origine',w())
menu(); note(halk()[-1:]==['OUVRE extinction'],'retour a HALK : son menu revient',halk()[-2:]); open('rapport/logcat.txt','w').write(sh('logcat -d'))
def attend():
    for _ in range(60):
        time.sleep(4); sp.run(['adb','connect','127.0.0.1:5555'],capture_output=True)
        if sh('getprop sys.boot_completed',8).strip()=='1': return True
menu()
n=sh('settings get global boot_count').strip(); clic(X['redemarrer'],292); time.sleep(12); b=attend(); vivant(); time.sleep(25); m=sh('settings get global boot_count').strip(); note(b and m!=n,'Redemarrer',n+' puis '+m); photo('redemarre')
# vraies veilles, apres le redemarrage : Android retient le mode de veille de sa premiere demande, et l'essai l'avait coupee au debut
menu(); tape('right'); tape('right'); time.sleep(.3); photo('clavier'); tape('ret'); dort('Veille au clavier'); sh('input keyevent WAKEUP'); time.sleep(3); sh('wm dismiss-keyguard'); time.sleep(3)
menu(); clic(X['veille'],292); dort('Veille au clic'); sh('input keyevent WAKEUP'); time.sleep(3); sh('wm dismiss-keyguard'); time.sleep(3)
vivant()
menu(); photo('extinction-apres-redemarrage'); clic(X['eteindre'],292); fin=time.time()
while time.time()-fin<90 and os.path.exists('/proc/'+open('pid').read().strip()): time.sleep(1); 
P
sleep 1; kill -0 $P 2>/dev/null && note 'ECHEC Eteindre : la machine tourne encore' || note 'BON   Eteindre : la machine est arretee'; cat rapport/resume.md; kill $P 2>/dev/null; true
# ordre des habillages
# etape 2
# sans attente
# construction 53189855087
# 2 janvier
# retour
# texte
