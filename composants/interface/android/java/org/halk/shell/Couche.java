package org.halk.shell;
import android.graphics.*; import android.view.*; import java.nio.*;
/** Surface d'un panneau de verre. Les 64 premiers points portent une marque secrete, lue par halk-hwc (voir scene.rs) : elle dit ou est le panneau et prouve qu'il vient de HALK. */
final class Couche {
    final SurfaceControl sc, repli; final Surface s, sr; final int l, h; final String nom; int ph; boolean clair; private int epoque; int[] place = new int[8]; private final Paint copie = new Paint();
    /** Une seule image de travail pour tous les panneaux : ils sont dessines l'un apres l'autre, sur le meme fil. */
    private static Bitmap commune; Bitmap image() { return commune; }
    /** `l`, `h` : dimensions les plus grandes, ombre comprise, en pixels. */
    Couche(String nom, int l, int h, int z, SurfaceControl parent) { this.nom = nom; this.l = l; this.h = h; if (commune == null || commune.getWidth() < l || commune.getHeight() < h) commune = Bitmap.createBitmap(Math.max(l, commune == null ? 0 : commune.getWidth()), Math.max(h, commune == null ? 0 : commune.getHeight()), Bitmap.Config.ARGB_8888); copie.setXfermode(new PorterDuffXfermode(PorterDuff.Mode.SRC));
        sc = new SurfaceControl.Builder().setName("HALK " + nom).setParent(parent).setBufferSize(l, h).setFormat(PixelFormat.TRANSLUCENT).setHidden(true).build(); s = new Surface(sc);
        repli = new SurfaceControl.Builder().setName("HALK " + nom + " repli").setParent(sc).setBufferSize((l + 1) / 2, (h + 1) / 2).setFormat(PixelFormat.TRANSLUCENT).build(); sr = new Surface(repli); new SurfaceControl.Transaction().setLayer(sc, z).setLayer(repli, -1).setVisibility(repli, true).apply(); }
    static int[] jeton() { String j = android.os.SystemProperties.get("vendor.halk.jeton", ""); if (j.length() != 24) return new int[3]; int[] r = new int[3]; for (int i = 0; i < 3; i++) r[i] = Integer.parseUnsignedInt(j.substring(i * 8, i * 8 + 8), 16); return r; }
    private void marque(Bitmap b, boolean repli, boolean clair, int px, int py, int pl, int ph) { byte[] o = new byte[24]; ByteBuffer t = ByteBuffer.wrap(o).order(ByteOrder.LITTLE_ENDIAN); for (int j : jeton()) t.putInt(j); t.put((byte) (repli ? 2 : 1)).put((byte) (clair ? 1 : 0)).put((byte) epoque).putShort((short) px).putShort((short) py).putShort((short) pl).putShort((short) ph); byte s = 0; for (int i = 0; i < 23; i++) s ^= o[i]; o[23] = s;
        int[] p = new int[64]; for (int i = 0; i < 64; i++) { int v = 1 << 24; for (int k = 0; k < 3; k++) { int n = i * 3 + k; if ((o[n / 8] >> (n % 8) & 1) == 1) v |= 1 << (8 * k); } p[i] = v; }
        // ecrit les octets tels quels : la conversion d'Android changerait des points presque transparents
        ByteBuffer d = ByteBuffer.allocate(b.getRowBytes()).order(ByteOrder.LITTLE_ENDIAN); Bitmap ligne = Bitmap.createBitmap(64, 1, Bitmap.Config.ARGB_8888); for (int v : p) d.putInt(v); d.position(0); d.limit(ligne.getByteCount()); ligne.copyPixelsFromBuffer(d); new Canvas(b).drawBitmap(ligne, 0, 0, copie); }
    /** Envoie `image`. Le panneau occupe px, py, pl, ph dans la surface ; il est place a x, y ; rien au-dessus de `haut` ni sous `bas` n'est montre. */
    void montre(boolean clair, int x, int y, int px, int py, int pl, int ph, int haut, int bas) { int[] p = {x, y, px, py, pl, ph, haut, bas}; boolean bouge = !java.util.Arrays.equals(p, place); place = p; marque(commune, false, clair, px, py, pl, ph); envoie(s, commune); if (bouge) new SurfaceControl.Transaction().setGeometry(sc, new Rect(0, haut, l, bas), new Rect(x, y + haut, x + l, y + bas), 0).apply(); }
    /** Panneau uni pour les captures d'ecran des autres applications, qui ne passent pas par halk-hwc. Moitie de la taille : il n'a pas de detail. */
    void uni(Style st, int px, int py, int pl, int ph, int haut, int bas) { int w = (l + 1) / 2, v = (h + 1) / 2; Bitmap b = Bitmap.createBitmap(w, v, Bitmap.Config.ARGB_8888); Canvas c = new Canvas(b); c.scale(.5f, .5f); float r = Style.COIN * st.e; st.plein(c, px, py, px + pl, py + ph, r, st.repli); marque(b, true, st.clair, px / 2, Math.max(1, py / 2), pl / 2, ph / 2); envoie(sr, b); b.recycle(); new SurfaceControl.Transaction().setGeometry(repli, new Rect(0, haut / 2, w, bas / 2), new Rect(0, haut / 2 * 2, w * 2, bas / 2 * 2), 0).apply(); }
    private void envoie(Surface s, Bitmap b) { Canvas t = s.lockCanvas(null); t.drawBitmap(b, 0, 0, copie); s.unlockCanvasAndPost(t); }
    void visible(boolean v) { new SurfaceControl.Transaction().setVisibility(sc, v).apply(); }
}
