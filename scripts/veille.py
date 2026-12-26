# Essai de veille : cycles complets S3, reveil par la machine virtuelle, mesure du retour de l'ecran
import subprocess as sp, socket, sys, time, re
n,tours=sys.argv[1],int(sys.argv[2]); R='rapport/'+n; o=open(R+'-veille.md','w')
T0=time.time()
def dit(t): t=f'{t} [{time.time()-T0:.0f} s]'; print(t,flush=True); o.write(t+'\n'); o.flush()
garde={}
def sh(c,t=25):
    try: return sp.run(['adb','-s','127.0.0.1:5555','shell',c],capture_output=True,text=True,timeout=t,errors='replace').stdout.replace('\r','')
    except sp.TimeoutExpired:
        if 'suspended' in mon('info status') and not garde.get('x'): # endormie entre deux mesures : on la reveille et on recommence une fois
            garde['x']=1; mon('system_wakeup'); time.sleep(8); y=sh(c,t); garde['x']=0; return y
        return ''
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
sp.run('timeout 30 adb -s 127.0.0.1:5555 root; sleep 6; timeout 20 adb connect 127.0.0.1:5555; sleep 2',shell=True)
sh('settings put system screen_off_timeout 1800000; svc wifi disable')
dit('Etat : '+sh('getprop halk.veille; cat /sys/power/state /sys/power/mem_sleep; getprop debug.tracing.screen_state').strip().replace('\n',' / '))
sh('echo halk > /sys/power/wake_unlock'); dit('Verrous : '+sh('cat /sys/power/wake_lock').strip())
if tours==0:
    sh('input keyevent SLEEP'); time.sleep(45); v='suspended' in mon('info status'); e=sh('dumpsys power | grep -m1 mWakefulness=').strip(); sh('input keyevent WAKEUP'); time.sleep(3)
    dit('Veille interdite : machine '+('ENDORMIE' if v else 'restee eveillee')+f', ecran {e}'); dit('VEILLE : '+('ECHEC' if v or photo('reveil')<15 else 'BON')); sys.exit()
sh('am start -W -a android.settings.SETTINGS'); time.sleep(5); photo('avant'); duree=[]; dort=[]; rate=0
for i in range(tours):
    t=time.time(); sp.Popen(['adb','-s','127.0.0.1:5555','shell','input keyevent SLEEP'],stdout=sp.DEVNULL,stderr=sp.DEVNULL)
    ok=False
    while time.time()-t<(40 if '-debug' not in n else 260):
        if 'suspended' in mon('info status',.2): ok=True; break
        time.sleep(.5)
    if not ok:
        rate+=1; dit(f'cycle {i+1} : pas de veille'); 
        if rate<=2: dit(sh('cat /sys/power/wake_lock; dumpsys power | grep -E "Wake Locks|WAKE_LOCK|mWakefulness=" ; dmesg | grep -E "PM:|suspend" | tail -8'))
        sh('input keyevent WAKEUP'); time.sleep(2)
        if rate>=5: break
        continue
    dort.append(time.time()-t); time.sleep(2)
    if i==0: pass
    t=time.time(); mon('system_wakeup',.1); rev=False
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
if duree: d=sorted(duree); dit('Endormissement : %.1f s en moyenne ; reveil jusqu a l ecran : %.1f s en moyenne, %.1f s au pire'%(sum(dort)/len(dort),sum(d)/len(d),d[-1]))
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
while time.time()-t<30 and not f: f='suspended' in mon('info status',.2); time.sleep(.3)
r=0; t=time.time(); e2=''
while time.time()-t<70 and q.poll() is None: # capot encore ferme : la machine peut se rendormir ; on la reveille jusqu'a l'ouverture
    if 'suspended' in mon('info status',.2): mon('system_wakeup',.1); r+=1
    time.sleep(1)
for _ in range(10):
    if 'suspended' in mon('info status',.2): mon('system_wakeup',.1)
    time.sleep(3); e2=etat()
    if e2=='Awake': break
q.kill(); verifie(f'Capot : {e0}, ferme : veille {"oui" if f else "non"}, rouvert : {e2}',e0=='Awake' and f and e2=='Awake')
sh('touch /data/halk/veille-en-cours; halk-veille demarrage'); x=sh('getprop halk.veille').strip(); sh('touch /data/halk/veille-en-cours; halk-veille demarrage'); y=sh('getprop halk.veille').strip(); verifie(f'Securite : apres 1 echec "{x}", apres 2 echecs "{y}"',x=='active' and 'manques' in y)
dit('Marque restante : '+(sh('ls /data/halk').strip().replace('\n',' ')))
open(R+'-dmesg.txt','w').write(sh('dmesg',60)); open(R+'-logcat.txt','w').write(sh('logcat -d',90))
dit('VEILLE : '+('BON' if rate==0 and len(duree)==tours and lum>=15 and bon else 'ECHEC'))
