#!/system/bin/sh
# zram : 75 % de la memoire, lz4 (cahier des charges, annexe A.4)
m=$(grep MemTotal /proc/meminfo | tr -dc 0-9)
# petites lectures : les pages lues d'avance chassaient les pages utiles
for q in /sys/block/[hmnsv]*/queue/read_ahead_kb; do echo 32 > $q; done
grep -q halk.zram=0 /proc/cmdline && exit 0
grep -q zram /proc/swaps && exit 0
echo lz4 > /sys/block/zram0/comp_algorithm
echo $((m * 3 / 4))K > /sys/block/zram0/disksize
z=/dev/block/zram0; [ -e $z ] || z=/dev/zram0
mkswap $z && swapon $z
# la memoire compressee est bien plus rapide qu une cle USB : on compresse avant de relire des fichiers
echo 100 > /proc/sys/vm/swappiness
# parcours des tables de pages coupe : sur un Atom, il coutait plus de temps qu il n en gagnait
echo 1 > /sys/kernel/mm/lru_gen/enabled
echo 0 > /proc/sys/vm/compaction_proactiveness
echo 16384 > /proc/sys/vm/min_free_kbytes
echo 100 > /proc/sys/vm/watermark_scale_factor
echo 0 > /proc/sys/vm/page-cluster
