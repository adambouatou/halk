package org.halk.shell;
import android.graphics.*; import java.util.*;
import static org.halk.shell.Applis.fr;
/** Acces rapide : reseau, son, luminosite, session. Un bouton sans effet sur la machine n'apparait pas. */
final class Rapide extends Panneau {
    private static final int WIFI = 1, BT = 2, AVION = 3, NUIT = 4, ECO = 5, CAPTURE = 6, FILAIRE = 7, SON = 20, LUMIERE = 21, PROFIL = 30, VERROU = 31, ETEINDRE = 32; final Machine q; private int[] boutons = {};
    Rapide(Coeur m) { super(m, 368); q = m.machine; }
    String nom() { return fr("Accès rapide", "Quick access"); }
    private int[] boutons() { int[] r = new int[7]; int n = 0; if (q.wifi) r[n++] = WIFI; if (q.filaire && n < 1) r[n++] = FILAIRE; if (q.bluetooth) r[n++] = BT; if (q.wifi || q.bluetooth) r[n++] = AVION; r[n++] = NUIT; if (q.batterie) r[n++] = ECO; r[n++] = CAPTURE; return Arrays.copyOf(r, n); }
    void ouvre() { super.ouvre(); q.lit(); }
    float mesure(float max) { boutons = boutons(); int c = 1 + (q.reglable ? 1 : 0); return 21 + (boutons.length + 2) / 3 * 89 - 14 + 14 + c * 40 + 12 + 57; }
    void dessine(Canvas c, Style s) { float y = 21, L = 102, P = 112; for (int i = 0; i < boutons.length; i++) { float x = 21 + i % 3 * P; y = 21 + i / 3 * 89; bouton(c, s, boutons[i], x, y, x + L); }
        y += 75 + 14; curseur(c, s, SON, q.muet || q.son < .01f ? "son_coupe" : q.son < .34f ? "son_faible" : q.son < .67f ? "son_moyen" : "son", fr("Volume", "Volume"), q.muet ? 0 : q.son, y, q::regleSon); y += 40; if (q.reglable) { curseur(c, s, LUMIERE, "soleil", fr("Luminosité", "Brightness"), q.lumiere, y, q::regleLumiere); y += 40; }
        y = h - 57; c.save(); c.clipRect(1, y, l - 1, h - 1); s.plein(c, 1, y - 20, l - 1, h - 1, 11, s.pied); c.restore(); s.ligne(c, 1, l - 1, y); String n = q.profil; s.actif(c, 21, y + 13, 53, y + 45, 16); s.centre(c, n.isEmpty() ? "H" : n.substring(0, n.offsetByCodePoints(0, 1)).toUpperCase(), 37, y + 34, s.p14g, s.surAccent); s.ecrit(c, Style.court(n, s.p14, 190), 65, y + 34, s.p14);
        rond(c, s, VERROU, "verrou", fr("Verrouiller", "Lock"), 263, y + 9, m::verrouille); rond(c, s, ETEINDRE, "eteindre", fr("Éteindre", "Power off"), 307, y + 9, m::eteint); }
    private void rond(Canvas c, Style s, int i, String p, String n, float x, float y, Runnable r) { if (vif(i)) s.controle(c, x, y, x + 40, y + 40, 8); if (anneau(i)) s.anneau(c, x + 2, y + 2, x + 38, y + 38, 6); s.picto(c, p, 20, x + 10, y + 10, s.texte); zone(i, x, y, x + 40, y + 40, n, r); }
    private void curseur(Canvas c, Style s, int i, String p, String n, float v, float y, Curseur r) { if (anneau(i)) s.anneau(c, 18, y + 4, 350, y + 36, 6); s.curseur(c, p, v, 21, 347, y + 20); Zone z = zone(i, 21, y, 347, y + 40, n, null); z.valeur = v; z.curseur = (w, f) -> { r.regle(w, f); m.redessine(this); }; }
    private void bouton(Canvas c, Style s, int b, float x, float y, float d) { String p, n; boolean o = false; Runnable r, w = null;
        switch (b) { case WIFI: o = q.wifiMarche; p = o ? q.pictoWifi() : "wifi_coupe"; n = q.nomWifi(); r = q::basculeWifi; w = () -> m.reglages("android.settings.WIFI_SETTINGS"); break; case FILAIRE: o = q.reseau; p = o ? "filaire" : "sans_reseau"; n = fr("Réseau filaire", "Wired"); r = () -> m.reglages("android.settings.WIRELESS_SETTINGS"); break;
            case BT: o = q.btMarche; p = "bluetooth"; n = "Bluetooth"; r = q::basculeBluetooth; w = () -> m.reglages("android.settings.BLUETOOTH_SETTINGS"); break; case AVION: o = q.avion; p = "avion"; n = fr("Mode avion", "Airplane mode"); r = q::basculeAvion; break; case NUIT: o = !m.style.clair; p = "nuit"; n = fr("Mode nuit", "Dark mode"); r = m::basculeTheme; break;
            case ECO: o = q.eco; p = "eco"; n = fr("Économie", "Battery saver"); r = q::basculeEco; w = () -> m.reglages("android.settings.BATTERY_SAVER_SETTINGS"); break; default: p = "capture"; n = fr("Capture", "Screenshot"); r = m::capture; }
        if (o) s.actif(c, x, y, d, y + 52, 8); else s.controle(c, x, y, d, y + 52, 8); if (vif(b)) s.plein(c, x + 1, y + 1, d - 1, y + 51, 7, o ? 0x26FFFFFF : s.ctl); if (anneau(b)) s.anneau(c, x, y, d, y + 52, 8); s.picto(c, p, 22, (x + d) / 2 - 11, y + 15, o ? s.surAccent : s.texte); s.centre(c, Style.court(n, s.p12, d - x + 6), (x + d) / 2, y + 71, s.p12, s.texte); boolean e = o;
        Zone z = zone(b, x, y, d, y + 75, n, () -> { r.run(); m.redessine(this); }, w); if (b != CAPTURE && b != FILAIRE) z.coche = e; }
}
