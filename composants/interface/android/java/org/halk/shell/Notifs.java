package org.halk.shell;
import android.app.*; import android.graphics.*; import android.service.notification.StatusBarNotification; import android.text.format.DateFormat; import android.view.KeyEvent; import java.util.*;
import static org.halk.shell.Applis.*;
/** Centre de notifications. */
final class Notifs extends Panneau {
    private static final int TOUT = 1, SILENCE = 2, PREMIERE = 100, PAS = 10; private float defile, contenu, vue;
    Notifs(Coeur m) { super(m, 368); }
    String nom() { return "Notifications"; }
    void ouvre() { super.ouvre(); defile = 0; }
    private static float hauteur(Ecoute.Carte n) { return 80 + (n.texte.isEmpty() ? -20 : 0) + (n.avance >= 0 ? 14 : 0) + (n.actions.isEmpty() ? 0 : 40); }
    float mesure(float max) { contenu = 0; for (Ecoute.Carte n : m.cartes) contenu += hauteur(n) + 8; float voulu = m.cartes.isEmpty() ? 190 : contenu; vue = Math.min(voulu, Math.max(88, max - 45 - 16 - 57)); defile = Math.max(0, Math.min(defile, contenu - vue)); return 45 + vue + 16 + 57; }
    void dessine(Canvas c, Style s) { s.ecrit(c, "Notifications", 21, 36, s.p14g); float y = h - 57;
        if (m.cartes.isEmpty()) { s.picto(c, "cloche", 36, l / 2 - 18, 109, s.second); s.centre(c, fr("Aucune notification", "No notifications"), l / 2, 171, s.p14, s.second); } else {
            String t = fr("Tout effacer", "Clear all"); float g = 351 - s.p12.measureText(t) - 26; s.controle(c, g, 17, 351, 45, 6); if (vif(TOUT)) s.plein(c, g + 1, 18, 350, 44, 5, s.ctl); if (anneau(TOUT)) s.anneau(c, g, 17, 351, 45, 6); s.ecrit(c, t, g + 13, 35, s.p12); zone(TOUT, g, 11, 351, 51, t, m::effaceTout);
            c.save(); c.clipRect(1, 47, l - 1, 45 + vue + 8); float k = 53 - defile; for (int i = 0; i < m.cartes.size(); i++) { Ecoute.Carte n = m.cartes.get(i); float b = k + hauteur(n); if (b > 47 && k < 45 + vue) carte(c, s, this, m, n, PREMIERE + i * PAS, 17, k, 351, 47, 45 + vue); k = b + 8; } c.restore();
            if (contenu > vue) { float p = vue * vue / contenu, a = 47 + (vue - p) * defile / (contenu - vue); s.plein(c, 358, a, 361, a + p, 1.5f, s.second); } }
        c.save(); c.clipRect(1, y, l - 1, h - 1); s.plein(c, 1, y - 20, l - 1, h - 1, 11, s.pied); c.restore(); s.ligne(c, 1, l - 1, y); if (anneau(SILENCE)) s.anneau(c, 14, y + 10, 354, y + 48, 6); s.picto(c, "silence", 20, 21, y + 19, s.texte); s.ecrit(c, fr("Ne pas déranger", "Do not disturb"), 53, y + 34, s.p14); boolean o = m.machine.silence; s.interrupteur(c, o, 307, y + 19); Zone z = zone(SILENCE, 11, y + 4, 357, y + 54, fr("Ne pas déranger", "Do not disturb"), () -> { m.machine.basculeSilence(); m.redessine(this); }); z.coche = o; }
    /** Une notification ; sert aussi a la carte qui apparait a sa reception. `haut`, `bas` : partie visible. */
    static void carte(Canvas c, Style s, Panneau p, Coeur m, Ecoute.Carte n, int i, float g, float h, float d, float haut, float bas) { float b = h + hauteur(n), y = h; boolean seule = p instanceof Carte; if (!seule) { s.controle(c, g, h, d, b, 8); if (p.vif(i)) s.plein(c, g + 1, h + 1, d - 1, b - 1, 7, s.ctl); if (p.anneau(i)) s.anneau(c, g + 2, h + 2, d - 2, b - 2, 6); }
        m.applis.dessine(c, s, n.appli, 16, g + 15, y + 13); String heure = DateFormat.getTimeFormat(m.c).format(new Date(n.quand)); boolean dessus = p.survol >= i && p.survol < i + PAS || p.clavier && p.choix >= i && p.choix < i + PAS || seule; float fin = d - 15;
        if (dessus && n.effacable) { if (p.vif(i + 1)) s.controle(c, d - 34, y + 7, d - 8, y + 33, 6); if (p.anneau(i + 1)) s.anneau(c, d - 34, y + 7, d - 8, y + 33, 6); s.picto(c, "croix", 16, d - 29, y + 12, s.second); fin = d - 40; } else { fin -= s.p12.measureText(heure); s.ecrit(c, heure, fin, y + 25, s.p12, s.second); }
        s.ecrit(c, Style.court(n.appli.nom, s.p12, fin - g - 50), g + 39, y + 25, s.p12, s.second); s.ecrit(c, Style.court(n.titre, s.p14g, d - g - 30), g + 15, y + 48, s.p14g); y += 48; if (!n.texte.isEmpty()) { y += 20; s.ecrit(c, Style.court(n.texte, s.p14, d - g - 30), g + 15, y, s.p14, s.second); }
        if (n.avance >= 0) { y += 14; s.plein(c, g + 15, y - 2, d - 15, y + 2, 2, s.ctl2); if (n.avance > 0) s.plein(c, g + 15, y - 2, g + 15 + (d - g - 30) * n.avance, y + 2, 2, s.accent); }
        if (h >= haut - 60 && b <= bas + 60) { p.zone(i, g, Math.max(h, haut), d, Math.min(b, bas), n.appli.nom + ", " + n.titre + ", " + n.texte, () -> m.ouvreNotif(n), null); if (n.effacable) p.zone(i + 1, d - 41, h, d - 1, h + 40, fr("Effacer", "Dismiss"), () -> m.efface(n)); }
        float x = g + 15; for (int k = 0; k < n.actions.size(); k++) { int j = i + 2 + k; Notification.Action a = n.actions.get(k); String t = Style.court(a.title.toString(), s.p12, 110); float w = s.p12.measureText(t) + 24; if (x + w > d - 10) break; s.controle(c, x, b - 44, x + w, b - 14, 6); if (p.vif(j)) s.plein(c, x + 1, b - 43, x + w - 1, b - 15, 5, s.ctl); if (p.anneau(j)) s.anneau(c, x, b - 44, x + w, b - 14, 6); s.ecrit(c, t, x + 12, b - 25, s.p12); p.zone(j, x, b - 49, x + w, b - 9, t, () -> m.action(n, a)); x += w + 8; } }
    static float hauteurDe(Ecoute.Carte n) { return hauteur(n); }
    boolean defile(int n) { float a = defile; defile = Math.max(0, Math.min(contenu - vue, defile + n * 88)); return a != defile; }
    boolean touche(KeyEvent e) { if (e.getKeyCode() == KeyEvent.KEYCODE_FORWARD_DEL || e.getKeyCode() == KeyEvent.KEYCODE_DEL) { int i = (choix - PREMIERE) / PAS; if (clavier && choix >= PREMIERE && i < m.cartes.size() && m.cartes.get(i).effacable) m.efface(m.cartes.get(i)); return false; } if (e.getKeyCode() == KeyEvent.KEYCODE_PAGE_DOWN) return defile(3); if (e.getKeyCode() == KeyEvent.KEYCODE_PAGE_UP) return defile(-3); boolean r = super.touche(e); if (!r && e.getKeyCode() == KeyEvent.KEYCODE_DPAD_DOWN) return defile(1); return r; }
}
