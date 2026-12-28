#!/system/bin/sh
# Mise en veille. Securite : une marque est posee quand l'ecran s'eteint et retiree quand il se rallume.
# Si elle est encore la au demarrage, l'ordinateur ne s'est pas reveille ; apres deux fois de suite, la veille est coupee.
D=/data/halk; M=$D/veille-en-cours; N=$D/veille-echecs; A=$D/alarme; R=/sys/class/rtc/rtc0; mkdir -p $D
# programme l'horloge de l'ordinateur 20 s avant le prochain reveil choisi par l'utilisateur (0 : aucun)
horloge() {
  t=$(cat $A 2>/dev/null || echo 0); n=$(date +%s); echo 0 > $R/wakealarm
  [ "$t" -gt "$n" ] 2>/dev/null || return
  echo enabled > $R/device/power/wakeup; w=$((t-20)); [ $w -le $((n+3)) ] && w=$((n+4)); echo "+$((w-n))" > $R/wakealarm
}
case $1 in
  demarrage)
    grep -q halk.veille=oui /proc/cmdline && rm -f $M $N
    n=$(cat $N 2>/dev/null || echo 0)
    if [ -e $M ]; then n=$((n+1)); echo $n > $N; rm $M; fi
    c=; [ "$n" -ge 2 ] && c="$n reveils manques de suite"
    grep -q halk.veille=non /proc/cmdline && c="coupee pour un essai"
    [ -e $D/veille-coupee ] && c="coupee a la main"
    # le clavier peut reveiller l'ordinateur ; affichage de secours : veille legere, car la carte graphique doit rester alimentee
    for k in /sys/bus/serio/devices/serio0/power/wakeup; do [ -e $k ] && echo enabled > $k; done
    if [ -n "$c" ]; then setprop sleep.state none; elif grep -q -w nomodeset /proc/cmdline; then setprop sleep.state freeze; fi
    setprop halk.veille "${c:-active}"; log -t halk "veille : ${c:-active} ($(getprop sleep.state) $(cat /sys/power/mem_sleep))";;
  eteint) if [ "$(getprop halk.veille)" = active ]; then horloge; touch $M; sync $M; log -t halk "marque posee"; fi
    # programmes installes par l'utilisateur : Android les optimise maintenant, si l'ordinateur est sur secteur et reste eveille une minute
    [ "$(cat /sys/class/power_supply/A*/online 2>/dev/null | head -1)" = 0 ] || { sleep 60; [ "$(getprop debug.tracing.screen_state)" = 1 ] && nice -n 19 cmd package bg-dexopt-job; };;
  allume) if [ -e $M ]; then rm $M; log -t halk "marque retiree"; [ -e $N ] && rm $N; fi;;
  arret) [ -e $M ] && rm $M; sync;;
  alarmes) # utilisateur "system" : Android note le prochain reveil dans ce fichier de reglages
    $0 lire; exec inotifyd $0 /data/system/users/0:wy;;
  lire|w|y) case "$3" in ""|settings_system.xml) ;; *) exit 0;; esac
    # heure en millisecondes, trop grande pour les calculs du shell : on retire les trois derniers chiffres
    t=$(dumpsys alarm | sed -n '/Next alarm clock information/,/^$/s/.*user:0 .*time:\([0-9]*\)[0-9][0-9][0-9]\([^0-9].*\)*$/\1/p' | head -1)
    [ "${t:-0}" = "$(getprop halk.alarme)" ] || setprop halk.alarme "${t:-0}";;
  alarme) t=$(getprop halk.alarme); [ "$t" = "$(cat $A 2>/dev/null)" ] && exit 0
    echo $t > $A; horloge; log -t halk "prochain reveil : $t, horloge : $(cat $R/wakealarm)";;
esac
exit 0
