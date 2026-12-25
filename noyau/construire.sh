#!/bin/bash
# Usage : ./construire.sh <arbre linux v6.18.71> <x86_64|i686> <dossier de sortie>
# Appliquer d abord la couche 1 : git -C <arbre linux> am couche1/*.patch couche4/*.patch
# Outils : clang et lld 18, zstd, flex, bison, libelf-dev, libssl-dev ; en x86_64 : rustc 1.91.1 avec ses sources, bindgen 0.72.1
set -eu
[ $# -eq 3 ] || { sed -n 2,4p "$0"; exit 1; }
SRC=$(realpath "$1"); V=$2; mkdir -p "$3"; OUT=$(realpath "$3"); D=$(cd "$(dirname "$0")" && pwd)/fragments
case $V in x86_64) A=x86_64; N=11;; i686) A=i386; N=9;; *) echo "variante inconnue : $V"; exit 1;; esac
export KBUILD_BUILD_TIMESTAMP=2026-12-24 KBUILD_BUILD_USER=halk KBUILD_BUILD_HOST=halk
M="make -s -C $SRC ARCH=$A LLVM=1 O=$OUT"; CCACHE=${CCACHE:-}
$M tinyconfig
F="$D/android12-base.config $D/base.config $D/android.config $D/lowmem.config $D/security.config $D/$V.config $D/drivers.config"
(cd "$OUT" && "$SRC/scripts/kconfig/merge_config.sh" -m -O . .config $F >/dev/null 2>&1)
$M olddefconfig
P=$(cat $F | grep -E '^CONFIG_' | sort -u | while read -r l; do grep -qxF -- "$l" "$OUT/.config" || echo "$l"; done)
C=$(echo "$P" | grep -c . || true)
echo "$P"; echo "$C options non retenues, $N attendues"
[ "$C" -eq "$N" ] || { echo "ECART INATTENDU : verifier la liste de l'annexe A"; exit 1; }
make -C "$SRC" ARCH=$A LLVM=1 ${CCACHE:+CC="ccache clang"} O="$OUT" -j"$(nproc)" bzImage modules
ls -l "$OUT/arch/x86/boot/bzImage"
