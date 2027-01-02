# Ajoute a l'initrd un init qui monte le systeme depuis la 3e partition
import gzip,re,subprocess,os
os.makedirs('ir',exist_ok=True); os.makedirs('ir2',exist_ok=True)
subprocess.run('(zcat ../initrd.img 2>/dev/null || cat ../initrd.img) | cpio -idmu --quiet init 2>/dev/null; true',shell=True,cwd='ir')
s=open('ir/init').read(); open('rapport/init_initrd.txt','w').write(s)
m=re.search(r'^\telif \[ -e /mnt/\$SRC/system[^ ]*\.img \]; then',s,re.M) or re.search(r'^\tif \[ -e /mnt/\$SRC/system\.\w+ \]; then',s,re.M)
assert m, 'init inconnu'
bloc="[ -e /mnt/$SRC/partition ]; then\n\t\tremount_rw\n\t\tmount -t erofs -o ro,noatime `echo $1 | sed 's/2$/3/'` android || return 1\n"
s=s[:m.start()]+('\telif '+bloc+s[m.start():] if m[0].startswith('\telif') else '\tif '+bloc+'\tel'+s[m.start()+1:])
# tout au debut du demarrage : plus de dessin ni de messages d'Android-x86 et de BlissOS, dont un qui annoncait a tort « le systeme ne demarrera pas » aux processeurs sans SSE4.2. Le numero de serie de l'ordinateur n'est plus copie dans les proprietes lues par les applications
s=s.replace('cat << "EOF"',': << "EOF"'); n=0
for l in ('echo "Detecting Android-x86..."\necho ""\necho "If it took too long to detect, reboot and check your installation folder"\necho ""\n','\techo " Found at $1"\n','bliss_feature\ndevice_information\n'):
    n+=s.count(l); s=s.replace(l,'bliss_feature\n' if 'device_info' in l else '')
s,k=re.subn(r"  printf 'WARNING: Your CPU does not support SSE4\.2[^\n]*\n",'  :\n',s); assert n==3 and k==1,(n,k)
open('ir2/init','w').write(s); os.chmod('ir2/init',0o755)
c=subprocess.run('echo init | cpio -o -H newc --quiet -R 0:0',shell=True,cwd='ir2',capture_output=True,check=True).stdout
open('initrd-disque.img','wb').write(open('initrd-halk.img','rb').read()+gzip.compress(c))
