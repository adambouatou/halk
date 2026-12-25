#!/bin/bash
# Compile les composants Rust d'affichage pour Android (64 bits, et gralloc en 32 bits)
set -euo pipefail; cd "$(dirname "$0")/../composants/affichage"; S=$PWD/../../sortie-composants; mkdir -p "$S/lib64" "$S/lib"
N=$(ls -d ${ANDROID_NDK_LATEST_HOME:-$ANDROID_HOME/ndk/*}/toolchains/llvm/prebuilt/linux-x86_64/bin | tail -1)
rustup target add x86_64-linux-android i686-linux-android
export CARGO_TARGET_X86_64_LINUX_ANDROID_LINKER=$N/x86_64-linux-android31-clang CARGO_TARGET_I686_LINUX_ANDROID_LINKER=$N/i686-linux-android31-clang
cargo test --release
# Atom 64 bits : pas de SSE4 ni de POPCNT (le compilateur les suppose par defaut pour Android)
export RUSTFLAGS="-C target-cpu=core2 -C target-feature=-sse4.1,-sse4.2,-popcnt"
b(){ cargo build --release --target $1 --features $2; cp target/$1/release/libhalk_affichage.so "$S/$3"; "$N/llvm-readelf" -d --dyn-syms "$S/$3" | grep -E "NEEDED| HMI" ; "$N/llvm-readelf" --dyn-syms "$S/$3" | grep -q " HMI" || { echo "HMI absent de $3"; exit 1; }; }
b x86_64-linux-android hwc lib64/hwcomposer.default.so
b x86_64-linux-android gralloc lib64/gralloc.default.so
b i686-linux-android gralloc lib/gralloc.default.so
k=$("$N/llvm-objdump" -d --no-show-raw-insn "$S/lib64/hwcomposer.default.so" | grep -cE '\s(ptest|pmaxud|pminud|popcnt|pextr[bdq]|pinsr[bdq]|pmovzx|pmovsx|pblend|roundp|rounds|pmulld|packusdw|pcmpeqq)' || true); echo "instructions SSE4 restantes : $k"
ls -la "$S"/*
