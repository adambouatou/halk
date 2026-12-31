package org.halk.shell;
import android.content.Context; import android.content.res.AssetManager; import android.graphics.*; import android.graphics.fonts.*;
import java.io.*; import java.util.*;
/** Seul endroit ou sont choisies les couleurs, les tailles et les formes. Les longueurs sont en points ; `e` est le nombre de pixels par point. */
final class Style {
    final boolean clair; final float e; final int texte, second, accent, accentBas, surAccent, calque, ctl, ctl2, bord, haut, sep, ombre, pied, lum1, lum2;
    /** Verre sans son image de derriere : seulement pour les captures faites par d'autres applications. */
    final int repli;
    final Paint p12, p12g, p10g, p13, p14, p14g, p18, p20g, p32, p84; final Paint forme = new Paint(Paint.ANTI_ALIAS_FLAG), trait = new Paint(Paint.ANTI_ALIAS_FLAG), image = new Paint(Paint.ANTI_ALIAS_FLAG | Paint.FILTER_BITMAP_FLAG), copie = new Paint();
    private final Bitmap applis, pictos; private final int f; private static final int[] TA = {44, 28, 20, 16}, TP = {16, 18, 20, 22, 34, 36}; private final Map<String, Integer> rang = new HashMap<>(); private final Bitmap cadre;
    static final int MARGE = 48, HAUT = 32, COIN = 12; // place de l'ombre autour d'un panneau
    Style(Context c, boolean clair, float e) throws IOException { this.clair = clair; this.e = e; AssetManager a = c.getAssets();
        texte = clair ? 0xFF14202B : 0xFFFFFFFF; second = clair ? 0xD014202B : 0xB8FFFFFF; accent = clair ? 0xFF0A6C9C : 0xFF6FD0F2; accentBas = clair ? 0xFF075A85 : 0xFF3AA5D4; surAccent = clair ? 0xFFFFFFFF : 0xFF04222F;
        calque = clair ? 0x8CFFFFFF : 0x0BFFFFFF; ctl = clair ? 0x8CFFFFFF : 0x13FFFFFF; ctl2 = clair ? 0xD9FFFFFF : 0x21FFFFFF; bord = clair ? 0x291E3C5A : 0x21FFFFFF; haut = clair ? 0xF2FFFFFF : 0x42FFFFFF; sep = clair ? 0x1A14283C : 0x17FFFFFF; ombre = clair ? 0x4D1E3250 : 0x80000000; pied = 0x1A000000;
        lum1 = clair ? 0xFFFFFFFF : 0x42FFFFFF; lum2 = clair ? 0xBFBEDEF5 : 0x12FFFFFF; repli = clair ? 0xF0E6EEF6 : 0xF01E2434;
        p12 = police(a, 12, 400, texte); p12g = police(a, 12, 600, texte); p10g = police(a, 10, 600, surAccent); p13 = police(a, 13, 400, texte); p14 = police(a, 14, 400, texte); p14g = police(a, 14, 600, texte); p18 = police(a, 18, 500, texte); p20g = police(a, 20, 600, texte); p20g.setLetterSpacing(-.015f); p32 = police(a, 32, 600, texte); p32.setLetterSpacing(-.03f); p84 = police(a, 84, 600, texte); p84.setLetterSpacing(-.045f);
        f = e > 1.01f ? 2 : 1; applis = planche(a, "applications-" + f, false); pictos = planche(a, "pictogrammes-" + f, true);
        try (BufferedReader r = new BufferedReader(new InputStreamReader(a.open("pictogrammes.txt")))) { String l; while ((l = r.readLine()) != null) rang.put(l, rang.size()); }
        copie.setXfermode(new PorterDuffXfermode(PorterDuff.Mode.SRC)); trait.setStyle(Paint.Style.STROKE); trait.setStrokeWidth(1); cadre = dessineCadre(); }
    private static Bitmap planche(AssetManager a, String n, boolean alpha) throws IOException { try (InputStream i = a.open(n + ".png")) { Bitmap b = BitmapFactory.decodeStream(i); if (!alpha) return b;
        // le fichier est en niveaux de gris : ils deviennent l'opacite
        int l = b.getWidth(), h = b.getHeight(); int[] p = new int[l]; byte[] o = new byte[l * h]; for (int y = 0; y < h; y++) { b.getPixels(p, 0, l, 0, y, l, 1); for (int x = 0; x < l; x++) o[y * l + x] = (byte) p[x]; }
        Bitmap m = Bitmap.createBitmap(l, h, Bitmap.Config.ALPHA_8); int pas = m.getRowBytes(); java.nio.ByteBuffer t = java.nio.ByteBuffer.allocate(pas * h); for (int y = 0; y < h; y++) { t.position(y * pas); t.put(o, y * l, l); } t.position(0); m.copyPixelsFromBuffer(t); return m; } }
    /** Une police par graisse, partagee : chacune est longue a preparer. */
    private static final Map<Integer, Typeface> POLICES = new HashMap<>();
    private static Typeface police(AssetManager a, int gras) throws IOException { Typeface t = POLICES.get(gras); if (t != null) return t; Typeface.CustomFallbackBuilder b = null;
        for (String n : new String[]{"inter-latin.ttf", "inter-latin-ext.ttf"}) { android.graphics.fonts.FontFamily k = new android.graphics.fonts.FontFamily.Builder(new Font.Builder(a, n).setFontVariationSettings("'wght' " + gras).setWeight(gras).build()).build(); if (b == null) b = new Typeface.CustomFallbackBuilder(k); else b.addCustomFallback(k); }
        t = b.setStyle(new FontStyle(gras, FontStyle.FONT_SLANT_UPRIGHT)).setSystemFallback("sans-serif").build(); POLICES.put(gras, t); return t; }
    private static Paint police(AssetManager a, int taille, int gras, int couleur) throws IOException { Paint p = new Paint(Paint.ANTI_ALIAS_FLAG | Paint.SUBPIXEL_TEXT_FLAG); p.setTypeface(police(a, gras)); p.setTextSize(taille); p.setLetterSpacing(-.006f); p.setColor(couleur); p.setHinting(Paint.HINTING_OFF); return p; }
    // --- texte
    static String court(String s, Paint p, float l) { s = s.replace('\n', ' ').trim(); if (p.measureText(s) <= l) return s; int n = p.breakText(s, true, Math.max(0, l - p.measureText("…")), null); return s.substring(0, n).trim() + "…"; }
    void ecrit(Canvas c, String s, float x, float base, Paint p) { c.drawText(s, x, base, p); }
    void ecrit(Canvas c, String s, float x, float base, Paint p, int couleur) { int a = p.getColor(); p.setColor(couleur); c.drawText(s, x, base, p); p.setColor(a); }
    void centre(Canvas c, String s, float cx, float base, Paint p, int couleur) { ecrit(c, s, cx - p.measureText(s) / 2, base, p, couleur); }
    // --- icones
    private final Rect s = new Rect(); private final RectF d = new RectF();
    /** Pictogramme de `t` points dont le coin haut gauche est en x, y. */
    void picto(Canvas c, String n, int t, float x, float y, int couleur) { Integer r = rang.get(n); if (r == null) return; int X = 0, k = 0; while (TP[k] != t) X += TP[k++]; s.set(X * f, r * 36 * f, (X + t) * f, (r * 36 + t) * f); d.set(x, y, x + t, y + t); cale(c, d); image.setColor(couleur); c.drawBitmap(pictos, s, d, image); image.setColor(0xFF000000); }
    /** Icone d'application `r` de la planche, avec son ombre. */
    void icone(Canvas c, int r, int t, float x, float y) { int X = 0, k = 0; while (TA[k] != t) X += TA[k++] + 16; s.set(X * f, r * 60 * f, (X + t + 16) * f, (r * 60 + t + 16) * f); d.set(x - 8, y - 8, x + t + 8, y + t + 8); cale(c, d); c.drawBitmap(applis, s, d, image); }
    /** Place exactement sur les pixels : une icone n'est jamais floue. */
    private void cale(Canvas c, RectF r) { float x = Math.round(r.left * e) / e, y = Math.round(r.top * e) / e; r.offsetTo(x, y); }
    /** Icone d'origine sur une plaque de verre. */
    Bitmap plaque(android.graphics.drawable.Drawable i, int t) { int n = Math.round(t * e); Bitmap b = Bitmap.createBitmap(n, n, Bitmap.Config.ARGB_8888); Canvas c = new Canvas(b); float r = n * .23f; forme.setColor(clair ? 0x8CFFFFFF : 0x33FFFFFF); c.drawRoundRect(0, 0, n, n, r, r, forme); trait.setColor(clair ? 0x331E3C5A : 0x33FFFFFF); c.drawRoundRect(.5f, .5f, n - .5f, n - .5f, r - .5f, r - .5f, trait); int m = Math.round(n * .14f); i.setBounds(m, m, n - m, n - m); i.draw(c); return b; }
    // --- formes
    void plein(Canvas c, float g, float h, float dr, float b, float r, int couleur) { forme.setColor(couleur); c.drawRoundRect(g, h, dr, b, r, r, forme); }
    void contour(Canvas c, float g, float h, float dr, float b, float r, int autour, int dessus) { trait.setColor(autour); c.save(); c.clipRect(g, h + r * .29f, dr, b); c.drawRoundRect(g + .5f, h + .5f, dr - .5f, b - .5f, r - .5f, r - .5f, trait); c.restore(); trait.setColor(dessus); c.save(); c.clipRect(g, h, dr, h + r * .29f); c.drawRoundRect(g + .5f, h + .5f, dr - .5f, b - .5f, r - .5f, r - .5f, trait); c.restore(); }
    private static float sigma(float flou) { return Math.max(.1f, (flou / 2 - .5f) / .57735f); }
    void ombre(Canvas c, float g, float h, float dr, float b, float r, float dy, float flou, int couleur) { Path p = new Path(); p.addRoundRect(g, h, dr, b, r, r, Path.Direction.CW); c.save(); c.clipOutPath(p); forme.setColor(couleur); forme.setMaskFilter(new BlurMaskFilter(sigma(flou), BlurMaskFilter.Blur.NORMAL)); c.drawRoundRect(g, h + dy, dr, b + dy, r, r, forme); forme.setMaskFilter(null); c.restore(); }
    /** Bouton ou carte au repos. */
    void controle(Canvas c, float g, float h, float d, float b, float r) { ombre(c, g, h, d, b, r, 1, 2, 0x1F000000); plein(c, g, h, d, b, r, ctl); contour(c, g, h, d, b, r, bord, haut); }
    /** Bouton actif. */
    void actif(Canvas c, float g, float h, float d, float b, float r) { ombre(c, g, h, d, b, r, 2, 8, 0x38000000); forme.setColor(0xFF000000); forme.setShader(new LinearGradient(0, h, 0, b, accent, accentBas, Shader.TileMode.CLAMP)); c.drawRoundRect(g, h, d, b, r, r, forme); forme.setShader(null); contour(c, g, h, d, b, r, 0x47FFFFFF, 0x47FFFFFF);
        c.save(); c.clipRect(g, h + 1, d, h + r * .29f + 1); trait.setColor(0x59FFFFFF); c.drawRoundRect(g + 1.5f, h + 1.5f, d - 1.5f, b - 1.5f, r - 1.5f, r - 1.5f, trait); c.restore(); }
    /** Lumiere sous le pointeur. */
    void lumiere(Canvas c, float g, float h, float d, float b, float r) { ombre(c, g, h, d, b, r, 2, 8, 0x1F000000); float l = d - g, k = b - h; RadialGradient q = new RadialGradient(g + l * .62f, h + k * .7f, .75f * (float) Math.hypot(l * .62f, k * .7f), lum1, lum2, Shader.TileMode.CLAMP); forme.setColor(0xFF000000); forme.setShader(q); c.drawRoundRect(g, h, d, b, r, r, forme); forme.setShader(null); contour(c, g, h, d, b, r, haut, haut); }
    /** Element choisi au clavier : un anneau net, en plus de la lumiere. */
    void anneau(Canvas c, float g, float h, float d, float b, float r) { trait.setColor(accent); trait.setStrokeWidth(2); c.drawRoundRect(g - 2, h - 2, d + 2, b + 2, r + 2, r + 2, trait); trait.setStrokeWidth(1); }
    void ligne(Canvas c, float g, float d, float y) { forme.setColor(sep); c.drawRect(g, y, d, y + 1, forme); }
    /** Arete, lueur et ombre d'un panneau, dessinees une seule fois puis etirees : l'ombre large est longue a calculer. */
    private static final int BORD = 56, CADRE = 2 * (MARGE + BORD) + 8;
    private Bitmap dessineCadre() { int n = Math.round(CADRE * e); Bitmap b = Bitmap.createBitmap(n, n, Bitmap.Config.ARGB_8888); Canvas c = new Canvas(b); c.scale(e, e); float g = MARGE, d = CADRE - MARGE; ombre(c, g, g, d, d, COIN, 18, 50, ombre); ombre(c, g, g, d, d, COIN, 4, 12, 0x2E000000);
        Path q = new Path(), dehors = new Path(); q.addRoundRect(g, g, d, d, COIN, COIN, Path.Direction.CW); dehors.addRect(-60, -60, CADRE + 60, CADRE + 60, Path.Direction.CW); dehors.addRoundRect(g, g, d, d, COIN, COIN, Path.Direction.CCW); c.save(); c.clipPath(q); forme.setColor(0x06FFFFFF); forme.setMaskFilter(new BlurMaskFilter(sigma(40), BlurMaskFilter.Blur.NORMAL)); c.drawPath(dehors, forme); forme.setMaskFilter(null); c.restore();
        contour(c, g, g, d, d, COIN, bord, bord); c.save(); c.clipRect(g, g + 1, d, g + 5); trait.setColor(haut); c.drawRoundRect(g + 1.5f, g + 1.5f, d - 1.5f, d - 1.5f, COIN - 1.5f, COIN - 1.5f, trait); c.restore(); return b; }
    /** Cadre d'un panneau de verre dont le bord exterieur est g, h, d, b. */
    void cadre(Canvas c, float g, float h, float d, float b) { int k = Math.round((MARGE + BORD) * e), n = cadre.getWidth(), m = Math.round(MARGE * e); int G = Math.round(g * e) - m, H = Math.round(h * e) - m, D = Math.round(d * e) + m, B = Math.round(b * e) + m; int kx = Math.min(k, (D - G) / 2), ky = Math.min(k, (B - H) / 2); int[] sx = {0, kx, n - kx, n}, sy = {0, ky, n - ky, n}, dx = {G, G + kx, D - kx, D}, dy = {H, H + ky, B - ky, B};
        c.save(); c.scale(1 / e, 1 / e); Rect o = new Rect(), p = new Rect(); for (int j = 0; j < 3; j++) for (int i = 0; i < 3; i++) { o.set(i == 1 ? n / 2 : sx[i], j == 1 ? n / 2 : sy[j], i == 1 ? n / 2 + 1 : sx[i + 1], j == 1 ? n / 2 + 1 : sy[j + 1]); p.set(dx[i], dy[j], dx[i + 1], dy[j + 1]); if (!p.isEmpty()) c.drawBitmap(cadre, o, p, null); } c.restore(); }
    /** Curseur : pictogramme, piste et bouton ; `v` de 0 a 1. */
    void curseur(Canvas c, String picto, float v, float g, float d, float cy) { picto(c, picto, 20, g, cy - 10, texte); float a = g + 34, x = a + (d - a) * v; plein(c, a, cy - 2, d, cy + 2, 2, ctl2); if (x - a > 1) { forme.setColor(0xFF000000); forme.setShader(new LinearGradient(a, 0, x, 0, accentBas, accent, Shader.TileMode.CLAMP)); c.drawRoundRect(a, cy - 2, x, cy + 2, 2, 2, forme); forme.setShader(null); }
        x = Math.max(a + 6, Math.min(d - 6, x)); ombre(c, x - 10, cy - 10, x + 10, cy + 10, 10, 1, 5, 0x66000000); forme.setColor(0xFFF7FAFC); c.drawCircle(x, cy, 10, forme); forme.setColor(accentBas); c.drawCircle(x, cy, 5.5f, forme); }
    /** Interrupteur de 40 sur 20. */
    void interrupteur(Canvas c, boolean v, float x, float y) { if (v) { actif(c, x, y, x + 40, y + 20, 10); forme.setColor(surAccent); c.drawCircle(x + 30, y + 10, 6, forme); } else { trait.setColor(second); c.drawRoundRect(x + .5f, y + .5f, x + 39.5f, y + 19.5f, 9.5f, 9.5f, trait); forme.setColor(second); c.drawCircle(x + 10, y + 10, 6, forme); } }
}
