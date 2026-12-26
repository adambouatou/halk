# Essai de veille : cycles complets S3, reveil par la machine virtuelle, mesure du retour de l'ecran
import subprocess as sp, socket, sys, time, re
n,tours=sys.argv[1],int(sys.argv[2]); R='rapport/'+n; o=open(R+'-veille.md','w')
def dit(t): print(t,flush=True); o.write(t+'\n'); o.flush()
def sh(c,t=25):
    try: return sp.run(['adb','-s','127.0.0.1:5555','shell',c],capture_output=True,text=True,timeout=t,errors='replace').stdout.replace('\r','')
    except sp.TimeoutExpired: return ''
def mon(c,d=.3):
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
def stats(): return sh('for f in success fail failed_freeze failed_prepare failed_suspend failed_suspend_noirq failed_resume last_failed_dev last_failed_step; do echo "$f=$(cat /sys/power/suspend_stats/$f)"; done').split('\n')
sp.run('adb -s 127.0.0.1:5555 root; sleep 6; adb connect 127.0.0.1:5555; sleep 2',shell=True)
sh('settings put system screen_off_timeout 600000; svc wifi disable')
dit('Etat : '+sh('getprop halk.veille; cat /sys/power/state /sys/power/mem_sleep; getprop debug.tracing.screen_state').strip().replace('\n',' / '))
sh('echo halk > /sys/power/wake_unlock'); dit('Verrous : '+sh('cat /sys/power/wake_lock').strip())
sh('am start -W -a android.settings.SETTINGS'); time.sleep(5); photo('avant'); duree=[]; dort=[]; rate=0
for i in range(tours):
    t=time.time(); sp.Popen(['adb','-s','127.0.0.1:5555','shell','input keyevent SLEEP'],stdout=sp.DEVNULL,stderr=sp.DEVNULL)
    ok=False
    while time.time()-t<40:
        if 'suspended' in mon('info status',.2): ok=True; break
        time.sleep(.5)
    if not ok:
        rate+=1; dit(f'cycle {i+1} : pas de veille'); 
        if rate<=2: dit(sh('cat /sys/power/wake_lock; dumpsys power | grep -E "Wake Locks|WAKE_LOCK|mWakefulness=" ; dmesg | grep -E "PM:|suspend" | tail -8'))
        sh('input keyevent WAKEUP'); time.sleep(2)
        if rate>=5: break
        continue
    dort.append(time.time()-t); time.sleep(2)
    if i==0: dit('Marque de securite posee avant la veille (voir plus bas)')
    t=time.time(); mon('system_wakeup',.1); rev=False
    while time.time()-t<60:
        if 'Awake' in sh('dumpsys power | grep -m1 mWakefulness=',8): rev=True; break
        time.sleep(.2)
    if not rev: rate+=1; dit(f'cycle {i+1} : pas de reveil de l ecran, '+sh('dumpsys power | grep -m1 mWakefulness=').strip()); sh('input keyevent WAKEUP')
    else: duree.append(time.time()-t)
    time.sleep(1.5)
lum=photo('apres'); time.sleep(3)
dit('Veilles reussies : %d sur %d, echecs %d'%(len(duree),tours,rate))
if duree: d=sorted(duree); dit('Endormissement : %.1f s en moyenne ; reveil jusqu a l ecran : %.1f s en moyenne, %.1f s au pire'%(sum(dort)/len(dort),sum(d)/len(d),d[-1]))
dit('Noyau : '+' '.join(x for x in stats() if x)); dit(f'Ecran apres : contraste {lum}')
dit('Reseau apres : '+sh('ping -c 2 -W 3 10.0.2.2 | grep loss').strip()); dit('Son : '+sh('cat /proc/asound/cards').strip().replace('\n',' / '))
dit('Ecriture sur le disque : '+sh('echo essai > /data/halk/x && sync && cat /data/halk/x; dmesg | grep -ciE "I/O error|EXT4-fs error|reset .*speed USB"').strip().replace('\n',' / '))
dit('Alertes %s, plantages %s'%(sh('logcat -d | grep -c "ANR in"').strip(),sh('logcat -d | grep -cE "Fatal signal|FATAL EXC"').strip()))
dit('Marque restante : '+(sh('ls /data/halk').strip().replace('\n',' ')))
open(R+'-dmesg.txt','w').write(sh('dmesg',60)); open(R+'-logcat.txt','w').write(sh('logcat -d',90))
dit('VEILLE : '+('BON' if rate==0 and len(duree)==tours and lum>=15 else 'ECHEC'))
