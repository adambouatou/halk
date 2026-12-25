#!/bin/bash
# disque-essai.sh <dossier> <image> <taille> : disque ext4 HALKTEST contenant essai.sh
set -e; rm -f "$2"; truncate -s "$3" "$2"; mkfs.ext4 -q -L HALKTEST -d "$1" "$2"
