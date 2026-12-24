# Interroge Android par la console serie quand le demarrage n'aboutit pas
import socket,sys,time
s=socket.socket(socket.AF_UNIX); s.connect(sys.argv[1]); s.settimeout(1); out=open(sys.argv[2],'wb')
def lire(d):
    f=time.time()+d
    while time.time()<f:
        try: out.write(s.recv(65536))
        except socket.timeout: pass
C=['getprop | grep -E "init.svc|boot|sys.init|ro.hardware|usb.config" | head -150','ps -A -o PID,PPID,USER,STAT,WCHAN,NAME','ls -la /dev/binder* /dev/binderfs /dev/hwbinder /dev/ashmem* /dev/dri /dev/graphics /dev/fb0','mount | cut -c1-150','dmesg | grep -vE "audit|logd" | tail -n 150 | cut -c1-260','logcat -d -b all *:W | tail -n 260 | cut -c1-260','logcat -d -b crash | tail -n 80','lsmod | head -40','ls /data/tombstones; head -60 /data/tombstones/tombstone_00','ip addr | head -20']
s.sendall(b'\n'); lire(2); s.sendall(b'dmesg -n 1\n'); lire(1)
for c in C:
    s.sendall(('echo; echo "##### '+c[:40].replace('"','')+'"; '+c+'\n').encode()); lire(9)
