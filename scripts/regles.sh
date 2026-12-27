#!/bin/bash
# SELinux : ajoute les regles de HALK a celles d'Android, les compile (avec les interdictions "neverallow" d'Android) et prepare les etiquettes de l'image
set -euo pipefail; cd "$(dirname "$0")/.."; A=${1:-arbre}; R=$PWD/rapport; mkdir -p "$R"
which secilc >/dev/null || sudo apt-get install -y -q secilc >/dev/null
E=$A/system/etc/selinux; X=$A/system/system_ext/etc/selinux; V=$A/system/vendor/etc/selinux
H=$(mktemp); grep -v '^;MISE' scripts/selinux/halk.cil > $H; [ -f scripts/essai-droits ] && sed -n 's/^;MISE-AU-POINT //p' scripts/selinux/halk.cil >> $H
if ! sudo grep -q 'Regles SELinux propres a HALK' $X/system_ext_sepolicy.cil; then sudo tee -a $X/system_ext_sepolicy.cil < $H >/dev/null; sudo tee -a $X/system_ext_file_contexts < scripts/selinux/halk_file_contexts >/dev/null; sudo tee -a $X/system_ext_property_contexts < scripts/selinux/halk_property_contexts  >/dev/null
  # donnees de la pile reseau : BlissOS la signe avec une autre cle que celle prevue par Android
  echo 'user=network_stack domain=network_stack type=radio_data_file' | sudo tee -a $X/system_ext_seapp_contexts >/dev/null; fi
# droit apparu dans les noyaux recents : sans lui, le chargement des micrologiciels (Wi-Fi...) serait refuse
sudo grep -q '^(class system (.*firmware_load' $E/plat_sepolicy.cil || sudo sed -i -E '/^\(class system \(/s/ ?\)\)$/ firmware_load))/' $E/plat_sepolicy.cil; sudo grep '^(class system ' $E/plat_sepolicy.cil
# reglages choisis par la detection du materiel (init.sh) : Android les reserve a init
for n in ro.hardware.egl ro.hardware.vulkan ro.hardware.gralloc ro.hardware.audio.primary ro.hardware.hwcomposer ro.hardware.sensors ro.config.low_ram ro.opengles.version ro.radio.noril ro.hw_timeout_multiplier external_storage.sdcardfs.enabled ro.sf.lcd_density ro.arch service.adb.tcp.port; do sudo sed -i -E "s/^($(echo $n | sed 's/\./\\./g')[[:space:]]+u:object_r:)[a-z_]+:s0/\1halk_prop:s0/" $E/plat_property_contexts; done; sudo grep -c halk_prop $E/plat_property_contexts
sudo sed -i -E 's/^(\*[[:space:]]+u:object_r:)default_android_service:s0/\1halk_service:s0/' $E/plat_service_contexts; sudo grep '^\*' $E/plat_service_contexts
S=$(sudo cat $V/plat_sepolicy_vers.txt); T=$(mktemp -d)
sudo secilc -m -M true -G -c 30 -o $T/p -f /dev/null $E/plat_sepolicy.cil $E/mapping/$S.cil $X/system_ext_sepolicy.cil $V/plat_pub_versioned.cil $V/vendor_sepolicy.cil 2>&1 | tail -${LIGNES:-60}
sudo test -s $T/p; sudo install -o 0 -g 0 -m 644 $T/p $V/precompiled_sepolicy; sudo ls -la $V/precompiled_sepolicy
{ sudo cat $E/plat_file_contexts; echo; sudo cat $X/system_ext_file_contexts; echo; sudo cat $V/vendor_file_contexts; } > etiquettes.fc; echo "REGLES SELINUX COMPILEES"
