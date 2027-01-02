#!/bin/bash
# Souris dans le vrai VirtualBox : integree (absolue) et ordinaire (relative)
set -uo pipefail; cd "$(dirname "$0")/../../.."; mkdir -p rapport; R=$PWD/rapport
note(){ echo "$*" | tee -a "$R/resume.md"; }
RUN=53320693293; note "Image de l'execution $RUN"
sudo df -h / | tail -1; sudo rm -rf /usr/share/dotnet /opt/ghc /usr/local/share/boost
gh run download 53338949678 -n originaux -D originaux || { note "ECHEC : programmes d'origine"; exit 0; }; gh run download "$RUN" -n HALK-cle-USB -D tele && mv tele/HALK.img . || { note "ECHEC : telechargement de l'image"; exit 0; }
bash scripts/image-essai.sh > "$R/image.txt" 2>&1 || { note 'ECHEC image'; tail -40 "$R/image.txt"; exit 1; }; sudo apt-get update -q >/dev/null; sudo apt-get install -y -q qemu-utils >/dev/null; mkdir -p vb; qemu-img convert -O vdi HALK.img vb/HALK.vdi; rm -f HALK.img
curl -fsSL https://www.virtualbox.org/download/oracle_vbox_2016.asc | sudo gpg --dearmor -o /usr/share/keyrings/vb.gpg
FP=B9F8D658297AF3EFC18D5CDFA2F683C52980AECF; ok(){ gpg --show-keys --with-colons /usr/share/keyrings/vb.gpg 2>/dev/null | grep -q "^fpr.*:$FP:"; }
ok || { sudo rm -f /usr/share/keyrings/vb.gpg; curl -fsSL --retry 5 "https://keyserver.ubuntu.com/pks/lookup?op=get&options=mr&search=0x$FP" | sudo gpg --dearmor -o /usr/share/keyrings/vb.gpg; sudo chmod a+r /usr/share/keyrings/vb.gpg; }
ok || { note "SERVEUR SANS VIRTUALBOX (cle)"; exit 0; }
echo "deb [arch=amd64 signed-by=/usr/share/keyrings/vb.gpg] https://download.virtualbox.org/virtualbox/debian noble contrib" | sudo tee /etc/apt/sources.list.d/vb.list
for k in 1 2 3 4 5 6; do sudo apt-get update -q 2>&1 | tee -a "$R/installation0.txt" | tail -2; apt-cache search '^virtualbox-7' | grep -q . && break; sleep 30; done; P=$(apt-cache search '^virtualbox-7' | sort -V | tail -1 | cut -d' ' -f1); note "Paquet : $P, noyau $(uname -r)"
sudo apt-get install -y -q "linux-headers-$(uname -r)" gcc make perl adb imagemagick "$P" > "$R/installation.txt" 2>&1
sudo /sbin/vboxconfig >> "$R/installation.txt" 2>&1; sudo cp /var/log/vbox-setup.log "$R/" 2>/dev/null; sudo chmod a+r "$R"/*
sudo rmmod kvm_intel kvm_amd kvm 2>/dev/null; lsmod | grep -E "vbox|kvm" | tee -a "$R/installation.txt"; command -v VBoxManage >/dev/null || { note "SERVEUR SANS VIRTUALBOX ($(uname -r))"; exit 0; }; note "VirtualBox $(VBoxManage --version 2>&1 | tail -1)"
V=halk; VBoxManage internalcommands sethduuid vb/HALK.vdi >/dev/null; VBoxManage createvm --name $V --ostype Linux_64 --register --default >/dev/null
VBoxManage modifyvm $V --memory 1536 --cpus 2 --vram 64 --nic1 nat --natpf1 "adb,tcp,127.0.0.1,5555,,5555" --audio-driver null ${SOURISVB:+--mouse $SOURISVB}
VBoxManage storageattach $V --storagectl SATA --port 0 --device 0 --type hdd --medium vb/HALK.vdi; VBoxManage setextradata $V "VBoxInternal/Devices/pcbios/0/Config/DmiSystemProduct" "${PRODUIT}"
VBoxManage showvminfo $V > "$R/reglages.txt"; VBoxManage startvm $V --type headless | tee "$R/lancement.txt"
for i in $(seq 40); do sleep 12; timeout 5 adb connect 127.0.0.1:5555 >/dev/null 2>&1; [ "$(timeout 8 adb -s 127.0.0.1:5555 shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; done; note "demarre : tour $i"; sleep 45
export VBOX_INSTALL_PATH=/usr/lib/virtualbox VBOX_PROGRAM_PATH=/usr/lib/virtualbox VBOX_SDK_PATH=/usr/lib/virtualbox/sdk; export PYTHONPATH=/usr/lib/virtualbox/sdk/installer/python:/usr/lib/virtualbox/sdk/installer:/usr/lib/virtualbox/sdk/bindings/xpcom/python:/usr/lib/virtualbox; ls -R /usr/lib/virtualbox/sdk | head -40 > "$R/sdk.txt"
timeout 900 python3 - <<'P' 2>&1 | tee "$R/journal.txt"
import subprocess as sp,time,re
def sh(c,t=40):
    try: return sp.run(['adb','-s','127.0.0.1:5555','shell',c],capture_output=True,text=True,timeout=t,errors='replace').stdout
    except Exception as e: return str(e)
def note(l): print(l,flush=True); open('rapport/resume.md','a').write(l+'\n')
open('rapport/peripheriques.txt','w').write(sh('getevent -pl; dumpsys input; lsmod; dmesg | grep -iE "vbox|input|mouse"')); print(sh('dumpsys input | grep -E "Device [0-9-]+:|Classes"'))
def photo(n): sp.run(['VBoxManage','controlvm','halk','screenshotpng',f'rapport/{n}.png'],capture_output=True); return f'rapport/{n}.png'
def diff(a,b): return sp.run(f'convert {a} {b} -compose difference -composite -threshold 2% -trim -format "%wx%h%O %[fx:mean]" info:',shell=True,capture_output=True,text=True).stdout
import vboxapi; g=vboxapi.VirtualBoxManager(None,None); v=g.getVirtualBox(); m=v.findMachine('halk'); s=g.getSessionObject(v); m.lockMachine(s,g.constants.LockType_Shared); c=s.console.mouse
note(f'absolue acceptee : {c.absoluteSupported}, relative : {c.relativeSupported}')
def r(dx,dy,b=0): c.putMouseEvent(dx,dy,0,0,b)
for _ in range(40): r(-60,-60); time.sleep(.02)
time.sleep(1); a=photo('rel-0')
for _ in range(75): r(4,4); time.sleep(.015)
time.sleep(1); b=photo('rel-1'); note('relatif : '+diff(a,b))
if c.absoluteSupported:
    c.putMouseEventAbsolute(200,200,0,0,0); time.sleep(1); a=photo('abs-0'); c.putMouseEventAbsolute(600,300,0,0,0); time.sleep(1); b=photo('abs-1'); note('absolu : '+diff(a,b))
    for k in range(20): c.putMouseEventAbsolute(600-k*20,300+k*10,0,0,0); time.sleep(.03)
    time.sleep(1); note('absolu suite : '+diff(b,photo('abs-2')))
w=sh('wm size'); m2=re.search(r'(\d+)x(\d+)',w); X,Y=map(int,m2.groups()); note(w.strip())
x,y=36,Y-34
if c.absoluteSupported: c.putMouseEventAbsolute(x,y,0,0,0); time.sleep(.3); c.putMouseEventAbsolute(x,y,0,0,1); time.sleep(.08); c.putMouseEventAbsolute(x,y,0,0,0)
time.sleep(2); photo('clic-menu'); c.putMouseEventAbsolute(700,300,0,0,0); time.sleep(1); photo('apres'); note('clic : '+' '.join(re.findall(r'(?:OUVRE|FERME) \w+',sh('logcat -d -s HALK:*'))[-2:])); # fenetres a la souris : deplacer, agrandir au double-clic, tirer les bords, choisir du texte, molette, clic droit
refus=[0]
def etat(): return sp.run("VBoxManage showvminfo halk --machinereadable | grep -E '^VMState|^GuestAdd|^GuestMem'; cp \"$HOME/VirtualBox VMs/halk/Logs/VBox.log\" rapport/VBox.log; tail -25 rapport/VBox.log",shell=True,capture_output=True,text=True).stdout
def relie():
    global c,s,m,v
    try: s.unlockMachine()
    except Exception: pass
    s=g.getSessionObject(v); m=v.findMachine('halk'); m.lockMachine(s,g.constants.LockType_Shared); c=s.console.mouse
def va(x,y,b=0):
    for k in range(6):
        try: c.putMouseEventAbsolute(int(x),int(y),0,0,b); return
        except Exception as x0:
            refus[0]+=1
            if refus[0]<4: note(f'refus {x0} en {int(x)},{int(y)} boutons {b}'); open('rapport/refus.txt','a').write(etat()+sh('dmesg | tail -40; uptime',15))
            time.sleep(.5)
            try: relie()
            except Exception as x1: note(f'session perdue {x1}')
def glisse(a,b,t=.8,n=40):
    va(*a); time.sleep(.25); va(*a,1); time.sleep(.12)
    for k in range(1,n+1): va(a[0]+(b[0]-a[0])*k/n,a[1]+(b[1]-a[1])*k/n,1); time.sleep(t/n)
    time.sleep(.25); va(*b,0); time.sleep(1.2)
def cadre(p):
    w=re.search(r'\n  Window #\d+ Window\{\w+ u0 '+re.escape(p)+r'/.*?(?=\n  Window #|\Z)',sh('dumpsys window windows'),re.S); k=w and re.search(r'mBounds=Rect\((-?\d+), (-?\d+) - (-?\d+), (-?\d+)\)',w[0]); return tuple(int(z) for z in k.groups()) if k else None
if c.absoluteSupported:
    sh('input keyevent ESCAPE; input keyevent HOME'); S='com.android.settings'; sh('am start -W -a android.settings.SETTINGS'); time.sleep(6); f=cadre(S); note(f'parametres ouverts : {f}'); photo('f-0')
    if f and f[2]-f[0]>=X-2:
        va(f[0]+300,f[1]+17); [ (va(f[0]+300,f[1]+17,1),time.sleep(.05),va(f[0]+300,f[1]+17,0),time.sleep(.08)) for _ in '12']; time.sleep(2); f=cadre(S); note(f'double-clic sur la barre : {f}')
        if f and f[2]-f[0]>=X-2: glisse((f[0]+300,f[1]+17),(f[0]+360,f[1]+170)); f=cadre(S); note(f'tiree depuis le plein ecran : {f}')
    photo('f-1'); g=f
    if f: glisse((f[0]+200,f[1]+17),(f[0]+280,f[1]+77)); f=cadre(S); note(('BON   ' if f and g and f!=g and f[2]-f[0]==g[2]-g[0] else 'ECHEC ')+f'deplacer : {g} -> {f}'); photo('f-2')
    if f:
        g=f; glisse((f[2]+3,f[3]+3),(f[2]-120,f[3]-60)); f=cadre(S); note(('BON   ' if f and f[2]-f[0]<g[2]-g[0] else 'ECHEC ')+f'coin bas droit : {g} -> {f}'); photo('f-3')
        g=f; glisse((f[0]-3,(f[1]+f[3])//2),(f[0]+60,(f[1]+f[3])//2)); f=cadre(S); note(('BON   ' if f and f[0]>g[0] else 'ECHEC ')+f'bord gauche : {g} -> {f}'); photo('f-4')
    for _ in range(5):
        try: c.putMouseEventAbsolute(f[0]+200,f[1]+250,1,0,0) if f else None
        except Exception as x0: note(f'molette refusee {x0}')
        time.sleep(.2)
    note(f'refus : {refus[0]}')
    time.sleep(1); photo('f-5-molette')
etat(); open('rapport/fenetres.txt','w').write(sh('dumpsys window windows')); open('rapport/logcat.txt','w').write(sh('logcat -d'))
P
VBoxManage controlvm $V poweroff; cp "$HOME/VirtualBox VMs/$V/Logs/VBox.log" "$R/"; sudo chmod -R a+r "$R"; exit 0
# base 1er janvier
# construction 53320693293
# 2
