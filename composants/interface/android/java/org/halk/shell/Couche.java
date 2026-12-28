package org.halk.shell;
import android.graphics.*; import android.view.*; import java.nio.*;
/** Surface d'un panneau de verre. Les 64 premiers points portent une marque secrete, lue par halk-hwc (voir scene.rs) : elle dit ou est le panneau et prouve qu'il vient de HALK. */
final class Couche {
    final SurfaceControl sc, repli; final Surface s, sr; final Bitmap image; final int l, h; final String nom; int ph; boolean clair; private int epoque; int[] place = new int[8]; private final Paint copie = new Paint();
    /** `l`, `h` : dimensions les plus grandes, ombre comprise, en pixels. */
    Couche(String nom, int l, int h, int z, SurfaceControl parent) { this.nom = nom; this.l = l; this.h = h; image = Bitmap.createBitmap(l, h, Bitmap.Config.ARGB_8888); copie.setXfermode(new PorterDuffXfermode(PorterDuff.Mode.SRC));
        sc = new SurfaceControl.Builder().setName("HALK " + nom).setParent(parent).setBufferSize(l, h).setFormat(PixelFormat.TRANSLUCENT).setHidden(true).build(); s = new Surface(sc);
        repli = new SurfaceControl.Builder().setName("HALK " + nom + " repli").setParent(sc).setBufferSize(l, h).setFormat(PixelFormat.TRANSLUCENT).build(); sr = new Surface(repli); new SurfaceControl.Transaction().setLayer(sc, z).setLayer(repli, -1).setVisibility(repli, true).apply(); }
    static int[] jeton() { String j = android.os.SystemProperties.get("vendor.halk.jeton", ""); if (j.length() != 24) return new int[3]; int[] r = new int[3]; for (int i = 0; i < 3; i++) r[i] = Integer.parseUnsignedInt(j.substring(i * 8, i * 8 + 8), 16); return r; }
    private void marque(Bitmap b, boolean repli, boolean clair, int px, int py, int pl, int ph) { byte[] o = new byte[24]; ByteBuffer t = ByteBuffer.wrap(o).order(ByteOrder.LITTLE_ENDIAN); for (int j : jeton()) t.putInt(j); t.put((byte) (repli ? 2 : 1)).put((byte) (clair ? 1 : 0)).put((byte) epoque).putShort((short) px).putShort((short) py).putShort((short) pl).putShort((short) ph); byte s = 0; for (int i = 0; i < 23; i++) s ^= o[i]; o[23] = s;
        int[] p = new int[64]; for (int i = 0; i < 64; i++) { int v = 1 << 24; for (int k = 0; k < 3; k++) { int n = i * 3 + k; if ((o[n / 8] >> (n % 8) & 1) == 1) v |= 1 << (8 * k); } p[i] = v; }
        // ecrit les octets tels quels : la conversion d'Android changerait des points presque transparents
        ByteBuffer d = ByteBuffer.allocate(b.getRowBytes()).order(ByteOrder.LITTLE_ENDIAN); Bitmap ligne = Bitmap.createBitmap(64, 1, Bitmap.Config.ARGB_8888); for (int v : p) d.putInt(v); d.position(0); d.limit(ligne.getByteCount()); ligne.copyPixelsFromBuffer(d); new Canvas(b).drawBitmap(ligne, 0, 0, copie); }
    /** Envoie `image`. Le panneau occupe px, py, pl, ph dans la surface ; il est place a x, y ; rien au-dessus de `haut` ni sous `bas` n'est montre. */
    void montre(boolean clair, int x, int y, int px, int py, int pl, int ph, int haut, int bas) { place = new int[]{x, y, px, py, pl, ph, haut, bas}; marque(image, false, clair, px, py, pl, ph); envoie(s, image); new SurfaceControl.Transaction().setGeometry(sc, new Rect(0, haut, l, bas), new Rect(x, y + haut, x + l, y + bas), 0).apply(); }
    /** Panneau uni pour les captures d'ecran des autres applications, qui ne passent pas par halk-hwc. */
    void uni(Style st, int px, int py, int pl, int ph, int haut, int bas) { Bitmap b = Bitmap.createBitmap(l, h, Bitmap.Config.ARGB_8888); Canvas c = new Canvas(b); float r = Style.COIN * st.e; st.plein(c, px, py, px + pl, py + ph, r, st.repli); marque(b, true, st.clair, px, py, pl, ph); envoie(sr, b); b.recycle(); new SurfaceControl.Transaction().setGeometry(repli, new Rect(0, haut, l, bas), new Rect(0, haut, l, bas), 0).apply(); }
    private void envoie(Surface s, Bitmap b) { Canvas t = s.lockCanvas(null); t.drawBitmap(b, 0, 0, copie); s.unlockCanvasAndPost(t); }
    void visible(boolean v) { new SurfaceControl.Transaction().setVisibility(sc, v).apply(); }
}
