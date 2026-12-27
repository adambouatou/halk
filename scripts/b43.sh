#!/system/bin/sh
# Cartes Wi-Fi Broadcom (pilote b43) : leur micrologiciel ne peut pas etre livre avec HALK. Comme sous Ubuntu, il est telecharge
# sur l'ordinateur qui en a besoin, verifie par son empreinte, puis extrait. Rien n'est telecharge sans une telle carte.
# halk-b43 charge : au demarrage, si deja installe ; halk-b43 installe ; halk-b43 essai VERSION : essai sans carte
D=/data/halk/firmware; v=
for p in /sys/bus/pci/devices/*; do [ "$(cat $p/vendor 2>/dev/null)" = 0x14e4 ] || continue; r=$(cat $p/revision)
  case $(cat $p/device) in
    0x4324|0x4320) [ "$r" = 0x03 ] && v=6;;
    0x4306) [ "$r" = 0x03 ] && v=5;;
    0x4307|0x4315|0x4319|0x4321|0x4322|0x4328|0x4329|0x432b|0x432c|0x4331|0x4350|0x4353|0x4357|0x4359|0x43a9|0x43aa|0x4716|0xa8d8|0xa8db) v=6;;
    0x4311|0x4312) v=5;; 0x4318) v=5; [ "$r" = 0x02 ] || v=6;; esac; done
[ "$1" = essai ] && v=$2
[ -n "$v" ] || exit 0
charge() { [ -d $D/b43 ] || return 1; echo -n $D > /sys/module/firmware_class/parameters/path; if grep -q '^b43 ' /proc/modules; then rmmod b43; fi; modprobe b43; }
[ "$1" = charge ] && { charge; exit 0; }
[ -d $D/b43 ] && [ "$1" != essai ] && exit 0
if [ $v = 5 ]; then n=broadcom-wl-5.100.138; o=$n/linux/wl_apsta.o; s=02487e76e3eca7fe97ce2ad7dc9c5d39fac82b8d5f7786cce047f9c85e2426f5b7ea085d84c7d4aae43e0fe348d603e3229211bab601726794ef633441d37a8b
else n=broadcom-wl-6.30.163.46; o=$n.wl_apsta.o; s=0144894fbbb5e8ebab6c423d9bd0f3249be94f2f468a50b8bf721a3b17f1f6e57467c79e87abc8d136bfc92e701ed046885fead892e9a73efa5217d710311ae9; fi
T=/data/halk/b43-tmp; mkdir -p $T $D; cd $T || exit 1; i=0
while [ $i -lt 240 ]; do i=$((i+1)) # attend une connexion par cable, une heure au plus
  curl -fsSL --capath /system/etc/security/cacerts -m 300 -o a.tar.bz2 https://github.com/minios-linux/b43-firmware/releases/download/b43-firmware/$n.tar.bz2 && break
  [ "$1" = essai ] && break; sleep 15; done
if [ "$(sha512sum a.tar.bz2 2>/dev/null | cut -d' ' -f1)" = $s ]; then
  bunzip2 -c a.tar.bz2 | tar -xf - $o && halk-fwcutter -w $T $o && [ -d $T/b43 ] && { rm -rf $D/b43; mv $T/b43 $D/b43; chmod -R a+rX /data/halk; }
else echo "empreinte incorrecte ou telechargement impossible"; fi
cd /; rm -rf $T; echo "b43 : $(ls $D/b43 2>/dev/null | wc -l) fichiers installes"
[ "$1" = essai ] && exit 0
charge && { cmd wifi set-wifi-enabled disabled; sleep 2; cmd wifi set-wifi-enabled enabled; }
