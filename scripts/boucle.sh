#!/bin/bash
# Attache une image disque et attend que ses partitions existent vraiment
L=$(sudo losetup -Pf --show "$1"); for i in $(seq 50); do [ -b "${L}p3" ] && break; sudo partprobe "$L" 2>/dev/null; sudo udevadm settle -t 5 2>/dev/null; sleep .2; done
[ -b "${L}p3" ] || echo "partitions absentes : $L" >&2; echo "$L"
