# Essai de veille : cycles complets S3, reveil par la machine virtuelle, mesure du retour de l'ecran
import subprocess as sp, socket, sys, time, re, os
VB=os.environ.get('VBOX') # nom de la machine VirtualBox, sinon QEMU
n,tours=sys.argv[1],int(sys.argv[2]); leger=len(sys.argv)>3 and sys.argv[3]=='leger'; R='rapport/'+n; o=open(R+'-veille.md','w')
T0=time.time()
def dit(t): t=f'{t} [{time.time()-T0:.0f} s]'; print(t,flush=True); o.write(t+'\n'); o.flush()
garde={}
def sh(c,t=25):
    try: return sp.run(['adb','-s','127.0.0.1:5555','shell',c],capture_output=True,text=True,timeout=t,errors='replace').stdout.replace('\r','')
    except sp.TimeoutExpired:
        if c!='echo vivant' and not garde.get('x') and (leger or 'suspended' in mon('info status')): # endormie entre deux mesures : on la reveille et on recommence une fois
            garde['x']=1; reveille(); time.sleep(8); y=sh(c,t); garde['x']=0; return y
        return ''
def mon(c,d=.3):
    if VB:
        q={'sendkey shift':['keyboardputscancode','2a','aa'],'system_powerdown':['acpipowerbutton'],'screendump v.ppm':['screenshotpng','v.png']}.get(c)
        if q: sp.run(['VBoxManage','controlvm',VB,*q],stdout=sp.DEVNULL,stderr=sp.DEVNULL); time.sleep(d)
        if 'v.png' in (q or ''): sp.run(['convert','v.png','v.ppm'])
        return ''
    s=socket.socket(socket.AF_UNIX); s.connect('mon'); s.settimeout(1); time.sleep(.1); s.sendall((c+'\n').encode()); time.sleep(d); r=b''
    try:
        while True:
            x=s.recv(4096)
            if not x: break
            r+=x
            if r.count(b'(qemu)')>=2: break
    except OSError: pass
    s.close(); return r.decode(errors='replace')
def photo(x):
    mon(f'screendump v.ppm',2); sp.run(['convert','v.ppm','-resize','800x',f'{R}-{x}.jpg'])
    try: return int(float(sp.run(['convert','v.ppm','-colorspace','Gray','-format','%[fx:int(1000*standard_deviation)]','info:'],capture_output=True,text=True).stdout or 0))
    except ValueError: return 0
def dort(): # veille legere : la machine virtuelle ne le signale pas, on regarde si elle repond encore
    if not leger: return 'suspended' in mon('info status',.2)
    return sh('echo vivant',4).strip()!='vivant'
def reveille(i=0): mon('system_wakeup' if not leger else 'system_powerdown' if i%2 else 'sendkey shift',.1)
def stats(): return sh('for f in success fail failed_freeze failed_prepare failed_suspend failed_suspend_noirq failed_resume last_failed_dev last_failed_step; do echo "$f=$(cat /sys/power/suspend_stats/$f)"; done').split('\n')
sp.run('timeout 30 adb -s 127.0.0.1:5555 root; sleep 6; timeout 20 adb connect 127.0.0.1:5555; sleep 2',shell=True)
sh('settings put system screen_off_timeout 1800000; svc wifi disable')
dit('Reglage : '+sh('getprop sleep.state; cat /sys/module/alarmtimer/parameters/halk_program_rtc').strip().replace('\n',' / ')); dit('Etat : '+sh('getprop halk.veille; cat /sys/power/state /sys/power/mem_sleep; getprop debug.tracing.screen_state').strip().replace('\n',' / '))
sh('echo halk > /sys/power/wake_unlock'); dit('Verrous : '+sh('cat /sys/power/wake_lock').strip())
sh('am start -W -a android.settings.SETTINGS'); time.sleep(5); photo('avant'); duree=[]; endormi=[]; rate=0
for i in range(tours):
    t=time.time(); sp.Popen(['adb','-s','127.0.0.1:5555','shell','input keyevent SLEEP'],stdout=sp.DEVNULL,stderr=sp.DEVNULL)
    ok=False
    while time.time()-t<(40 if '-debug' not in n else 260):
        if leger: time.sleep(4)
        if dort(): ok=True; break
        time.sleep(.5)
    if not ok:
        rate+=1; dit(f'cycle {i+1} : pas de veille'); 
        if rate<=2: dit(sh('cat /sys/power/wake_lock; dumpsys power | grep -E "Wake Locks|WAKE_LOCK|mWakefulness=" ; dmesg | grep -E "PM:|suspend" | tail -8'))
        sh('input keyevent WAKEUP'); time.sleep(2)
        if rate>=5: break
        continue
    endormi.append(time.time()-t); time.sleep(2)
    if i==0: pass
    t=time.time(); reveille(i); rev=False
    while time.time()-t<60:
        if 'Awake' in sh('dumpsys power | grep -m1 mWakefulness=',8): rev=True; break
        time.sleep(.2)
    if not rev and not sh('echo vivant').strip():
        rate+=1; dit(f'cycle {i+1} : la machine ne repond plus apres le reveil ; '+' '.join(mon('info status').split())[-60:]); dit('contraste %d'%photo('mort')); mon('sendkey alt-sysrq-w',2); mon('sendkey alt-sysrq-t',3); dit('VEILLE : ECHEC'); sys.exit()
    if not rev: rate+=1; dit(f'cycle {i+1} : pas de reveil de l ecran, '+sh('dumpsys power | grep -m1 mWakefulness=').strip()); sh('input keyevent WAKEUP')
    else: duree.append(time.time()-t)
    time.sleep(1.5)
lum=photo('apres'); time.sleep(3)
dit('Veilles reussies : %d sur %d, echecs %d'%(len(duree),tours,rate))
if duree: d=sorted(duree); dit('Endormissement : %.1f s en moyenne ; reveil jusqu a l ecran : %.1f s en moyenne, %.1f s au pire'%(sum(endormi)/len(endormi),sum(d)/len(d),d[-1]))
dit('Noyau : '+' '.join(x for x in stats() if x)); dit(f'Ecran apres : contraste {lum}')
dit('Reseau apres : '+sh('ping -c 2 -W 3 10.0.2.2 | grep loss').strip()); dit('Son : '+sh('cat /proc/asound/cards').strip().replace('\n',' / '))
dit('Ecriture sur le disque : '+sh('echo essai > /data/halk/x && sync && cat /data/halk/x; dmesg | grep -ciE "I/O error|EXT4-fs error|reset .*speed USB"').strip().replace('\n',' / '))
dit('Alertes %s, plantages %s'%(sh('logcat -d | grep -c "ANR in"').strip(),sh('logcat -d | grep -cE "Fatal signal|FATAL EXC"').strip()))
k=sh('dmesg',60); a=[float(x) for x in re.findall(r'\[\s*([\d.]+)\] ACPI: PM: Low-level resume complete',k)]; b=[float(x) for x in re.findall(r'\[\s*([\d.]+)\] PM: suspend exit',k)]
c=[min(y-x for y in b if y>x) for x in a if any(y>x for y in b)]
if c: dit('Reveil du noyau, mesure interne : %.2f s en moyenne, %.2f s au pire'%(sum(c)/len(c),max(c)))
bon=True
def verifie(nom,ok):
    global bon
    bon&=bool(ok); dit(nom+' : '+('BON' if ok else 'ECHEC'))
etat=lambda: sh('dumpsys power | grep -m1 mWakefulness=').strip().split('=')[-1]
l=sh('logcat -d -s halk',60); p1,p2=l.count('marque posee'),l.count('marque retiree'); verifie(f'Marque de securite : posee {p1} fois, retiree {p2} fois',p1>=min(len(duree),10) and abs(p1-p2)<=1)
j='{"id":1,"command":"register","name":"Capot essai","vid":1,"pid":1,"bus":"usb","configuration":[{"type":100,"data":[5]},{"type":109,"data":[0]}]}{"id":1,"command":"delay","duration":4000}{"id":1,"command":"inject","events":[5,0,1,0,0,0]}{"id":1,"command":"delay","duration":9000}{"id":1,"command":"inject","events":[5,0,0,0,0,0]}{"id":1,"command":"delay","duration":9000}'
open('capot.json','w').write(j); sp.run(['adb','-s','127.0.0.1:5555','push','capot.json','/data/local/tmp/capot.json'],stdout=sp.DEVNULL,timeout=30)
q=sp.Popen(['adb','-s','127.0.0.1:5555','shell','uinput /data/local/tmp/capot.json'],stdout=open(R+'-uinput.txt','w'),stderr=sp.STDOUT); time.sleep(1); e0=etat(); t=time.time(); f=False
while time.time()-t<30 and not f: time.sleep(4 if leger else .3); f=dort()
r=0; t=time.time(); e2=''
while time.time()-t<70 and q.poll() is None: # capot encore ferme : la machine peut se rendormir ; on la reveille jusqu'a l'ouverture
    if dort(): reveille(r); r+=1
    time.sleep(1)
for _ in range(10):
    if dort(): reveille(1)
    time.sleep(3); e2=etat()
    if e2=='Awake': break
q.kill(); verifie(f'Capot : {e0}, ferme : veille {"oui" if f else "non"}, rouvert : {e2}',e0=='Awake' and f and e2=='Awake')
# un son en cours au moment de la veille, puis un autre apres le reveil (bloquait le pilote AC97)
if leger or 'son' in n:
    s0="r=$(find /system/media/audio /system/product/media/audio -name '*.ogg' | grep ringtone | head -1); mkdir -p /sdcard/Music; cp $r /sdcard/Music/essai.ogg; content call --uri content://media/ --method scan_volume --arg external_primary >/dev/null; sleep 4; i=$(content query --uri content://media/external/audio/media --projection _id:_data | grep -o '_id=[0-9]*' | tail -1 | cut -d= -f2)"
    jouer='am start -W -a android.intent.action.VIEW -t audio/ogg -d content://media/external/audio/media/$i -p com.android.music >/dev/null; sleep 5; cat /proc/asound/card0/pcm0p/sub0/status | head -1'
    garde['x']=1; a=sh(s0+'; '+jouer,60).strip(); sh('date +%s; echo 0 > /sys/class/rtc/rtc0/wakealarm; echo enabled > /sys/class/rtc/rtc0/device/power/wakeup; echo +12 > /sys/class/rtc/rtc0/wakealarm; m=$(getprop sleep.state); echo ${m:-mem} > /sys/power/state; echo "son : veille ${m:-mem} code $?, horloge $(cat /sys/class/rtc/rtc0/wakealarm)" > /dev/kmsg',15); time.sleep(12)
    for _ in range(4):
        if sh('echo vivant',8).strip()=='vivant': break
        sp.run('timeout 10 adb disconnect 127.0.0.1:5555; timeout 10 adb connect 127.0.0.1:5555',shell=True,stdout=sp.DEVNULL); time.sleep(3)
    if sh('echo vivant',8).strip()!='vivant': reveille(0); time.sleep(12); dit('Son : pas de reveil par l horloge ; apres une touche : '+repr(sh('echo vivant',8))); dit(sh('dmesg | grep -E "PM:|son :|rtc|wake|ichac|intel8" | tail -12'))
    sh('input keyevent WAKEUP; input keyevent HOME; am force-stop com.android.music; sleep 5'); b=sh(s0+'; '+jouer,60).strip(); time.sleep(5); c=sh('echo vivant',10).strip(); garde['x']=0
    verifie(f'Son pendant la veille : avant "{a}", apres "{b}", machine "{c}"','RUNNING' in a and 'RUNNING' in b and c=='vivant'); sh('am force-stop com.android.music')
for tour in range(int(os.environ.get('ALARMES','1'))):
    # reveil de l'utilisateur pendant la veille : personne ne touche la machine
    sh('date > /dev/null'); H=sh('date -d @$(( ($(date +%s)/60+3)*60 )) "+%s %H %M"').split(); T=int(H[0]); sh(f'am start -a android.intent.action.SET_ALARM --ei android.intent.extra.alarm.HOUR {int(H[1])} --ei android.intent.extra.alarm.MINUTES {int(H[2])} --ez android.intent.extra.alarm.SKIP_UI true --es android.intent.extra.alarm.MESSAGE essai'); time.sleep(12)
    v=sh('cat /data/halk/alarme /sys/class/rtc/rtc0/wakealarm').split(); dit(f'Reveil demande {T}, note par HALK et horloge programmee : {v}')
    maint=int(sh('date +%s').strip() or 0); d0=time.time(); sh('input keyevent HOME'); sp.Popen(['adb','-s','127.0.0.1:5555','shell','input keyevent SLEEP'],stdout=sp.DEVNULL,stderr=sp.DEVNULL); f=False; seul=None; garde['x']=1
    while time.time()-d0<(T-maint)+60:
        time.sleep(2); z=dort()
        if z: f=True
        elif f and seul is None: seul=maint+time.time()-d0-T
    for _ in range(6): # le lien adb peut etre a refaire apres une veille profonde
        if sh('echo vivant',8).strip()=='vivant': break
        sp.run('timeout 10 adb disconnect 127.0.0.1:5555; timeout 10 adb connect 127.0.0.1:5555',shell=True,stdout=sp.DEVNULL); time.sleep(3)
    sonne=sh('dumpsys activity activities | grep -c AlarmActivity; dumpsys audio | grep -c "usage=USAGE_ALARM.*state:started\\|state:started.*USAGE_ALARM"; dumpsys notification --noredact | grep -ciE "firing|snooze"',60).split(); garde['x']=0
    photo('alarme'); verifie(f'Reveil pendant la veille : endormie {f}, reveillee seule a {seul if seul is None else round(seul)} s de l heure, sonnerie {sonne}',f and seul is not None and seul<=5 and any(q!='0' for q in sonne))
    sh('am force-stop com.android.deskclock')
sh('touch /data/halk/veille-en-cours; halk-veille demarrage'); x=sh('getprop halk.veille').strip(); sh('touch /data/halk/veille-en-cours; halk-veille demarrage'); y=sh('getprop halk.veille').strip(); verifie(f'Securite : apres 1 echec "{x}", apres 2 echecs "{y}"',x=='active' and 'manques' in y)
dit('Marque restante : '+(sh('ls /data/halk').strip().replace('\n',' ')))
open(R+'-dmesg.txt','w').write(sh('dmesg',60)); open(R+'-logcat.txt','w').write(sh('logcat -d',90))
dit('VEILLE : '+('BON' if rate==0 and len(duree)==tours and lum>=15 and bon else 'ECHEC'))
