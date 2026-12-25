import sys,struct,array
f=open(sys.argv[1],'rb').read()[44:]; a=array.array('h'); a.frombytes(f[:len(f)//4*4]); m=max(map(abs,a[::7]),default=0)
print(f"Son : {len(f)//176400} s enregistrees, amplitude maximale {m} -> {'SON PRESENT' if m>200 else 'SILENCE'}")
