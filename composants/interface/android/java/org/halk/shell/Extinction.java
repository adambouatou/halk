package org.halk.shell;
import android.graphics.*; import android.view.KeyEvent;
import static org.halk.shell.Applis.fr;
/** Eteindre, redemarrer, veille, verrouiller. Jamais montre sur l'ecran verrouille : la, le menu d'Android reste en place. */
final class Extinction extends Panneau {
    private static final int ETEINDRE = 1, REDEMARRER = 2, VEILLE = 3, VERROUILLER = 4, ANNULER = 5; /** L'anneau du clavier n'apparait qu'apres la premiere touche. */ private boolean touches;
    Extinction(Coeur m) { super(m, 500); }
    String nom() { return fr("Éteindre l’ordinateur ?", "Turn off the computer?"); }
    void ouvre() { super.ouvre(); choix = ETEINDRE; clavier = true; touches = false; }
    float mesure(float max) { return 305; }
    private String ouvertes() { int n = m.ouvertes(); return n == 0 ? fr("Aucune application n’est ouverte.", "No application is open.") : n == 1 ? fr("Une application est encore ouverte.", "One application is still open.") : fr(n + " applications sont encore ouvertes.", n + " applications are still open."); }
    void dessine(Canvas c, Style s) { s.ecrit(c, nom(), 24, 45, s.p20g); s.ecrit(c, ouvertes(), 24, 73, s.p14, s.second);
        bouton(c, s, ETEINDRE, "eteindre", fr("Éteindre", "Power off"), 24, m::arrete); bouton(c, s, REDEMARRER, "redemarrer", fr("Redémarrer", "Restart"), 140, m::redemarre); bouton(c, s, VEILLE, "veille", fr("Veille", "Sleep"), 256, m::veille); bouton(c, s, VERROUILLER, "verrou", fr("Verrouiller", "Lock"), 372, m::verrouille);
        c.save(); c.clipRect(1, 244, l - 1, h - 1); s.plein(c, 1, 224, l - 1, h - 1, 11, s.pied); c.restore(); s.ligne(c, 1, l - 1, 244); if (vif(ANNULER)) s.lumiere(c, 356, 259, 476, 291, 6); else s.controle(c, 356, 259, 476, 291, 6); if (touches && anneau(ANNULER)) s.anneau(c, 356, 259, 476, 291, 6);
        s.centre(c, fr("Annuler", "Cancel"), 416, 280, s.p14, s.texte); zone(ANNULER, 356, 255, 476, 295, fr("Annuler", "Cancel"), m::ferme); }
    private void bouton(Canvas c, Style s, int i, String p, String n, float x, Runnable r) { boolean o = i == ETEINDRE; if (i == VEILLE && !m.dort()) { /* veille coupee : le bouton reste a sa place, eteint */ s.plein(c, x, 100, x + 104, 188, 12, s.pied); s.picto(c, p, 34, x + 35, 127, s.second & 0xFFFFFF | 0x66000000); s.centre(c, n, x + 52, 212, s.p14, s.second & 0xFFFFFF | 0x80000000); return; } if (o) s.actif(c, x, 100, x + 104, 188, 12); else s.controle(c, x, 100, x + 104, 188, 12); if (vif(i) && (touches || !clavier)) s.plein(c, x + 1, 101, x + 103, 187, 11, o ? 0x26FFFFFF : s.ctl); if (touches && anneau(i)) s.anneau(c, x, 100, x + 104, 188, 12);
        s.picto(c, p, 34, x + 35, 127, o ? s.surAccent : s.texte); s.centre(c, n, x + 52, 212, o ? s.p14g : s.p14, s.texte); zone(i, x, 100, x + 104, 218, n, r); }
    boolean touche(KeyEvent e) { boolean avant = touches; touches = true; return super.touche(e) | !avant; }
}
