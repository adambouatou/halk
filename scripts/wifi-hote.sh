#!/bin/bash
# Prepare le dossier du disque d'essai Wi-Fi : point d'acces WPA2 sur une carte simulee (mac80211_hwsim)
set -e; W=$1; mkdir -p "$W/ap"; sudo apt-get install -y -q hostapd iw busybox-static >/dev/null
for b in hostapd iw; do f=$(command -v $b || ls /usr/sbin/$b); cp "$f" "$W/ap/"; ldd "$f" | grep -oE '/[^ ]+' | xargs -I{} cp -Ln {} "$W/ap/" ; done; cp /bin/busybox "$W/ap/"
cat > "$W/ap/hostapd.conf" <<'C'
interface=wlan1
driver=nl80211
ssid=HALK-Essai
hw_mode=g
channel=6
ieee80211n=1
wmm_enabled=1
wpa=2
wpa_key_mgmt=WPA-PSK
rsn_pairwise=CCMP
wpa_passphrase=essai-wifi-halk
C
printf 'interface wlan1\nstart 192.168.77.10\nend 192.168.77.20\noption subnet 255.255.255.0\noption router 192.168.77.1\nlease_file /mnt/halktest/ap/baux\npidfile /mnt/halktest/ap/pid\n' > "$W/ap/udhcpd.conf"; touch "$W/ap/baux"
cat > "$W/essai.sh" <<'S'
A=/mnt/halktest/ap; x(){ b=$1; shift; $A/ld-linux-x86-64.so.2 --library-path $A $A/$b "$@"; }
sleep 20; getenforce; cat /proc/mounts | grep halktest
modprobe mac80211_hwsim radios=2; echo "modprobe : $?"; sleep 3; ls /sys/class/net; ls /sys/class/ieee80211; lsmod | grep -E "80211|ccm"
P=$(ls -d /sys/class/net/wlan1/phy80211 && basename $(readlink /sys/class/net/wlan1/phy80211)); P=$(echo "$P" | tail -1); echo "carte de la box : $P"
unshare -n sleep 100000 & N=$!; sleep 1; x iw phy $P set netns $N; echo "deplacement : $?"
ns(){ nsenter -n -t $N -- "$@"; }
ns ip link set lo up; ns ip link set wlan1 up; ns ip addr add 192.168.77.1/24 dev wlan1
ns $A/ld-linux-x86-64.so.2 --library-path $A $A/hostapd -t $A/hostapd.conf > $A/hostapd.log 2>&1 &
sleep 4; ns $A/busybox udhcpd -f $A/udhcpd.conf > $A/udhcpd.log 2>&1 &
sleep 2; ns ip addr show wlan1
# sans cable, comme sur un portable : Android ne se sert du Wi-Fi que s'il en a besoin
ip link set eth0 down; sleep 3; svc wifi disable; sleep 3; svc wifi enable; sleep 12
cmd wifi status; cmd wifi start-scan; sleep 20; cmd wifi list-scan-results
cmd wifi connect-network HALK-Essai wpa2 essai-wifi-halk; sleep 25
echo "== etat"; cmd wifi status; ip addr show wlan0; x iw dev wlan0 link
echo "== ping"; ping -c 3 -W 3 -I wlan0 192.168.77.1
echo "== mauvais mot de passe refuse ?"; for i in 0 1 2; do cmd wifi forget-network $i; done; cmd wifi connect-network HALK-Essai wpa2 mauvais-mot-de-passe; sleep 25; cmd wifi status | head -4
echo "== box"; tail -30 $A/hostapd.log; cat $A/udhcpd.log; dmesg | grep -iE "wlan|80211|cfg|regul" | tail -30
echo "== pilotes et micrologiciels"; for m in $(find /system/lib/modules -path '*net/wireless*' -name '*.ko'); do for f in $(modinfo -F firmware $m 2>/dev/null); do [ -e /system/lib/firmware/$f ] || [ -e /vendor/firmware/$f ] || echo "manque $(basename $m) $f"; done; done
find /system/lib/modules -path '*net/wireless*' -name '*.ko' | wc -l; ls /system/lib/firmware/regulatory*
echo "== retour a la normale"; for i in 0 1 2 3; do cmd wifi forget-network $i; done; cmd wifi connect-network HALK-Essai wpa2 essai-wifi-halk; sleep 20; ping -c 3 -W 3 192.168.77.1; ip link set eth0 up
echo FIN
S
