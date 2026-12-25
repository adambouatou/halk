#!/bin/bash
# Ajoute les micrologiciels que nos pilotes demandent et qui manquent dans l'image (paquets linux-firmware et wireless-regdb)
set -euo pipefail; cd "$(dirname "$0")/.."; A=$PWD/arbre/system; F=$A/lib/firmware
mkdir -p fw; (cd fw; apt-get download linux-firmware wireless-regdb >/dev/null 2>&1; for d in *.deb; do dpkg-deb -x "$d" x; done); S=$(ls -d fw/x/usr/lib/firmware fw/x/lib/firmware 2>/dev/null | head -1 || true); [ -n "$S" ]
echo "deja presents : $(sudo find "$F" "$A/vendor/firmware" -type f 2>/dev/null | wc -l || true)"; sudo mkdir -p "$F"
sudo find "$A/lib/modules" -name '*.ko' | while read -r m; do modinfo -F firmware "$m" 2>/dev/null || true; done | sort -u > fw/demandes; printf 'regulatory.db\nregulatory.db.p7s\n' >> fw/demandes
n=0; k=0; : > "$PWD/rapport/firmware_absent.txt"
while read -r f; do
  if compgen -G "$F/$f*" >/dev/null || sudo test -e "$A/vendor/firmware/$f"; then continue; fi
  t=0; while read -r s; do [ -e "$s" ] || continue; r=${s#$S/}; d=$F/${r%.zst}; sudo mkdir -p "$(dirname "$d")"; t=1
    case $s in *.zst) zstd -dcq "$s" | sudo tee "$d" >/dev/null;; *) [ -d "$s" ] || sudo cp -L "$s" "$d";; esac; done < <(compgen -G "$S/$f*" || true)
  if [ $t = 1 ]; then n=$((n+1)); else k=$((k+1)); echo "$f" >> rapport/firmware_absent.txt; fi
done < fw/demandes
sudo chmod -R u=rwX,go=rX "$F"; echo "ajoutes : $n, introuvables : $k"; sudo du -sm "$F"
