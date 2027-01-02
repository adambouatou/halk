package org.halk.shell;
import android.app.ActivityManager; import android.graphics.*; import android.view.KeyEvent; import java.util.*;
import static org.halk.shell.Applis.fr;
/** Alt+Tab : les fenetres ouvertes, de la plus recente a la plus ancienne. Sans vignettes : elles prendraient la memoire d'une application entiere. */
final class Tour extends Panneau {
    static final int LARGE = 112, HAUT = 112, RANGEE = 6; final List<Object[]> fenetres = new ArrayList<>(); // application, tache
    Tour(Coeur m) { super(m, RANGEE * LARGE + 24); }
    String nom() { return fr("Fenêtres ouvertes", "Open windows"); }
    void lit(List<ActivityManager.RunningTaskInfo> l) { fenetres.clear(); for (ActivityManager.RunningTaskInfo t : l) { if (t.baseActivity == null || t.getActivityType() != android.app.WindowConfiguration.ACTIVITY_TYPE_STANDARD) continue; fenetres.add(new Object[]{m.applis.de(t.baseActivity.getPackageName()), t.taskId}); if (fenetres.size() == 3 * RANGEE) break; } super.l = Math.max(2, Math.min(RANGEE, fenetres.size())) * LARGE + 24; }
    void ouvre() { super.ouvre(); clavier = true; choix = fenetres.size() > 1 ? 2 : 1; }
    float mesure(float max) { return Math.max(1, (fenetres.size() + RANGEE - 1) / RANGEE) * HAUT + 24; }
    void dessine(Canvas c, Style s) { if (fenetres.isEmpty()) { s.centre(c, fr("Aucune fenêtre ouverte", "No open window"), l / 2, h / 2 + 5, s.p14, s.second); return; }
        for (int i = 0; i < fenetres.size(); i++) { Applis.Appli a = (Applis.Appli) fenetres.get(i)[0]; int t = (Integer) fenetres.get(i)[1]; float x = 12 + i % RANGEE * LARGE, y = 12 + i / RANGEE * HAUT; if (i + 1 == choix) s.lumiere(c, x + 4, y + 4, x + LARGE - 4, y + HAUT - 4, 8); else if (i + 1 == survol) s.plein(c, x + 4, y + 4, x + LARGE - 4, y + HAUT - 4, 8, s.ctl); if (i + 1 == choix) s.anneau(c, x + 4, y + 4, x + LARGE - 4, y + HAUT - 4, 8);
            m.applis.dessine(c, s, a, 44, x + (LARGE - 44) / 2f, y + 18); String n = Style.court(a.nom, s.p12, LARGE - 20); s.centre(c, n, x + LARGE / 2f, y + 88, s.p12, s.texte); zone(i + 1, x + 4, y + 4, x + LARGE - 4, y + HAUT - 4, a.nom, () -> m.devant(t)); } }
    void suivante(int s) { if (fenetres.isEmpty()) return; choix = (choix - 1 + s + fenetres.size()) % fenetres.size() + 1; clavier = true; }
    /** La souris deplace aussi le choix. */
    boolean survole(float x, float y) { Zone z = sous(x, y); if (z == null || z.id == choix) return false; choix = survol = z.id; clavier = true; return true; }
    boolean touche(KeyEvent e) { int k = e.getKeyCode(); if (k == KeyEvent.KEYCODE_TAB) { suivante(e.isShiftPressed() ? -1 : 1); return true; } if (k == KeyEvent.KEYCODE_DPAD_LEFT || k == KeyEvent.KEYCODE_DPAD_RIGHT) { suivante(k == KeyEvent.KEYCODE_DPAD_LEFT ? -1 : 1); return true; } return super.touche(e); }
    void valide() { Zone z = id(choix); if (z != null && z.clic != null) z.clic.run(); else m.ferme(); }
}
