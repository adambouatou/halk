# Essai d'usage : pilotes, reseau, clavier, applications, son, cout de l'affichage
import subprocess as sp, socket, sys, time, re, os
n=sys.argv[1]; R='rapport/'+n; o=open(R+'-usage.md','w')
def dit(t): print(t,flush=True); o.write(t+'\n'); o.flush()
def sh(c,t=40):
    try: return sp.run(['adb','-s','127.0.0.1:5555','shell',c],capture_output=True,text=True,timeout=t,errors='replace').stdout.replace('\r','')
    except sp.TimeoutExpired: return 'DELAI DEPASSE'
def mon(*l,d=.15):
    s=socket.socket(socket.AF_UNIX); s.connect('mon'); time.sleep(.2)
    for c in l: s.sendall((c+'\n').encode()); time.sleep(d)
    time.sleep(.3); s.close()
def photo(x):
    mon(f'screendump p.ppm',d=2); sp.run(['convert','p.ppm','-resize','800x',f'{R}-{x}.jpg'])
def mem(): m=re.search(r'MemAvailable:\s+(\d+)',sh('cat /proc/meminfo')); return int(m[1])//1024 if m else -1
def cpu():
    v=[int(x) for x in sh('head -1 /proc/stat').split()[1:9]]; return sum(v)-v[3]-v[4]
sh('mkdir -p /sdcard/Music')
open(R+'-pilotes.txt','w').write(sh('cat /data/local/tmp/pilotes.txt'))
dit('Carte son : '+sh('cat /proc/asound/cards').strip().replace('\n',' / '))
dit('Reseau : '+sh('ping -c 1 -W 3 10.0.2.2 | grep -E "bytes from|loss"').strip().replace('\n',' / '))
dit('Reseau valide par Android : '+str('VALIDATED' in sh('dumpsys connectivity | grep -m3 NetworkAgentInfo')))
sh('settings put secure immersive_mode_confirmations confirmed; input keyevent WAKEUP; wm dismiss-keyguard; input keyevent HOME'); time.sleep(5); photo('00-accueil')
def attend(motif,essais=6):
    for _ in range(essais):
        sh('uiautomator dump /sdcard/u.xml',60)
        if re.search(motif,sh('cat /sdcard/u.xml'),re.I): return True
        time.sleep(5)
    return False
# clavier : vraies touches envoyees par la machine virtuelle
sh('am start -W -a android.settings.SETTINGS'); attend('Network'); sh('am start -W -a android.settings.APP_SEARCH_SETTINGS'); time.sleep(12)
mon(*['sendkey '+c for c in 'wifi'],d=.4); dit('Clavier : '+('texte recu' if attend(r'text="[^"]*wifi') else 'texte NON trouve')); photo('01-clavier')
sh('input keyevent HOME')
# navigateur
sh('am start -W -a android.intent.action.VIEW -d http://example.com'); dit('Page web : '+('affichee' if attend('Example Domain',10) else 'NON trouvee')); photo('02-internet')
sh('input keyevent HOME'); time.sleep(3)
# toutes les applications
sp.run('adb -s 127.0.0.1:5555 root; sleep 6; adb connect 127.0.0.1:5555; sleep 2',shell=True)
# applications gelees par Android apres 10 min : on raccourcit ce delai, puis on change de reseau (Android previent alors toutes les applications)
s0=sh('pidof system_server').strip(); sh('device_config put activity_manager_native_boot freeze_debounce_timeout 3000; settings put global cached_apps_freezer disabled; sleep 2; settings put global cached_apps_freezer enabled')
for a in ('com.android.calculator2/.Calculator','com.android.deskclock/.DeskClock','com.android.settings/.Settings'): sh('am start -W -n '+a); time.sleep(3)
sh('input keyevent HOME'); time.sleep(25); g=sh('grep -l 1 /sys/fs/cgroup/uid_*/pid_*/cgroup.freeze 2>/dev/null | wc -l; dumpsys activity processes | grep -c "isFrozen=true"').split()
c=sp.Popen(['adb','-s','127.0.0.1:5555','shell','setsid sh -c "sleep 2; ip link set eth0 down; sleep 4; ip link set eth0 up" > /dev/null 2>&1 < /dev/null &'],stdout=sp.DEVNULL,stderr=sp.DEVNULL); time.sleep(22); c.kill(); sp.run('timeout 20 adb disconnect 127.0.0.1:5555; timeout 20 adb connect 127.0.0.1:5555',shell=True)
s1=sh('pidof system_server').strip(); m=sh('logcat -d | grep -c "BAD COMMAND"').strip()
dit(f'Applications gelees : {" / ".join(g)}, commandes inconnues {m}, Android '+('stable : BON' if s0==s1!='' and m=='0' else 'REDEMARRE : ECHEC'))
for v in '56': sh('S=; su 0 true 2>/dev/null && S="su 0"; $S rm -rf /data/halk/firmware',20); dit(f'Broadcom b43, micrologiciel {v} : '+sh(f'S=; su 0 true 2>/dev/null && S="su 0"; $S halk-b43 essai {v} 2>&1 | tail -1',200).strip().replace('\n',' / '))
dit('\n| Application | Ouverture | Plantage | Memoire disponible |\n|---|---|---|---|')
l=sh('cmd package query-activities --brief -a android.intent.action.MAIN -c android.intent.category.LAUNCHER')
for i,a in enumerate(sorted(set(re.findall(r'^\s*([\w.]+/[\w.$]+)\s*$',l,re.M)))):
    sh('logcat -b crash -c'); t=sh(f"am start -W -n '{a}'",60); time.sleep(7); p=a.split('/')[0]
    m=re.search(r'TotalTime: (\d+)',t); c=sh('logcat -b crash -d')
    pl='OUI' if re.search(r'Process: |>>> ',c) else 'non'
    if pl=='OUI': open(R+'-plantages.txt','a').write(f'##### {a}\n{c[:5000]}\n')
    devant=p in sh('dumpsys activity activities | grep -m1 -E "topResumedActivity|mResumedActivity"')
    dit(f"| {p} | {m[1]+' ms' if m else 'ouverte, duree non mesuree' if devant else 'ECHEC'} | {pl} | {mem()} Mo |"); photo(f'1{i:02d}-{p}'); sh('input keyevent HOME'); sh(f'am force-stop {p}' if 'launcher' not in p else 'true'); time.sleep(1)
# cout de l'affichage : defilement identique, travail des processeurs par processus
def procs():
    r={}
    for l in sh('cat /proc/[0-9]*/stat 2>/dev/null').splitlines():
        m=re.match(r'(\d+) \((.*)\) \S (.*)',l)
        if m: f=m[3].split(); r[m[1]]=(m[2],int(f[10])+int(f[11]))
    return r
def defile(nom):
    sh('am force-stop com.android.settings; am start -W -a android.settings.SETTINGS'); time.sleep(8); sh('dumpsys gfxinfo com.android.settings reset')
    p=procs(); a=cpu(); t=time.time()
    for i in range(10): sh('input swipe 500 500 500 150 300; input swipe 500 150 500 500 300')
    d=cpu()-a; e=time.time()-t; q=procs(); g=sh('dumpsys gfxinfo com.android.settings')
    l=sorted(((v[1]-p.get(k,(0,0))[1],v[0]) for k,v in q.items()),reverse=True)[:5]
    f=re.search(r'Total frames rendered: (\d+)',g); f=int(f[1]) if f else 0
    dit(f"| {nom} | {d/100:.1f} s | {f} | {d*10/max(f,1):.1f} ms | "+', '.join(f'{b} {a/100:.1f}' for a,b in l)+' |'); return g
dit('\n| Affichage (defilement) | Processeur | Images | Par image | Detail |\n|---|---|---|---|---|')
g=defile('reglage actuel'); sh('wm size 1024x600'); time.sleep(3); defile('1024x600'); sh('wm size reset')
sh('settings put global window_animation_scale 0; settings put global transition_animation_scale 0; settings put global animator_duration_scale 0'); time.sleep(2); defile('sans animations')
open(R+'-gfx.txt','w').write(g[:20000]+sh('dumpsys SurfaceFlinger | head -150')+sh('getprop | grep -iE "egl|hwui|gralloc|hwcomposer|render"'))
# son : une notification, puis un morceau dans le lecteur
sh('input keyevent HOME; cmd media_session volume --stream 3 --set 15; cmd media_session volume --stream 2 --set 7; cmd media_session volume --stream 5 --set 7')
sh("cmd notification post -t Essai halk 'son de notification'"); time.sleep(5)
r=sh('find /system/media/audio /system/product/media/audio -name "*.ogg" 2>/dev/null').split(); r=[x for x in r if 'ringtone' in x] or r
if r:
    sh(f"cp {r[0]} /sdcard/Music/essai.ogg; content call --uri content://media/ --method scan_volume --arg external_primary"); time.sleep(4)
    i=re.search(r'_id=(\d+)',sh('content query --uri content://media/external/audio/media --projection _id:_data'))
    if i: sh(f"am start -W -a android.intent.action.VIEW -t audio/ogg -d content://media/external/audio/media/{i[1]} -p com.android.music"); time.sleep(15); photo('90-son')
    else: dit('Morceau NON repertorie')
open(R+'-son.txt','w').write(sh('ls -la /data/vendor /data/halk; ps -A -o PID,ETIME,ARGS | grep -E "alsa|materiel"; alsa_amixer -c 0; head -60 /data/vendor/asound.state; strings /system/bin/alsa_ctl | grep -E "^/"')+sh('dumpsys audio | head -120')+sh('cat /proc/asound/card0/pcm0p/sub0/status /proc/asound/card0/pcm0p/sub0/hw_params'))
dit('Dossiers des applications : '+('refuses' if 'set project id' in sh('logcat -d | grep -m1 "Failed to set project id"') else 'corrects'))
dit('Taches mal classees : '+sh('logcat -d | grep -c "AddTidToCgroup failed"').strip())
dit('Fin')
