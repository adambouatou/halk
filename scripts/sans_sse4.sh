#!/bin/bash
# Remplace SSE4 et POPCNT dans les programmes d'Android (voir sans_sse4.py). La bibliotheque de chiffrement n'est pas touchee : elle verifie elle-meme son contenu, et choisit deja son code selon le processeur.
set -euo pipefail; cd "$(dirname "$0")/.."; A=${1:-arbre}; R=$PWD/rapport; mkdir -p $R; sudo pip install -q --break-system-packages iced-x86==1.22.0 pyelftools==0.33 2>&1 | tail -1
python3 scripts/essai_sse4/essai.py "$(mktemp -d)" > $R/sse4-essai.txt 2>&1 || { tail -30 $R/sse4-essai.txt; exit 1; }; tail -1 $R/sse4-essai.txt
sudo find $A/system -type f \( -name '*.so' -o -path '*/bin/*' \) ! -name 'libcrypto*' ! -path '*arm*' ! -name 'libclang_rt*' -size +7k -print0 | sudo xargs -0 -n 12 -P "$(nproc)" python3 scripts/sans_sse4.py > $R/sse4-remplacees.txt; grep -v '^TOTAL\|^laissees' $R/sse4-remplacees.txt | sort -rn > $R/sse4-bilan.txt; sed -n 1,12p $R/sse4-bilan.txt; sed -n '/^LAISSE TEL/p' $R/sse4-remplacees.txt | sed -n 1,8p
awk '/^TOTAL/{f+=$2; i+=$4; l+=$7; k+=$11} END{print "SANS SSE4 :", f, "fichiers,", i, "instructions remplacees,", l, "laissees au noyau,", k, "Ko"}' $R/sse4-remplacees.txt
