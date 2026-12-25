#!/bin/bash
# Ajoute les micrologiciels que nos pilotes demandent et qui manquent dans l'image (paquets linux-firmware et wireless-regdb)
set -euo pipefail; cd "$(dirname "$0")/.."; A=$PWD/arbre/system; F=$A/lib/firmware
mkdir -p fw; (cd fw; apt-get download wireless-regdb >/dev/null 2>&1; dpkg-deb -x wireless-regdb*.deb regdb
git clone -q --depth 1 https://git.kernel.org/pub/scm/linux/kernel/git/firmware/linux-firmware.git src || git clone -q --depth 1 https://gitlab.com/kernel-firmware/linux-firmware.git src)
S=$PWD/fw/x; mkdir -p "$S"; cp -r fw/src/. "$S/"; rm -rf "$S/.git"; find fw/regdb -name 'regulatory.db*' -exec cp -L {} "$S/" \; ; ls "$S" | wc -l
# noms de remplacement declares par le projet (Link: ancien -> nouveau)
grep -E '^Link: ' "$S/WHENCE" | sed -E 's/^Link: //; s/\\ / /g' | while IFS= read -r l; do n=${l%% -> *}; c=${l##* -> }; [ -e "$S/$n" ] || { mkdir -p "$(dirname "$S/$n")"; ln -s "$c" "$S/$n"; }; done
echo "deja presents : $(sudo find "$F" "$A/vendor/firmware" -type f 2>/dev/null | wc -l || true)"; sudo mkdir -p "$F"
sudo find "$A/lib/modules" -name '*.ko' | while read -r m; do modinfo -F firmware "$m" 2>/dev/null || true; done | sort -u > fw/demandes; printf 'regulatory.db\nregulatory.db.p7s\n' >> fw/demandes
n=0; k=0; : > "$PWD/rapport/firmware_absent.txt"
while read -r f; do
  if compgen -G "$F/$f*" >/dev/null || sudo test -e "$A/vendor/firmware/$f"; then continue; fi
  t=0; while read -r s; do [ -e "$s" ] || continue; r=${s#$S/}; d=$F/${r%.zst}; sudo mkdir -p "$(dirname "$d")"; t=1
    case $s in *.zst) zstd -dcq "$s" | sudo tee "$d" >/dev/null;; *) [ -d "$s" ] || sudo cp -L "$s" "$d";; esac; done < <(compgen -G "$S/$f*" || true)
  if [ $t = 1 ]; then n=$((n+1)); else k=$((k+1)); echo "$f" >> rapport/firmware_absent.txt; fi
done < fw/demandes
# bilan par pilote Wi-Fi : au moins un micrologiciel present ?
for m in $(sudo find "$A/lib/modules" -path '*net/wireless*' -name '*.ko'); do q=$(modinfo -F firmware "$m" 2>/dev/null | wc -l); [ "$q" -gt 0 ] || continue; v=0; for f in $(modinfo -F firmware "$m"); do compgen -G "$F/$f*" >/dev/null && v=$((v+1)) || true; done; echo "wifi $(basename "$m" .ko) : $v sur $q"; done
sudo chmod -R u=rwX,go=rX "$F"; echo "ajoutes : $n, introuvables : $k"; sudo du -sm "$F"
rm -rf fw
