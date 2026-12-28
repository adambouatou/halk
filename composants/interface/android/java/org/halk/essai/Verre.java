package org.halk.essai;
final class Verre {
    static { System.loadLibrary("halkverre"); }
    static native long creer(byte[] fichier);
    static native int mesure(long p, int i);
    static native int peindre(long p, android.hardware.HardwareBuffer fond, android.view.Surface s);
    static native int contenu(long p, android.graphics.Bitmap b);
    static native int recomposer(long p, android.view.Surface s);
    static native void heure(long transaction, long ns);
}
