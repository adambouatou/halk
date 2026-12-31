package org.halk.shell;
import android.graphics.*;
import static org.halk.shell.Applis.fr;
/** Curseur montre deux secondes au-dessus de la barre quand une touche de son est pressee. Il ne prend pas le clavier de l'application. */
final class Volume extends Panneau {
    private static final int SON = 1; final Machine q;
    Volume(Coeur m) { super(m, 300); q = m.machine; }
    String nom() { return fr("Volume", "Volume"); }
    float mesure(float max) { return 48; }
    void dessine(Canvas c, Style s) { float v = q.muet ? 0 : q.son; s.curseur(c, q.pictoSon(), v, 18, 246, 24); String t = String.valueOf(Math.round(v * 100)); s.ecrit(c, t, 282 - s.p14g.measureText(t), 29, s.p14g);
        Zone z = zone(SON, 18, 4, 246, 44, nom(), null); z.valeur = v; z.curseur = (w, f) -> { q.regleSon(w, f); m.prolongeVolume(); m.redessine(this); }; }
}
