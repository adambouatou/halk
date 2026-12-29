#!/usr/bin/env python3
"""Galerie : son theme pour ordinateur sans ecran tactile (Theme.GalleryBase, variante « notouch ») n'avait pas de barre d'outils, d'ou une retouche de photo qui s'arretait et aucun bouton partager ou supprimer. Il herite maintenant du meme theme que la variante tactile.
usage : theme-galerie.py verifie <apk>    reussit si c'est deja fait"""
import struct, sys, zipfile
SANS, AVEC = 0x0103006d, 0x0103006b # Theme.Holo.NoActionBar.Fullscreen, Theme.Holo
def places(d, parent): # style de deux valeurs dont le parent est « parent »
    R = []; i = -1
    while (i := d.find(struct.pack('<I', parent), i + 1)) >= 0:
        if i >= 8 and d[i-8:i-4] == b'\x10\x00\x01\x00' and struct.unpack('<I', d[i+4:i+8])[0] == 2: R.append((i, d[i-4:i]))
    return R
def change(d):
    s, a = places(d, SANS), places(d, AVEC); assert len(s) == 1 and len(a) == 1 and s[0][1] == a[0][1], (s, a) # meme nom de style des deux cotes
    i = s[0][0]; return d[:i] + struct.pack('<I', AVEC) + d[i+4:]
if __name__ == '__main__':
    d = zipfile.ZipFile(sys.argv[2]).read('resources.arsc'); assert places(d, AVEC); sys.exit(1 if places(d, SANS) else 0)
