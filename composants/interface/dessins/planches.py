#!/usr/bin/env python3
"""Dessine les planches d'icones de l'interface, a l'echelle 1 et 2, a partir des dessins d'origine de ce dossier.
applications-N.png : une ligne par application, colonnes 44, 28, 20 et 16, marge de 8 pour l'ombre. pictogrammes-N.png : opacite seule, colonnes 16, 18, 20, 22, 34 et 36.
Necessite playwright et Chrome. A relancer seulement si un dessin change."""
import io, os, glob, sys
from PIL import Image
from playwright.sync_api import sync_playwright
D=os.path.dirname(os.path.abspath(__file__)); S=D+'/../android/assets/'
A=sorted(glob.glob(D+'/applications/*.svg')); P=sorted(glob.glob(D+'/pictogrammes/*.svg')); TA=(44,28,20,16); TP=(16,18,20,22,34,36)
def page(l,t,m,ombre):
    y=0; o=''
    for f in l:
        x=0
        for s in t: o+=f'<img src="file://{f}" style="position:absolute;left:{x+m}px;top:{y+m}px;width:{s}px;height:{s}px;{ombre}">'; x+=s+2*m
        y+=max(t)+2*m
    return f'<body style="margin:0;background:none">{o}',x,y
with sync_playwright() as p:
    b=p.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--allow-file-access-from-files'])
    for e in (1,2):
        for n,l,t,m,o in (('applications',A,TA,8,'filter:drop-shadow(0 2px 3px rgba(0,0,0,.26))'),('pictogrammes',P,TP,0,'')):
            h,x,y=page(l,t,m,o); open('/tmp/planche.html','w').write(h); g=b.new_context(viewport={'width':x,'height':y},device_scale_factor=e).new_page(); g.goto('file:///tmp/planche.html'); g.wait_for_timeout(500)
            im=Image.open(io.BytesIO(g.screenshot(omit_background=True))).convert('RGBA')
            if n=='pictogrammes': im=im.getchannel('A')
            im.save(f'{S}{n}-{e}.png',optimize=True); print(n,e,im.size)
open(S+'pictogrammes.txt','w').write('\n'.join(os.path.basename(f)[:-4] for f in P))
