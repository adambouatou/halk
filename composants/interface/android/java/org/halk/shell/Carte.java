package org.halk.shell;
import android.graphics.Canvas;
/** Notification qui vient d'arriver : une carte de verre en bas a droite, 5 secondes. */
final class Carte extends Panneau {
    Ecoute.Carte n; Carte(Coeur m) { super(m, 368); }
    String nom() { return Applis.fr("Nouvelle notification", "New notification"); }
    float mesure(float max) { return Notifs.hauteurDe(n) + 6; }
    void dessine(Canvas c, Style s) { Notifs.carte(c, s, this, m, n, 100, 5, 3, 363, 0, h); }
}
