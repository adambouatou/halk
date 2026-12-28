package org.halk.shell;
/** Le meme verre que halk-hwc, pour la barre (sur le fond d'ecran) et les captures. Charge seulement quand il sert. */
final class Verre {
    static { System.loadLibrary("halkverre"); }
    /** Pose sur `image` le panneau `contenu` (et son verre) a x, y ; le panneau occupe px, py, pl, ph dans `contenu` ; rien hors des lignes `haut` a `bas`. Rend 0 si tout va bien. */
    static native int pose(android.graphics.Bitmap image, android.graphics.Bitmap contenu, int x, int y, int px, int py, int pl, int ph, int haut, int bas, boolean clair);
    /** Copie une photo de l'ecran sans passer par OpenGL. */
    static native int copie(android.graphics.Bitmap sortie, android.hardware.HardwareBuffer photo);
    /** Verre seul de la barre dans `sortie`, d'apres `fond` : memes dimensions que la surface. */
    static native int verre(android.graphics.Bitmap sortie, android.graphics.Bitmap fond, int x, int y, int px, int py, int pl, int ph, boolean clair);
}
