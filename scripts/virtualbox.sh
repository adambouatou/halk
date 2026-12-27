#!/bin/bash
# Essai de l'image livree dans le vrai VirtualBox
set -uo pipefail; cd "$(dirname "$0")/.."; mkdir -p rapport; R=$PWD/rapport
note(){ echo "$*" | tee -a "$R/resume.md"; }
RUN=${RUN:-$(gh run list -w halk.yml -b main -s success -L 1 --json databaseId -q '.[0].databaseId')}; note "Image de l'execution $RUN"
sudo df -h / | tail -1; sudo rm -rf /usr/share/dotnet /opt/ghc /usr/local/share/boost
gh run download "$RUN" -n HALK-VirtualBox -D vb || { note "ECHEC : telechargement de l'image"; exit 0; }
curl -fsSL https://www.virtualbox.org/download/oracle_vbox_2016.asc | sudo gpg --dearmor -o /usr/share/keyrings/vb.gpg
FP=B9F8D658297AF3EFC18D5CDFA2F683C52980AECF; ok(){ gpg --show-keys --with-colons /usr/share/keyrings/vb.gpg 2>/dev/null | grep -q "^fpr.*:$FP:"; }
ok || { sudo rm -f /usr/share/keyrings/vb.gpg; curl -fsSL --retry 5 "https://keyserver.ubuntu.com/pks/lookup?op=get&options=mr&search=0x$FP" | sudo gpg --dearmor -o /usr/share/keyrings/vb.gpg; sudo chmod a+r /usr/share/keyrings/vb.gpg; }
ok || { note "SERVEUR SANS VIRTUALBOX (cle)"; exit 0; }
echo "deb [arch=amd64 signed-by=/usr/share/keyrings/vb.gpg] https://download.virtualbox.org/virtualbox/debian noble contrib" | sudo tee /etc/apt/sources.list.d/vb.list
for k in 1 2 3 4 5 6; do sudo apt-get update -q 2>&1 | tee -a "$R/installation0.txt" | tail -2; apt-cache search '^virtualbox-7' | grep -q . && break; sleep 30; done; P=$(apt-cache search '^virtualbox-7' | sort -V | tail -1 | cut -d' ' -f1); note "Paquet : $P, noyau $(uname -r)"
sudo apt-get install -y -q "linux-headers-$(uname -r)" gcc make perl adb imagemagick "$P" > "$R/installation.txt" 2>&1
sudo /sbin/vboxconfig >> "$R/installation.txt" 2>&1; sudo cp /var/log/vbox-setup.log "$R/" 2>/dev/null; sudo chmod a+r "$R"/*
sudo rmmod kvm_intel kvm_amd kvm 2>/dev/null; lsmod | grep -E "vbox|kvm" | tee -a "$R/installation.txt"; command -v VBoxManage >/dev/null || { note "SERVEUR SANS VIRTUALBOX ($(uname -r))"; exit 0; }; note "VirtualBox $(VBoxManage --version 2>&1 | tail -1)"
lum(){ convert "$1" -colorspace Gray -format '%[fx:int(1000*standard_deviation)]' info: 2>/dev/null || echo 0; }
essai(){ # nom memoire produit
  local n=$1 V=halk-$1 s; cp vb/HALK.vdi $n.vdi; VBoxManage internalcommands sethduuid $n.vdi >/dev/null
  VBoxManage createvm --name $V --ostype Linux26_64 --register --default >/dev/null
  VBoxManage modifyvm $V --memory $2 --cpus 2 --vram 64 --nic1 nat --natpf1 "adb,tcp,127.0.0.1,5555,,5555" --audio-driver null --audio-enabled on --audio-out on
  VBoxManage storageattach $V --storagectl SATA --port 0 --device 0 --type hdd --medium $n.vdi
  [ -n "$3" ] && VBoxManage setextradata $V "VBoxInternal/Devices/pcbios/0/Config/DmiSystemProduct" "$3"
  VBoxManage showvminfo $V > "$R/$n-reglages.txt"; s=$(date +%s)
  VBoxManage startvm $V --type headless > "$R/$n-lancement.txt" 2>&1 || { note "| $n | ne demarre pas : $(tail -1 "$R/$n-lancement.txt") |"; return; }
  local ok=non i=0 p; while [ $(( $(date +%s)-s )) -lt 300 ]; do sleep 15; i=$((i+1)); VBoxManage controlvm $V screenshotpng "$R/$n-$(printf %02d $i).png" 2>/dev/null; adb connect 127.0.0.1:5555 >/dev/null 2>&1
    [ "$(timeout 8 adb -s 127.0.0.1:5555 shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && { ok=oui; break; }; [ -z "$3" ] && [ $i -ge 19 ] && break; done
  note "| $n | $2 Mo | adb : $ok | $(( $(date +%s)-s )) s |"
  if [ $ok = oui ]; then timeout 40 adb -s 127.0.0.1:5555 shell "cat /proc/uptime; head -1 /proc/stat; ps -A -o TIME,NAME | sort -r | head -40; ps -AT -o TIME,NAME,CMD | sort -r | head -40; dumpsys SurfaceFlinger | grep -iE \"refresh|frames|missed|total\" | head -20" > "$R/$n-cpu.txt" 2>&1; adb -s 127.0.0.1:5555 logcat -b all -d > "$R/$n-debut.txt" 2>&1; sleep 30; A="timeout 40 adb -s 127.0.0.1:5555 shell"
    { $A uname -a; $A cat /proc/meminfo; $A cat /proc/asound/cards; $A ping -c 2 -W 3 10.0.2.2; $A cat /data/local/tmp/pilotes.txt; $A dumpsys SurfaceFlinger; } > "$R/$n-android.txt" 2>&1
    $A "input keyevent WAKEUP; am start -W -a android.settings.SETTINGS"; sleep 10; $A am start -W -a android.settings.APP_SEARCH_SETTINGS; sleep 12; VBoxManage controlvm $V keyboardputstring wifi; sleep 8; VBoxManage controlvm $V screenshotpng "$R/$n-clavier.png"
    $A "am start -W -a android.intent.action.VIEW -d http://example.com"; sleep 25; VBoxManage controlvm $V screenshotpng "$R/$n-internet.png"; $A logcat -d > "$R/$n-logcat.txt" 2>&1
    case $3 in *VEILLE*) ALARMES=3 VBOX=$V timeout 2300 python3 scripts/veille.py $n 10 leger; cat "$R/$n-veille.md" >> "$R/resume.md";; esac
  else VBoxManage controlvm $V keyboardputscancode 1c 9c; sleep 5; fi
  VBoxManage controlvm $V screenshotpng "$R/$n-fin.png"; p=$(lum "$R/$n-fin.png"); note "$n : contraste de l'ecran $p"
  VBoxManage controlvm $V poweroff >/dev/null 2>&1; sleep 4; cp "$HOME/VirtualBox VMs/$V/Logs/VBox.log" "$R/$n-VBox.log"; sudo modprobe nbd max_part=8; sudo qemu-nbd -r -f vdi -c /dev/nbd0 $n.vdi; sleep 3; mkdir -p t; sudo mount -o ro /dev/nbd0p1 t && { for r in t/rapport/*.txt; do sudo cp "$r" "$R/$n-cle-$(basename "$r")"; done; sudo umount t; }; sudo qemu-nbd -d /dev/nbd0 >/dev/null; sudo chmod -R a+r "$R"; note "$n : retard de l'horloge de VirtualBox : $(grep -oE 'VirtualSync/GivenUp +[0-9]+' "$R/$n-VBox.log" | tr -s ' ' | cut -d' ' -f2 | sed 's/.\{9\}$//' ) s"; rm -f $n.vdi; }
note "| Essai | Memoire | Resultat | Duree |"
froid(){ sync; echo 3 | sudo tee /proc/sys/vm/drop_caches >/dev/null; }
sudo apt-get install -y -q qemu-utils >/dev/null 2>&1; lscpu | grep Model
froid(){ sync; echo 3 | sudo tee /proc/sys/vm/drop_caches >/dev/null; }
froid; essai tel-quel-1go 1024 ""
essai secours-adb 1024 "HALK-ESSAI-SECOURS"
essai avec-adb-1go 1024 "VirtualBox HALK-ESSAI"
essai veille-1go 1024 "HALK-ESSAI-VEILLE-SECOURS"
for n in tel-quel-1go secours-adb avec-adb-1go; do note "$n : $(grep -h '^alertes :' "$R/$n-cle-2-android.txt" 2>/dev/null || echo 'compte rendu absent')"; done
exit 0
