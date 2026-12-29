#!/bin/bash
# Mise au point : compile le coeur corrige d'Android dans une image d'essai
set -uo pipefail; cd "$(dirname "$0")/../../.."; mkdir -p rapport img hote; sudo chmod 666 /dev/kvm
bash scripts/image-essai.sh > rapport/image.txt 2>&1 || { echo ECHEC image; tail -40 rapport/image.txt; exit 1; }
cp services-origine.jar hote/; cp scripts/coeur-invite.sh hote/coeur.sh; echo 'sleep 10; sh /mnt/halktest/coeur.sh; sync; sleep 2; echo o > /proc/sysrq-trigger' > hote/essai.sh; bash scripts/disque-essai.sh hote img/hote.img 1500M; qemu-img create -q -f qcow2 -b $PWD/HALK.img -F raw img/prepa.qcow2
timeout 600 qemu-system-x86_64 -accel kvm -cpu Nehalem -smp 4 -m 3072 -display none -vga virtio -serial file:rapport/serie.txt -nic none -smbios type=1,product=HALK-ESSAI-PREPARATION -drive file=img/prepa.qcow2,format=qcow2,if=none,id=h,cache=unsafe -device ide-hd,drive=h -drive file=img/hote.img,format=raw,if=virtio,cache=unsafe
mkdir -p t; sudo mount -o loop img/hote.img t; sudo cp t/sortie.txt rapport/sortie.txt; sudo ls -la t > rapport/fichiers.txt; sudo chmod a+r rapport/*; sudo umount t; tail -80 rapport/sortie.txt
