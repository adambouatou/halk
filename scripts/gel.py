# Machine figee : interroge le noyau par SysRq (clavier virtuel) et l'etat des processeurs
import socket,sys,time
s=socket.socket(socket.AF_UNIX); s.connect('mon'); s.settimeout(1); o=open(sys.argv[1],'wb')
def c(t,d=2):
    s.sendall(t.encode()+b'\n'); f=time.time()+d
    while time.time()<f:
        try: o.write(s.recv(65536))
        except socket.timeout: pass
for i in range(3): c('info registers -a'); c('info blockstats')
for k in 'mwltw': c('sendkey alt-sysrq-'+k,12)
