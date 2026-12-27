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
sp.run('timeout 30 adb -s 127.0.0.1:5555 root; sleep 6; timeout 20 adb connect 127.0.0.1:5555; sleep 2',shell=True); garde['x']=1
sh('settings put system screen_off_timeout 1800000; mkdir -p /data/local/tmp; r=$(find /system/media/audio /system/product/media/audio -name "*.ogg" | grep ringtone | head -1); mkdir -p /sdcard/Music; cp $r /sdcard/Music/essai.ogg; content call --uri content://media/ --method scan_volume --arg external_primary >/dev/null; sleep 6; content query --uri content://media/external/audio/media --projection _id:_data | grep -o "_id=[0-9]*" | tail -1 | cut -d= -f2 > /data/local/tmp/i',60)
sh('echo 1 > /sys/power/pm_debug_messages; echo 1 > /sys/power/pm_print_times; echo 1 > /proc/sys/kernel/printk_devkmsg'); dit('fichier : '+sh('cat /data/local/tmp/i').strip())
def cycle(nom,son,d,avant=''):
    if son: sh('am start -W -a android.intent.action.VIEW -t audio/ogg -d content://media/external/audio/media/$(cat /data/local/tmp/i) -p com.android.music >/dev/null; sleep 5',30)
    e=sh('head -1 /proc/asound/card0/pcm0p/sub0/status').strip()
    sp.Popen(['adb','-s','127.0.0.1:5555','shell',f'setsid sh -c "{avant} grep -E \' (8|9|21):\' /proc/interrupts > /data/local/tmp/a; echo 0 > /sys/class/rtc/rtc0/wakealarm; echo enabled > /sys/class/rtc/rtc0/device/power/wakeup; echo +{d} > /sys/class/rtc/rtc0/wakealarm; cat /proc/driver/rtc > /data/local/tmp/r; t=\\$(date +%s); echo freeze > /sys/power/state; echo \\$? \\$((\\$(date +%s)-t)) > /data/local/tmp/b; cat /sys/power/pm_wakeup_irq >> /data/local/tmp/b; grep -E \' (8|9|21):\' /proc/interrupts >> /data/local/tmp/b" >/dev/null 2>&1 &'],stdout=sp.DEVNULL,stderr=sp.DEVNULL)
    t=time.time(); time.sleep(d+15); touche=''
    for k in range(6):
        if sh('echo vivant',8).strip()=='vivant': break
        sp.run('timeout 10 adb disconnect 127.0.0.1:5555; timeout 10 adb connect 127.0.0.1:5555',shell=True,stdout=sp.DEVNULL)
        if k==3: reveille(0); touche='TOUCHE '
    dit(f'{nom} : {e} ; {touche}'+sh('cat /data/local/tmp/b; echo avant; cat /data/local/tmp/a; grep -E "rtc_time|alrm|alarm_IRQ|HPET" /data/local/tmp/r').replace('\n',' | ')); sh('input keyevent WAKEUP; am force-stop com.android.music; rm /data/local/tmp/b'); time.sleep(5)
cycle('1 depart',False,12)
sh('input keyevent SLEEP',5); time.sleep(12); reveille(0); time.sleep(12); dit('veille ordinaire puis touche : '+etat() if False else 'veille ordinaire puis touche'); cycle('2 apres veille+touche',False,12); cycle('2 bis',False,12)
sh('input keyevent SLEEP',5); time.sleep(12); reveille(1); time.sleep(12); cycle('3 apres veille+bouton',False,12); cycle('3 bis',False,12)
reveille(1); time.sleep(5); cycle('4 apres bouton eveillee',False,12); cycle('4 bis',False,12)
j='{"id":1,"command":"register","name":"Capot essai","vid":1,"pid":1,"bus":"usb","configuration":[{"type":100,"data":[5]},{"type":109,"data":[0]}]}{"id":1,"command":"delay","duration":4000}{"id":1,"command":"inject","events":[5,0,1,0,0,0]}{"id":1,"command":"delay","duration":9000}{"id":1,"command":"inject","events":[5,0,0,0,0,0]}{"id":1,"command":"delay","duration":9000}'
open('capot.json','w').write(j); sp.run(['adb','-s','127.0.0.1:5555','push','capot.json','/data/local/tmp/capot.json'],stdout=sp.DEVNULL,timeout=30)
q=sp.Popen(['adb','-s','127.0.0.1:5555','shell','uinput /data/local/tmp/capot.json'],stdout=sp.DEVNULL,stderr=sp.DEVNULL); time.sleep(16); reveille(0); time.sleep(14); reveille(0); time.sleep(12); q.kill(); time.sleep(5)
cycle('5 apres capot',False,12); cycle('5 bis',False,12); cycle('5 ter son',True,12)
dit(sh('dmesg | grep -aE "PM: (susp|wake)|ACPI.*(wake|SCI)|resumes from|Wakeup" | tail -60',30)); dit('FIN'); sys.exit()
