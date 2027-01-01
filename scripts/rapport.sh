#!/system/bin/sh
# Ecrit un compte rendu materiel sur la partition HALKBOOT de la cle (dossier rapport).
# Sans mot de passe, sans nom de reseau, sans adresse MAC.
# passe apres tout le reste : ne doit pas ralentir l'utilisateur
renice -n 19 -p $$ >/dev/null; ionice -c 3 -p $$
faire(){
  p=$(blkid /dev/block/[hmnsv]* | grep 'LABEL="HALKBOOT"' | cut -d: -f1 | head -1); [ -n "$p" ] || return
  mkdir -p /mnt/halkboot; mount -t vfat "$p" /mnt/halkboot 2>/dev/null || return
  mkdir -p /mnt/halkboot/rapport
  {
    echo "HALK $(getprop ro.halk.version) - $1 - $(cat /proc/uptime)"; uname -a; cat /proc/cmdline
    echo "machine : $(cat /sys/class/dmi/id/sys_vendor) $(cat /sys/class/dmi/id/product_name) / $(cat /sys/class/dmi/id/board_name) / BIOS $(cat /sys/class/dmi/id/bios_version)"
    grep -m4 -E "model name|flags|bugs" /proc/cpuinfo; head -5 /proc/meminfo; cat /proc/loadavg /proc/pressure/cpu /proc/pressure/memory
    echo "Android demarre : $(getprop sys.boot_completed) ; SSE4 : $(cat /sys/module/halk_sse4/parameters/count) ; exceptions : $(cat /sys/module/halk_sse4/parameters/exceptions)"
    echo "== duree du demarrage"; echo "accueil pret : ${pret:-pas encore} s apres le noyau"; logcat -d -b events -v uptime -s boot_progress_start:I boot_progress_system_run:I boot_progress_pms_ready:I boot_progress_ams_ready:I boot_progress_enable_screen:I wm_boot_animation_done:I 2>/dev/null | sed 's/^ *//' | cut -d' ' -f1,7- | grep -a boot
    grep -E "^(pgmajfault|pswpout|workingset_refault_file|pgpgin) " /proc/vmstat | tr '\n' ' '; echo
    echo "== peripheriques PCI (classe, identifiant, pilote)"
    for d in /sys/bus/pci/devices/*; do echo "${d##*/} $(cat $d/class) $(cat $d/vendor) $(cat $d/device) $(basename $(readlink $d/driver) 2>/dev/null)"; done
    echo "== peripheriques USB"; for d in /sys/bus/usb/devices/*/idVendor; do x=${d%/idVendor}; echo "$(cat $x/idVendor):$(cat $x/idProduct) $(cat $x/product)"; done
    echo "== cartes"; cat /proc/asound/cards; ls /sys/class/net /sys/class/drm /sys/class/power_supply /sys/class/backlight; cat /sys/power/mem_sleep
    echo "== clavier et souris"; grep -E "^(I|N|H|B: (EV|KEY|REL|ABS))" /proc/bus/input/devices | cut -c1-160
    echo "veille : $(getprop halk.veille), echecs notes $(cat /data/halk/veille-echecs 2>/dev/null || echo 0)"; for f in success fail last_failed_dev last_failed_step; do echo "$f $(cat /sys/power/suspend_stats/$f)"; done
    echo "Wi-Fi : $(for i in /sys/class/net/wl*; do echo "$i $(basename $(readlink $i/device/driver))"; done)"
    echo "== modules"; lsmod | cut -d' ' -f1 | tr '\n' ' '
    echo; echo "== noyau"; dmesg | tail -n 1500
    echo "== alertes et etapes"; logcat -d | grep -aE "ANR in|Reason: exec|WATCHDOG KILLING|Boot is finished|SystemUIService: Init|lowmemorykiller: Kill|JNI_CreateJavaVM failed" | tail -n 60
    echo "alertes : $(logcat -d | grep -acE 'ANR in|WATCHDOG KILLING')"; ps -A -o TIME,NAME | sort -r | head -n 15
    echo "== affichage et interface"; dumpsys SurfaceFlinger | grep "halk-hwc :"; logcat -d -s HALK:I | tail -n 40 | grep -E "PRET|OUVRE|FERME|ECHEC|SECOURS"; dumpsys meminfo org.halk.shell | grep "TOTAL PSS"
    echo "== plantages"; logcat -b crash -d | tail -n 200; logcat -d -s halk-affichage:V | tail -n 20
  } 2>&1 | sed -E 's/([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}/xx:xx:xx:xx:xx:xx/g; s/(SSID|ssid)[= ][^ ]*/\1=masque/g' > "/mnt/halkboot/rapport/$1.txt"
  sync; umount /mnt/halkboot
}
sleep 60; [ "$(getprop sys.boot_completed)" = 1 ] && pret='moins de 70'; faire 1-demarrage
i=0; while [ "$(getprop sys.boot_completed)" != 1 ] && [ $i -lt 300 ]; do sleep 2; i=$((i+1)); done; pret=${pret:-$(cut -d. -f1 /proc/uptime)}
sleep 120; faire 2-android
# apres un quart d'heure d'utilisation : fluidite reellement obtenue sur cet ecran
sleep 900; faire 3-utilisation
