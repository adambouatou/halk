package org.halk.shell;
import android.content.*; import android.graphics.*; import android.view.*; import java.util.*;
import static org.halk.shell.Applis.*;
/** Menu : recherche et applications. */
final class Menu extends Panneau {
    static final int COL = 6; private static final float X0 = 21, Y0 = 107, CL = 84.667f, CH = 92, PASX = 86.667f, PASY = 94; List<Appli> vues = new ArrayList<>(); String recherche = ""; int premier, rangs = 2; private int mort;
    Menu(Coeur m) { super(m, 560); }
    String nom() { return fr("Menu des applications", "Application menu"); }
    float mesure(float max) { rangs = Math.max(1, Math.min(4, Math.min((m.applis.toutes.size() + COL - 1) / COL, (int) ((max - Y0 - 17 + 2) / PASY)))); return Y0 + rangs * PASY - 2 + 17; }
    void ouvre() { super.ouvre(); if (!recherche.isEmpty() || premier > 0 || vues.size() != m.applis.toutes.size()) filtre(""); }
    void filtre(String t) { recherche = t; premier = 0; String q = simple(t).trim(); String[] mots = q.split("\\s+"); List<Appli> debut = new ArrayList<>(), dedans = new ArrayList<>();
        for (Appli a : m.applis.toutes) { boolean d = true, k = true; for (String o : mots) { if (!a.cle.contains(o)) k = false; if (!(" " + a.cle).contains(" " + o)) d = false; } if (d) debut.add(a); else if (k) dedans.add(a); }
        // le nom affiche compte plus que les autres mots
        debut.sort((x, y) -> Boolean.compare(!x.court.startsWith(q), !y.court.startsWith(q))); debut.addAll(dedans); vues = debut; clavier = !q.isEmpty() && !vues.isEmpty(); choix = clavier ? 0 : -1; survol = -1; }
    void dessine(Canvas c, Style s) { s.controle(c, 21, 21, 539, 61, 8); s.forme.setColor(s.accent); c.save(); c.clipRect(21, 59, 539, 61); c.drawRoundRect(21, 21, 539, 61, 8, 8, s.forme); c.restore(); s.picto(c, "loupe", 18, 36, 32, s.second);
        boolean vide = recherche.isEmpty(); if (vide) s.ecrit(c, fr("Rechercher une application", "Search for an app"), 66, 46, s.p14, s.second); else { String t = recherche; while (s.p14.measureText(t) > 440) t = t.substring(1); s.ecrit(c, t, 66, 46, s.p14); float x = Math.round(66 + s.p14.measureText(t)) + 1; s.forme.setColor(s.texte); c.drawRect(x, 32, x + 1, 50, s.forme); }
        s.ecrit(c, vide ? "Applications" : vues.isEmpty() ? fr("Aucune application trouvée", "No app found") : fr("Résultats", "Results"), 25, 94, s.p14g);
        for (int k = 0; k < rangs * COL && premier + k < vues.size(); k++) { int n = premier + k; Appli a = vues.get(n); float x = X0 + k % COL * PASX, y = Y0 + k / COL * PASY; if (vif(n)) s.lumiere(c, x, y, x + CL, y + CH, 8); if (anneau(n) && recherche.isEmpty()) s.anneau(c, x + 2, y + 2, x + CL - 2, y + CH - 2, 6);
            m.applis.dessine(c, s, a, 44, x + 20.33f, y + 11.5f); String t = Style.court(a.nom, s.p12, CL - 4); s.centre(c, t, x + CL / 2, y + 77, s.p12, s.texte); zone(n, x, y, x + CL, y + CH, a.nom, () -> m.lance(a), () -> m.contexte(a, false)); }
        int total = (vues.size() + COL - 1) / COL; if (total > rangs) { float k = rangs * PASY - 2, t = k * rangs / total, y = Y0 + k * (premier / COL) / total; s.plein(c, 551, y, 554, y + t, 1.5f, s.second); } }
    boolean defile(int n) { int fin = Math.max(0, (vues.size() + COL - 1) / COL - rangs) * COL, p = Math.max(0, Math.min(fin, premier + n * COL)); if (p == premier) return false; premier = p; survol = -1; return true; }
    private boolean va(int n) { if (vues.isEmpty()) return false; choix = Math.max(0, Math.min(vues.size() - 1, n)); clavier = true; while (choix < premier) premier -= COL; while (choix >= premier + rangs * COL) premier += COL; return true; }
    Zone id(int i) { return super.id(i); }
    boolean touche(KeyEvent e) { int k = e.getKeyCode(), n = clavier ? choix : -1;
        switch (k) { case KeyEvent.KEYCODE_DEL: return !recherche.isEmpty() && cherche(recherche.substring(0, recherche.offsetByCodePoints(recherche.length(), -1)));
            case KeyEvent.KEYCODE_DPAD_RIGHT: return va(n + 1); case KeyEvent.KEYCODE_DPAD_LEFT: return va(Math.max(0, n - 1)); case KeyEvent.KEYCODE_DPAD_DOWN: return va(n < 0 ? 0 : n + COL); case KeyEvent.KEYCODE_DPAD_UP: return va(n < COL ? Math.max(n, 0) : n - COL); case KeyEvent.KEYCODE_PAGE_DOWN: return defile(rangs); case KeyEvent.KEYCODE_PAGE_UP: return defile(-rangs); case KeyEvent.KEYCODE_TAB: return !vues.isEmpty() && va((Math.max(n, e.isShiftPressed() ? 0 : -1) + (e.isShiftPressed() ? vues.size() - 1 : 1)) % vues.size());
            case KeyEvent.KEYCODE_ENTER: case KeyEvent.KEYCODE_NUMPAD_ENTER: if (n >= 0 && n < vues.size()) m.lance(vues.get(n)); return false; case KeyEvent.KEYCODE_MENU: if (n >= 0 && n < vues.size()) m.contexte(vues.get(n), false); return false; }
        int u = e.getUnicodeChar(); if (u == 0 || e.isCtrlPressed() || e.isMetaPressed() || e.isAltPressed() && !e.isPrintingKey()) return false; if ((u & KeyCharacterMap.COMBINING_ACCENT) != 0) { mort = u & KeyCharacterMap.COMBINING_ACCENT_MASK; return false; } if (mort != 0) { int d = KeyCharacterMap.getDeadChar(mort, u); if (d != 0) u = d; mort = 0; }
        if (Character.isISOControl(u) || u == ' ' && recherche.isEmpty() || recherche.length() > 60) return false; return cherche(recherche + new String(Character.toChars(u))); }
    private boolean cherche(String t) { filtre(t); return true; }
}
