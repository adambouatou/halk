package org.halk.essai;
import android.content.*; import android.content.pm.*; import android.graphics.*; import android.graphics.drawable.Drawable; import android.graphics.fonts.*; import android.view.*;
import java.io.*; import java.nio.*; import java.text.Normalizer; import java.util.*;
/** Contenu du menu : applications, recherche, choix. Dessine en direct, seulement quand quelque chose change. */
final class Menu {
    static final class Appli { String nom, cle, court, ecrit; float large; ComponentName c; int icone = -1; Bitmap image; }
    static final int L = 616, H = 350, Y0 = 190, COL = 6, VISIBLES = 12; // surface du menu et sa position a l'ecran
    static final float CX = 29, CY = 329, CL = 84.664f, CH = 92, PASX = 86.666f, PASY = 94;
    final Context c; final Bitmap base, icones, choixFond, contenu = Bitmap.createBitmap(L, H, Bitmap.Config.ARGB_8888); final Canvas toile = new Canvas(contenu);
    final Paint nomP, grasP, indP, copie = new Paint(), net = new Paint(Paint.FILTER_BITMAP_FLAG | Paint.ANTI_ALIAS_FLAG), forme = new Paint(Paint.ANTI_ALIAS_FLAG);
    List<Appli> toutes = new ArrayList<>(), vues = new ArrayList<>(); String recherche = ""; int choix = -1, premier; int mort;
    Menu(Context c) throws IOException { this.c = c; base = image("menu", 32, L, H); icones = image("icones", 8, 60, 660); choixFond = image("choix", 8, 108, 116); copie.setXfermode(new PorterDuffXfermode(PorterDuff.Mode.SRC));
        nomP = texte(12, 400, 0xFFFFFFFF); grasP = texte(14, 600, 0xFFFFFFFF); indP = texte(14, 400, 0xB8FFFFFF); liste(); }
    byte[] lit(String n) throws IOException { return lit(c, n); }
    static byte[] lit(Context c, String n) throws IOException { ByteArrayOutputStream o = new ByteArrayOutputStream(); try (InputStream i = c.getAssets().open(n)) { byte[] t = new byte[65536]; int q; while ((q = i.read(t)) > 0) o.write(t, 0, q); } return o.toByteArray(); }
    Bitmap image(String n, int tete, int l, int h) throws IOException { byte[] o = lit(n + ".halk"); if (tete == 32) marque(o, true); Bitmap b = Bitmap.createBitmap(l, h, Bitmap.Config.ARGB_8888); b.copyPixelsFromBuffer(ByteBuffer.wrap(o, tete, l * h * 4)); return b; }
    /** Ecrit la marque lue par halk-hwc dans les 32 premiers points de l'image (voir scene.rs) : noirs, presque transparents, dans la marge de l'ombre. */
    static void marque(byte[] o, boolean glisse) { ByteBuffer t = ByteBuffer.wrap(o).order(ByteOrder.LITTLE_ENDIAN); boolean[] b = new boolean[96]; int[][] v = {{0, 16, 0xA17C}, {16, 2, glisse ? 1 : 2}, {18, 6, 0}, {24, 10, t.getInt(16)}, {34, 10, t.getInt(20)}, {44, 12, t.getInt(24)}, {56, 12, t.getInt(28)}};
        for (int[] c : v) for (int i = 0; i < c[1]; i++) b[c[0] + i] = (c[2] >> i & 1) == 1; for (int i = 0; i < 68; i++) if (b[i]) b[68 + i % 8] ^= true;
        for (int i = 0; i < 32; i++) t.putInt(32 + i * 4, 1 << 24 | (b[i * 3] ? 1 : 0) | (b[i * 3 + 1] ? 1 << 8 : 0) | (b[i * 3 + 2] ? 1 << 16 : 0)); }
    Paint texte(int taille, int gras, int couleur) throws IOException { Typeface.CustomFallbackBuilder b = null;
        for (String f : new String[]{"inter-latin.ttf", "inter-latin-ext.ttf"}) { FontFamily k = new FontFamily.Builder(new Font.Builder(c.getAssets(), f).setFontVariationSettings("'wght' " + gras).setWeight(gras).build()).build(); if (b == null) b = new Typeface.CustomFallbackBuilder(k); else b.addCustomFallback(k); }
        Paint p = new Paint(Paint.ANTI_ALIAS_FLAG | Paint.SUBPIXEL_TEXT_FLAG); p.setTypeface(b.setStyle(new FontStyle(gras, FontStyle.FONT_SLANT_UPRIGHT)).setSystemFallback("sans-serif").build()); p.setTextSize(taille); p.setLetterSpacing(-.006f); p.setColor(couleur); p.setHinting(Paint.HINTING_OFF); return p; }
    static String simple(String s) { return Normalizer.normalize(s, Normalizer.Form.NFD).replaceAll("\\p{M}+", "").toLowerCase(Locale.ROOT); }
    /** Applications installees, dans l'ordre de la maquette puis par nom. */
    void liste() throws IOException { boolean fr = "fr".equals(Locale.getDefault().getLanguage()); Map<String, String[]> connues = new LinkedHashMap<>(); for (String l : new String(lit("applications.tsv"), "UTF-8").split("\n")) { String[] t = l.split("\t"); connues.put(t[0], t); }
        List<String> ordre = new ArrayList<>(connues.keySet()); List<Appli> r = new ArrayList<>(); PackageManager pm = c.getPackageManager();
        for (ResolveInfo i : pm.queryIntentActivities(new Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER), 0)) { Appli a = new Appli(); a.c = new ComponentName(i.activityInfo.packageName, i.activityInfo.name); String[] t = connues.get(a.c.getPackageName()); String n = i.loadLabel(pm).toString();
            if (t != null) { a.nom = t[fr ? 1 : 2]; a.icone = ordre.indexOf(t[0]); a.cle = simple(t[1] + " " + t[2] + " " + t[3] + " " + n); } else { a.nom = n; a.cle = simple(n); a.image = plaque(i.loadIcon(pm)); } a.court = simple(a.nom); String e = a.nom; float l = nomP.measureText(e); if (l > CL - 4) { int f = e.length(); while (f > 1 && (l = nomP.measureText(e.substring(0, f).trim() + "…")) > CL - 4) f--; e = e.substring(0, f).trim() + "…"; } a.ecrit = e; a.large = l; r.add(a); }
        java.text.Collator tri = java.text.Collator.getInstance(); r.sort((x, y) -> x.icone >= 0 && y.icone >= 0 ? x.icone - y.icone : x.icone >= 0 ? -1 : y.icone >= 0 ? 1 : tri.compare(x.nom, y.nom)); toutes = r; filtre(""); }
    /** Icone d'origine sur une plaque de verre. */
    Bitmap plaque(Drawable d) { Bitmap b = Bitmap.createBitmap(60, 60, Bitmap.Config.ARGB_8888); Canvas k = new Canvas(b); forme.setStyle(Paint.Style.FILL); forme.setColor(0x33FFFFFF); k.drawRoundRect(8, 8, 52, 52, 10, 10, forme); forme.setStyle(Paint.Style.STROKE); forme.setColor(0x33FFFFFF); k.drawRoundRect(8.5f, 8.5f, 51.5f, 51.5f, 9.5f, 9.5f, forme); d.setBounds(14, 14, 46, 46); d.draw(k); return b; }
    void filtre(String t) { recherche = t; premier = 0; String[] mots = simple(t).trim().split("\\s+"); List<Appli> debut = new ArrayList<>(), dedans = new ArrayList<>();
        for (Appli a : toutes) { boolean d = true, m = true; for (String q : mots) { if (!a.cle.contains(q)) m = false; if (!(" " + a.cle).contains(" " + q)) d = false; } if (d) debut.add(a); else if (m) dedans.add(a); }
        // le nom affiche compte plus que les autres mots
        String q = simple(t).trim(); debut.sort((x, y) -> Boolean.compare(!x.court.startsWith(q), !y.court.startsWith(q))); debut.addAll(dedans); vues = debut; choix = q.isEmpty() || vues.isEmpty() ? -1 : 0; dessine(); }
    boolean choisit(int n) { if (n < -1 || n >= vues.size() || n == choix) return false; choix = n; if (n >= 0) { while (n < premier) premier -= COL; while (n >= premier + VISIBLES) premier += COL; } dessine(); return true; }
    boolean defile(int rangs) { int p = Math.max(0, Math.min(premier + rangs * COL, (vues.size() - 1) / COL * COL - COL)); if (p == premier || p < 0) return false; premier = p; choix = -1; dessine(); return true; }
    /** Case sous le point (coordonnees de l'ecran), ou -1. */
    int sous(float x, float y) { int i = (int) Math.floor((x - CX) / PASX), j = (int) Math.floor((y - CY) / PASY); if (i < 0 || i >= COL || j < 0 || j > 1 || x - CX - i * PASX > CL || y - CY - j * PASY > CH) return -1; int n = premier + j * COL + i; return n < vues.size() ? n : -1; }
    void dessine() { toile.drawBitmap(base, 0, 0, copie); boolean vide = recherche.isEmpty();
        if (vide) toile.drawText(fr("Rechercher une application", "Search for an app"), 74, 268 - Y0, indP); else { String t = recherche; float l = grasP.measureText(t); while (l > 440) { t = t.substring(1); l = grasP.measureText(t); } indP.setColor(0xFFFFFFFF); toile.drawText(t, 74, 268 - Y0, indP); l = indP.measureText(t); indP.setColor(0xB8FFFFFF); forme.setStyle(Paint.Style.FILL); forme.setColor(0xFFFFFFFF); toile.drawRect(Math.round(74 + l) + 1, 254 - Y0, Math.round(74 + l) + 2, 272 - Y0, forme); }
        toile.drawText(vide ? "Applications" : vues.isEmpty() ? fr("Aucune application trouvée", "No app found") : fr("Résultats", "Results"), 33, 316 - Y0, grasP);
        for (int k = 0; k < VISIBLES && premier + k < vues.size(); k++) { Appli a = vues.get(premier + k); float x = CX + k % COL * PASX, y = CY + k / COL * PASY - Y0; if (premier + k == choix) toile.drawBitmap(choixFond, Math.round(x) - 10, Math.round(y) - 10, null);
            int ix = Math.round(x + 20.33f) - 8, iy = Math.round(y + 11.5f) - 8; if (a.icone >= 0) toile.drawBitmap(icones, new Rect(0, a.icone * 60, 60, a.icone * 60 + 60), new Rect(ix, iy, ix + 60, iy + 60), null); else toile.drawBitmap(a.image, ix, iy, null);
            toile.drawText(a.ecrit, x + (CL - a.large) / 2, y + 77, nomP); } }
    static String fr(String f, String e) { return "fr".equals(Locale.getDefault().getLanguage()) ? f : e; }
    /** Vrai si le contenu a change. */
    boolean touche(KeyEvent e) { int k = e.getKeyCode();
        switch (k) { case KeyEvent.KEYCODE_DEL: return !recherche.isEmpty() && filtrer(recherche.substring(0, recherche.offsetByCodePoints(recherche.length(), -1)));
            case KeyEvent.KEYCODE_DPAD_RIGHT: return choisit(Math.min(choix + 1, vues.size() - 1)); case KeyEvent.KEYCODE_DPAD_LEFT: return choisit(Math.max(choix - 1, 0)); case KeyEvent.KEYCODE_DPAD_DOWN: return choisit(choix < 0 ? 0 : Math.min(choix + COL, vues.size() - 1)); case KeyEvent.KEYCODE_DPAD_UP: return choisit(choix < COL ? Math.max(choix, 0) : choix - COL); case KeyEvent.KEYCODE_TAB: return !vues.isEmpty() && choisit((choix + (e.isShiftPressed() ? vues.size() - 1 : 1)) % vues.size()); }
        int u = e.getUnicodeChar(); if (u == 0 || e.isCtrlPressed() || e.isAltPressed() && !e.isPrintingKey()) return false; if ((u & KeyCharacterMap.COMBINING_ACCENT) != 0) { mort = u & KeyCharacterMap.COMBINING_ACCENT_MASK; return false; } if (mort != 0) { int m = KeyCharacterMap.getDeadChar(mort, u); if (m != 0) u = m; mort = 0; }
        if (Character.isISOControl(u) || u == ' ' && recherche.isEmpty() || recherche.length() > 60) return false; return filtrer(recherche + new String(Character.toChars(u))); }
    boolean filtrer(String t) { filtre(t); return true; }
}
