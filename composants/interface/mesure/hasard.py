# Une heure d'utilisation au hasard (IG-13) : clics, clics droits, molette, glisser, clavier, raccourcis, a vingt gestes par seconde au plus
import random, sys, time, os
sys.argv=['mesure.py']; exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'mesure.py')).read().split("if __name__=='__main__'")[0])
def appui(b,d): qmp('input-send-event',events=[{'type':'btn','data':{'button':b,'down':d}}])
def va(x,y): qmp('input-send-event',events=abs_(x,y))
def cle(k,*m):
    for a in m: qmp('input-send-event',events=[{'type':'key','data':{'down':True,'key':{'type':'qcode','data':a}}}])
    tape(k)
    for a in m[::-1]: qmp('input-send-event',events=[{'type':'key','data':{'down':False,'key':{'type':'qcode','data':a}}}])
def heure(minutes,graine):
    random.seed(graine); fin=time.time()+minutes*60; n=0; L='abcdefghijklmnopqrstuvwxyz'
    while time.time()<fin:
        r=random.random(); x,y=(random.randrange(1024),random.randrange(540,600)) if random.random()<.45 else (random.randrange(1024),random.randrange(600)); n+=1
        if r<.5: clic(x,y)
        elif r<.6: va(x,y); appui('right',True); time.sleep(.03); appui('right',False)
        elif r<.7: va(x,y); [ (appui(b,d)) for b in [random.choice(['wheel-up','wheel-down'])]*3 for d in (True,False)]
        elif r<.76: va(x,y); appui('left',True); [ (va(max(0,min(1023,x+i*20)),y),time.sleep(.01)) for i in range(8) ]; appui('left',False)
        elif r<.84: touche('meta_l')
        elif r<.92: tape(random.choice(list(L)+['up','down','left','right','tab','ret','esc','backspace','spc']))
        elif r<.97: cle(random.choice('andeb1234567'),'meta_l')
        elif r<.98: cle('print')
        else: tape('esc')
        time.sleep(random.choice([.02,.05,.1,.3]))
    return n
if __name__=='__main__': print(heure(float(os.environ['MINUTES']),int(os.environ['GRAINE'])))
# corrections retouche
# code final etape 1
# applications corrigees
