"""Moment ou le bureau puis la barre apparaissent vraiment a l'ecran (images prises de l'exterieur).
usage : ecran.py <image ppm> <heure> <prefixe>  |  ecran.py bilan <prefixe>"""
import sys, os
if sys.argv[1] == 'bilan':
    p = sys.argv[2]; t0 = int(open(p + '-t0.txt').read()); v = [l.split() for l in open(p + '-ecran.txt')] if os.path.exists(p + '-ecran.txt') else []
    f = lambda k: next((int(t) - t0 for t, b, a in v if (b, a)[k] == '1'), None); print(f'a l ecran : bureau apres {f(0)} s, barre apres {f(1)} s'); sys.exit()
d = open(sys.argv[1], 'rb').read(); h = d.split(b'\n', 3); w, H = map(int, h[1].split()); px = h[3]
def zone(x0, y0, x1, y1): return [px[(y * w + x) * 3:(y * w + x) * 3 + 3] for y in range(y0, y1, 3) for x in range(x0, x1, 3)]
bureau = barre = 0
if (w, H) == (1024, 600):
    z = zone(300, 200, 1000, 500); bureau = len(set(z)) > 200 # fond d'ecran : beaucoup de couleurs
    b = zone(20, 545, 330, 590); barre = sum(max(q) > 150 for q in b) > 60 # icones et pictogrammes clairs dans la barre
open(sys.argv[3] + '-ecran.txt', 'a').write(f'{sys.argv[2]} {int(bureau)} {int(barre)}\n')
