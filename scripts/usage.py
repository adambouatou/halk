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
open(R+'-pilotes.txt','w').write(sh('su 0 sh -c "lsmod; echo; cat /proc/asound/cards; ls /dev/snd; echo; cat /proc/sys/kernel/modprobe; cat /sys/bus/hdaudio/devices/*/modalias; echo; dmesg | grep -iE \'snd|hda|ac97|e1000|module\'"'))
dit('Carte son : '+sh('cat /proc/asound/cards').strip().replace('\n',' / '))
dit('Reseau : '+sh('ping -c 1 -W 3 10.0.2.2 | grep -E "bytes from|loss"').strip().replace('\n',' / '))
dit('Reseau valide par Android : '+str('VALIDATED' in sh('dumpsys connectivity | grep -m3 NetworkAgentInfo')))
sh('settings put secure immersive_mode_confirmations confirmed; input keyevent WAKEUP; wm dismiss-keyguard; input keyevent HOME'); time.sleep(5); photo('00-accueil')
# clavier : vraies touches envoyees par la machine virtuelle
sh('am start -W -a android.settings.SETTINGS'); time.sleep(5); sh('am start -W -a android.settings.APP_SEARCH_SETTINGS'); time.sleep(6)
mon(*['sendkey '+c for c in 'wifi'],d=.4); time.sleep(4); photo('01-clavier')
sh('uiautomator dump /sdcard/u.xml',60); dit('Clavier : '+('texte recu' if re.search(r'text="[^"]*wifi',sh('cat /sdcard/u.xml'),re.I) else 'texte NON trouve'))
sh('input keyevent HOME')
# navigateur
sh('am start -W -a android.intent.action.VIEW -d http://example.com'); time.sleep(20); photo('02-internet')
sh('uiautomator dump /sdcard/u.xml',60); dit('Page web : '+('affichee' if 'Example Domain' in sh('cat /sdcard/u.xml') else 'NON trouvee dans l ecran'))
sh('input keyevent HOME'); time.sleep(3)
# toutes les applications
dit('\n| Application | Ouverture | Plantage | Memoire disponible |\n|---|---|---|---|')
l=sh('cmd package query-activities --brief -a android.intent.action.MAIN -c android.intent.category.LAUNCHER')
for i,a in enumerate(sorted(set(re.findall(r'^\s*([\w.]+/[\w.$]+)\s*$',l,re.M)))):
    sh('logcat -b crash -c'); t=sh(f"am start -W -n '{a}'",60); time.sleep(7); p=a.split('/')[0]
    m=re.search(r'TotalTime: (\d+)',t); c=sh('logcat -b crash -d')
    pl='OUI' if re.search(r'Process: |>>> ',c) else 'non'
    if pl=='OUI': open(R+'-plantages.txt','a').write(f'##### {a}\n{c[:5000]}\n')
    dit(f"| {p} | {m[1]+' ms' if m else 'ECHEC'} | {pl} | {mem()} Mo |"); photo(f'1{i:02d}-{p}'); sh('input keyevent HOME'); sh(f'am force-stop {p}' if 'launcher' not in p else 'true'); time.sleep(1)
# cout de l'affichage : defilement identique, travail total des processeurs
sh('am start -W -a android.settings.SETTINGS'); time.sleep(8); sh('dumpsys gfxinfo com.android.settings reset')
a=cpu(); t=time.time()
for i in range(10): sh('input swipe 600 600 600 150 300; input swipe 600 150 600 600 300')
d=cpu()-a; e=time.time()-t; g=sh('dumpsys gfxinfo com.android.settings')
dit(f"\nDefilement : {d/100:.1f} s de processeur en {e:.1f} s ; "+' ; '.join(re.findall(r'(?:Total frames rendered|Janky frames|50th percentile|90th percentile): [^\n]*',g)[:4]))
open(R+'-gfx.txt','w').write(g[:20000]+sh('dumpsys SurfaceFlinger | head -150')+sh('getprop | grep -iE "egl|hwui|gralloc|hwcomposer|render"'))
# son
sh('input keyevent HOME'); sh('settings put system volume_music_speaker 15; cmd media_session volume --stream 3 --set 15; cmd media_session volume --stream 2 --set 7')
s=sh('find /system/media/audio /system/product/media/audio /product/media/audio -name "*.ogg" 2>/dev/null').split(); r=[x for x in s if 'ringtone' in x] or s
if r:
    sh(f'cp {r[0]} /sdcard/Music/essai.ogg; am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d file:///sdcard/Music/essai.ogg')
    open(R+'-son.txt','w').write(sh('ls /system/bin | grep -iE "tiny|stagefright|alsa"')+sh('stagefright -a -o /sdcard/Music/essai.ogg 2>&1 | tail -5',60)+sh('su 0 dumpsys media.audio_flinger | head -120'))
    sh("am start -W -a android.intent.action.VIEW -t audio/ogg -d file:///sdcard/Music/essai.ogg"); time.sleep(12); photo('90-son')
dit('Fin')
