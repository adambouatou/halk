package org.halk.shell;
import android.content.*; import android.content.pm.*; import android.graphics.*; import android.graphics.drawable.Drawable;
import java.io.*; import java.text.Normalizer; import java.util.*;
/** Applications installees : nom affiche, mots de recherche, icone. */
final class Applis {
    static final class Appli { String paquet, nom, cle, court; ComponentName c; int icone = -1; final Map<Integer, Bitmap> images = new HashMap<>(); }
    /** Gardees pour ce qu'elles font (choisir un fichier, pages de reglage rares), mais sans icone : HALK a les siennes. */
    private static final Set<String> CACHEES = Set.of("com.android.settings", "com.android.documentsui", "com.android.htmlviewer");
    final Context c; List<Appli> toutes = new ArrayList<>(); private final Map<String, String[]> connues = new LinkedHashMap<>(); private final Map<String, Appli> autres = new HashMap<>(); private final List<String> ordre;
    Applis(Context c) throws IOException { this.c = c; try (BufferedReader r = new BufferedReader(new InputStreamReader(c.getAssets().open("applications.tsv"), "UTF-8"))) { String l; while ((l = r.readLine()) != null) { String[] t = l.split("\t"); connues.put(t[0], t); } } ordre = new ArrayList<>(connues.keySet()); lit(); }
    static boolean francais() { return "fr".equals(Locale.getDefault().getLanguage()); }
    static String fr(String f, String e) { return francais() ? f : e; }
    static String simple(String s) { return Normalizer.normalize(s, Normalizer.Form.NFD).replaceAll("\\p{M}+", "").toLowerCase(Locale.ROOT); }
    private Appli fiche(String paquet, String nom) { Appli a = new Appli(); a.paquet = paquet; String[] t = connues.get(paquet); if (t != null) { a.nom = t[francais() ? 1 : 2]; a.icone = ordre.indexOf(paquet); a.cle = simple(t[1] + " " + t[2] + " " + t[3] + " " + nom); } else { a.nom = nom; a.cle = simple(nom); } a.court = simple(a.nom); return a; }
    /** Dans l'ordre des maquettes, puis par nom. */
    void lit() { List<Appli> r = new ArrayList<>(); PackageManager pm = c.getPackageManager(); autres.clear();
        for (ResolveInfo i : pm.queryIntentActivities(new Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER), 0)) { if (i.activityInfo.packageName.equals(c.getPackageName()) || CACHEES.contains(i.activityInfo.packageName)) continue; Appli a = fiche(i.activityInfo.packageName, connues.containsKey(i.activityInfo.packageName) ? "" : i.loadLabel(pm).toString()); a.c = new ComponentName(i.activityInfo.packageName, i.activityInfo.name); r.add(a); }
        java.text.Collator tri = java.text.Collator.getInstance(); r.sort((x, y) -> x.icone >= 0 && y.icone >= 0 ? x.icone - y.icone : x.icone >= 0 ? -1 : y.icone >= 0 ? 1 : tri.compare(x.nom, y.nom)); toutes = r; }
    /** Application d'un paquet, meme sans icone dans le menu (Android lui-meme, par exemple). */
    Appli de(String paquet) { for (Appli a : toutes) if (a.paquet.equals(paquet)) return a; Appli a = autres.get(paquet); if (a == null) { String n = paquet; try { n = c.getPackageManager().getApplicationLabel(c.getPackageManager().getApplicationInfo(paquet, 0)).toString(); } catch (PackageManager.NameNotFoundException e) { /* desinstallee entre-temps */ }
        a = paquet.equals("com.android.settings") ? fiche("org.halk.parametres", n) : fiche(paquet, n); if (paquet.equals("android") || paquet.equals("com.android.systemui")) { a.nom = fr("Système", "System"); a.icone = 3; } autres.put(paquet, a); } return a; }
    void dessine(Canvas k, Style s, Appli a, int t, float x, float y) { if (a.icone >= 0) { s.icone(k, a.icone, t, x, y); return; }
        Bitmap b = a.images.get(t); if (b == null) { Drawable d; try { d = a.c != null ? c.getPackageManager().getActivityIcon(a.c) : c.getPackageManager().getApplicationIcon(a.paquet); } catch (PackageManager.NameNotFoundException e) { d = c.getPackageManager().getDefaultActivityIcon(); } b = s.plaque(d, t); a.images.put(t, b); }
        x = Math.round(x * s.e) / s.e; y = Math.round(y * s.e) / s.e; k.drawBitmap(b, null, new RectF(x, y, x + t, y + t), s.image); }
    /** Nouveau theme : les plaques sont a refaire. */
    void oublie() { for (Appli a : toutes) a.images.clear(); for (Appli a : autres.values()) a.images.clear(); }
}
