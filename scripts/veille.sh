#!/system/bin/sh
# Mise en veille. Securite : une marque est posee quand l'ecran s'eteint et retiree quand il se rallume.
# Si elle est encore la au demarrage, l'ordinateur ne s'est pas reveille ; apres deux fois de suite, la veille est coupee.
D=/data/halk; M=$D/veille-en-cours; N=$D/veille-echecs; mkdir -p $D
case $1 in
  demarrage)
    grep -q halk.veille=oui /proc/cmdline && rm -f $M $N
    n=$(cat $N 2>/dev/null || echo 0)
    if [ -e $M ]; then n=$((n+1)); echo $n > $N; rm $M; fi
    c=; grep -q -w nomodeset /proc/cmdline && c="affichage de secours"; [ "$n" -ge 2 ] && c="$n reveils manques de suite"
    grep -q halk.veille=non /proc/cmdline && c="coupee pour un essai"
    [ -e $D/veille-coupee ] && c="coupee a la main"
    if [ -n "$c" ]; then setprop sleep.state none; fi
    setprop halk.veille "${c:-active}"; log -t halk "veille : ${c:-active} ($(cat /sys/power/mem_sleep))";;
  eteint) [ "$(getprop halk.veille)" = active ] && { touch $M; sync $M; log -t halk "marque posee"; };;
  allume) if [ -e $M ]; then rm $M; log -t halk "marque retiree"; [ -e $N ] && rm $N; fi;;
  arret) [ -e $M ] && rm $M; sync;;
esac
exit 0
