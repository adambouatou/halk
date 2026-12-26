# Dessin par le processeur, sans OpenGL : met android:hardwareAccelerated a "false" dans un AndroidManifest.xml binaire.
# Sans carte graphique, chaque ouverture d'application preparait un moteur OpenGL logiciel (2 a 4 s sur un Atom).
import struct,sys
d=bytearray(open(sys.argv[1],'rb').read()); o=8; ids=[]; n=0
while o<len(d):
    t,h,s=struct.unpack_from('<HHI',d,o)
    if t==0x0180: ids=struct.unpack_from('<%dI'%((s-8)//4),d,o+8)
    if t==0x0102:
        e=o+16; st,sz,ct=struct.unpack_from('<HHH',d,e+8)
        for i in range(ct):
            a=e+st+i*sz; nom=struct.unpack_from('<I',d,a+4)[0]
            if nom<len(ids) and ids[nom]==0x010102d3: d[a+15]=0x12; struct.pack_into('<I',d,a+16,0); n+=1
    o+=s
open(sys.argv[1],'wb').write(d); print('attributs changes :',n); sys.exit(0 if n else 1)
