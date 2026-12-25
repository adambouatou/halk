#!/bin/bash
# Compile le noyau HALK x86_64 pour les essais (couches 1 et 4)
set -euo pipefail; cd "$(dirname "$0")/.."; R=$PWD
sudo apt-get update -q; sudo apt-get install -y -q clang lld llvm flex bison bc libelf-dev libssl-dev zstd kmod ccache; export CCACHE=1 CCACHE_DIR=$R/ccache; ccache -M 2G >/dev/null
rustup toolchain install 1.91.1 --profile minimal -c rust-src; rustup default 1.91.1; cargo install -q bindgen-cli --version 0.72.1
git clone -q --depth 1 -b v6.18.71 https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git /tmp/linux
cd /tmp/linux; git config user.name halk; git config user.email halk@localhost; git am -q "$R"/noyau/couche1/*.patch "$R"/noyau/couche4/*.patch
sed -i 's/^CONFIG_DRM_VIRTIO_GPU=m/CONFIG_DRM_VIRTIO_GPU=y/' "$R/noyau/fragments/android.config"
sed -i '/^CONFIG_DRM_BOCHS=/d;/^CONFIG_VIRTIO_INPUT=/d;/^CONFIG_E1000=/d' "$R/noyau/fragments/drivers.config"; grep ^CONFIG "$R/noyau/essai-vm.config" | grep -v VIRTIO_GPU >> "$R/noyau/fragments/drivers.config"
bash "$R/noyau/construire.sh" /tmp/linux x86_64 /tmp/o
mkdir -p "$R/sortie"; cp /tmp/o/arch/x86/boot/bzImage /tmp/o/.config "$R/sortie/"; make -s -C /tmp/linux LLVM=1 O=/tmp/o INSTALL_MOD_PATH=/tmp/m modules_install
tar -C /tmp/m/lib/modules --zstd -cf "$R/sortie/modules.tar.zst" .
ccache -s | head -6; du -sh "$R/ccache"
