package org.halk.shell;
import android.graphics.*; import android.view.*;
import java.util.*;
/** Un panneau de verre : ses zones cliquables, son clavier, son dessin. Le verre et le mouvement sont faits par halk-hwc. */
abstract class Panneau {
    /** Ce que l'on peut choisir : au clic, au clavier et avec un lecteur d'ecran. */
    static final class Zone { final RectF r; final String nom; final Runnable clic, droit; Curseur curseur; float valeur = -1; Boolean coche; boolean cachee, vite; final int id;
        Zone(int id, float g, float h, float d, float b, String nom, Runnable clic, Runnable droit) { this.id = id; r = new RectF(g, h, d, b); this.nom = nom; this.clic = clic; this.droit = droit; } }
    interface Curseur { void regle(float v, boolean fini); }
    final Coeur m; float x, y, l, h; final List<Zone> zones = new ArrayList<>(); int choix = -1, survol = -1; boolean clavier; Couche couche; /** Deja dessine tel qu'il doit apparaitre a l'ouverture. */ boolean pret;
    Panneau(Coeur m, float l) { this.m = m; this.l = l; }
    /** Nom lu par un lecteur d'ecran. */
    abstract String nom();
    /** Hauteur necessaire, au plus `max`. */
    abstract float mesure(float max);
    /** Dessine le contenu, coin haut gauche en 0, 0, et declare les zones. */
    abstract void dessine(Canvas c, Style s);
    void ouvre() { choix = survol = -1; clavier = false; }
    void ferme() {}
    Zone zone(int id, float g, float h, float d, float b, String nom, Runnable clic) { return zone(id, g, h, d, b, nom, clic, null); }
    Zone zone(int id, float g, float h, float d, float b, String nom, Runnable clic, Runnable droit) { Zone z = new Zone(id, g, h, d, b, nom, clic, droit); zones.add(z); return z; }
    Zone id(int i) { for (Zone z : zones) if (z.id == i) return z; return null; }
    /** Vrai si la zone est sous le pointeur ou choisie au clavier. */
    boolean vif(int i) { return i == (clavier ? choix : survol); }
    boolean anneau(int i) { return clavier && i == choix; }
    Zone sous(float x, float y) { for (int i = zones.size() - 1; i >= 0; i--) if (zones.get(i).r.contains(x, y)) return zones.get(i); return null; }
    void dessine0(Canvas c, Style s) { zones.clear(); dessine(c, s); }
    // --- souris et doigt
    private Zone prise; /** Vrai pour une souris : un bouton `vite` agit alors des l'appui, sans attendre que le doigt se leve. */ static boolean souris;
    boolean survole(float x, float y) { Zone z = sous(x, y); int n = z == null ? -1 : z.id; if (n == survol && !clavier) return false; survol = n; clavier = false; return true; }
    boolean appuie(float x, float y, boolean droit) { Zone z = sous(x, y); clavier = false; survol = z == null ? -1 : z.id; prise = droit ? null : z; if (droit) { if (z != null && z.droit != null) z.droit.run(); return false; } if (z != null && z.curseur != null) { glisse(x, false); } if (z != null && z.vite && souris) { prise = null; z.clic.run(); return false; } return true; }
    private void glisse(float x, boolean fini) { RectF r = prise.r; float g = r.left + 34; prise.curseur.regle(Math.max(0, Math.min(1, (x - g) / (r.right - g))), fini); }
    boolean bouge(float x) { if (prise == null || prise.curseur == null) return false; glisse(x, false); return true; }
    void lache(float x, float y) { Zone z = prise; prise = null; if (z == null) return; if (z.curseur != null) { prise = z; glisse(x, true); prise = null; return; } Zone q = sous(x, y); android.util.Log.d(Coeur.T, "CLIC " + z.nom + " > " + (q == null ? null : q.nom)); if (q != null && q.id == z.id && q.clic != null) q.clic.run(); }
    /** Molette : `n` crans vers le bas. */
    boolean defile(int n) { return false; }
    // --- clavier
    /** Vrai si le dessin a change. */
    boolean touche(KeyEvent e) { int k = e.getKeyCode(); boolean maj = e.isShiftPressed();
        switch (k) { case KeyEvent.KEYCODE_TAB: return suit(maj ? -1 : 1); case KeyEvent.KEYCODE_DPAD_UP: return vers(0, -1); case KeyEvent.KEYCODE_DPAD_DOWN: return vers(0, 1);
            case KeyEvent.KEYCODE_DPAD_LEFT: case KeyEvent.KEYCODE_DPAD_RIGHT: { int s = k == KeyEvent.KEYCODE_DPAD_LEFT ? -1 : 1; Zone z = id(choix); if (clavier && z != null && z.curseur != null) { z.curseur.regle(Math.max(0, Math.min(1, z.valeur + s * .05f)), true); return true; } return vers(s, 0); }
            case KeyEvent.KEYCODE_MENU: { Zone z = id(choix); if (z != null && z.droit != null) z.droit.run(); return false; }
            case KeyEvent.KEYCODE_ENTER: case KeyEvent.KEYCODE_NUMPAD_ENTER: case KeyEvent.KEYCODE_SPACE: { Zone z = id(choix); if (clavier && z != null && z.clic != null) { z.clic.run(); return true; } return false; } }
        return false; }
    boolean suit(int s) { int n = zones.size(); if (n == 0) return false; int i = zones.indexOf(id(choix)); i = i < 0 ? (s > 0 ? 0 : n - 1) : (i + s + n) % n; choix = zones.get(i).id; clavier = true; return true; }
    /** La zone la plus proche dans une direction. */
    boolean vers(int dx, int dy) { Zone a = id(choix); if (a == null || !clavier) return suit(dx + dy > 0 ? 1 : -1); Zone m = null; float best = 1e9f; for (Zone z : zones) { if (z == a) continue; float x = z.r.centerX() - a.r.centerX(), y = z.r.centerY() - a.r.centerY(); float av = dx != 0 ? x * dx : y * dy, cote = Math.abs(dx != 0 ? y : x); if (dy != 0 && z.r.left < a.r.right && z.r.right > a.r.left) cote *= .2f; if (av < 6 || dx != 0 && cote > 20) continue; float q = av + cote * 2; if (q < best) { best = q; m = z; } } if (m == null) return false; choix = m.id; return true; }
}
