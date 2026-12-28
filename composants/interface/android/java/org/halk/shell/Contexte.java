package org.halk.shell;
import android.graphics.*; import java.util.*;
/** Petit menu du clic droit. */
final class Contexte extends Panneau {
    static final class Choix { final String picto, nom; final Runnable r; Choix(String p, String n, Runnable r) { picto = p; nom = n; this.r = r; } }
    List<Choix> l2 = new ArrayList<>(); String titre = ""; Contexte(Coeur m) { super(m, 264); }
    String nom() { return titre; }
    float mesure(float max) { return 16 + l2.size() * 40; }
    void dessine(Canvas c, Style s) { for (int i = 0; i < l2.size(); i++) { Choix o = l2.get(i); float y = 8 + i * 40; if (vif(i)) s.controle(c, 8, y + 1, l - 8, y + 39, 6); if (anneau(i)) s.anneau(c, 10, y + 3, l - 10, y + 37, 5); s.picto(c, o.picto, 20, 20, y + 10, s.texte); s.ecrit(c, Style.court(o.nom, s.p14, l - 70), 52, y + 25, s.p14); zone(i, 8, y, l - 8, y + 40, o.nom, () -> { m.ferme(); o.r.run(); }); } }
}
