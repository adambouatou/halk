# $1 = options du controleur, $2 = noyau, $3 = extra cmdline
R=$(mktemp -d); mkdir -p $R/{dev,proc,sys,bin,lib64,lib/x86_64-linux-gnu,m}; B=$(command -v busybox); cp $B $R/bin/; for l in $(ldd $B 2>/dev/null | grep -o '/[^ ]*'); do mkdir -p $R$(dirname $l); cp -L $l $R$(dirname $l)/; done
cat > $R/init <<'I'
#!/bin/busybox sh
b=/bin/busybox; $b mount -t devtmpfs d /dev; $b mount -t proc p /proc; $b mount -t sysfs s /sys; for m in $($b ls /mod/*.ko 2>/dev/null | $b sort); do $b insmod $m; done; $b sleep 4
echo "AVANT $($b ls /dev | $b grep -c '^sd') $($b grep -E 'xhci|ehci' /proc/interrupts)"
[ -e /sys/devices/system/cpu/cpu1/online ] && $b grep -q cpuoff /proc/cmdline && echo 0 > /sys/devices/system/cpu/cpu1/online
for i in 1 2 3; do echo "DORT $i"; echo mem > /sys/power/state; echo "REVEIL $i code $?"; $b dd if=/dev/sda of=/dev/null bs=1M count=2 iflag=direct 2>&1 | $b tail -1; $b sleep 2; done; echo FIN; $b sleep 1000
I
[ -n "${MODS:-}" ] && { mkdir -p $R/mod; cp $MODS $R/mod/; }; chmod +x $R/init; (cd $R; find . | cpio -o -H newc 2>/dev/null | gzip -1) > i.gz; rm -f m s.txt; [ -f d.img ] || truncate -s 64M d.img
qemu-system-x86_64 -accel ${ACC:-kvm} -cpu ${CPU:-Nehalem} -smp 2 -m 512 -vga std -display none -serial file:s.txt -monitor unix:m,server,nowait -kernel ${2:-/home/claude/w/iso/cd/halk/vmlinuz-x86_64} -initrd i.gz -append "console=ttyS0 nomodeset rdinit=/init no_console_suspend sysrq_always_enabled $3" -drive file=d.img,format=raw,if=none,id=h $1 & q=$!
python3 - <<'P'
import socket,time
def mon(c):
    s=socket.socket(socket.AF_UNIX); s.connect('m'); s.settimeout(.5); time.sleep(.2); s.sendall((c+'\n').encode()); r=b''
    try:
        while 1: r+=s.recv(4096)
    except OSError: pass
    s.close(); return r.decode(errors='replace')
time.sleep(5); t=time.time(); dern=time.time()
while time.time()-t<150:
    x=open('s.txt',errors='replace').read()
    if 'FIN' in x: break
    if 'suspended' in mon('info status'): time.sleep(1); mon('system_wakeup'); dern=time.time()
    if 'DORT' in x and time.time()-dern>45: mon('sendkey alt-sysrq-w'); time.sleep(2); break
    time.sleep(1)
P
kill $q; cp s.txt r/$NOM.txt; wait $q 2>/dev/null; grep -aE "^AVANT|^DORT|^REVEIL|^[0-9]+ bytes|^FIN|xhci|xHC|usb .*reset|Linux version" s.txt | cut -c1-170
