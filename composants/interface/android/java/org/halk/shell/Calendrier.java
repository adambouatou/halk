package org.halk.shell;
import android.app.AlarmManager; import android.graphics.*; import android.text.format.DateFormat; import android.view.KeyEvent; import java.text.SimpleDateFormat; import java.util.*;
import static org.halk.shell.Applis.*;
/** L'heure, la date et le mois. Ouvert par le bouton de l'heure ; les notifications ont leur propre centre. */
final class Calendrier extends Panneau {
    private static final int AVANT = 1, APRES = 2, MOIS = 3, ALARMES = 4, REGLAGES = 5; private int decalage; private boolean serre; private float rang;
    Calendrier(Coeur m) { super(m, 368); }
    private static String date(String modele, Date d) { return new SimpleDateFormat(DateFormat.getBestDateTimePattern(Locale.getDefault(), modele), Locale.getDefault()).format(d); }
    String nom() { return fr("Calendrier", "Calendar") + ", " + date("EEEEdMMMMyyyy", new Date()); }
    void ouvre() { super.ouvre(); decalage = 0; }
    private float tete() { return serre ? 62 : 95; }
    /** Six rangs toujours : la hauteur ne change pas d'un mois a l'autre. */
    float mesure(float max) { serre = max < 420; float fixe = tete() + 77 + 8 + 57; rang = Math.max(24, Math.min(34, (float) Math.floor((max - fixe) / 6))); return fixe + 6 * rang; }
    void dessine(Canvas c, Style s) { Date n = new Date(); String heure = DateFormat.getTimeFormat(m.c).format(n), jour = date("EEEEdMMMMyyyy", n); float y = tete();
        if (serre) { s.ecrit(c, heure, 21, 43, s.p32); float g = 21 + s.p32.measureText(heure) + 14; s.ecrit(c, Style.court(jour, s.p13, l - 21 - g), g, 42, s.p13, s.second); } else { s.ecrit(c, heure, 21, 50, s.p32); s.ecrit(c, Style.court(jour, s.p14, l - 42), 21, 76, s.p14, s.second); } s.ligne(c, 1, l - 1, y);
        Calendar k = Calendar.getInstance(); int annee = k.get(Calendar.YEAR), mois = k.get(Calendar.MONTH), aujourdhui = k.get(Calendar.DAY_OF_MONTH); k.set(Calendar.DAY_OF_MONTH, 1); k.add(Calendar.MONTH, decalage); boolean ici = k.get(Calendar.YEAR) == annee && k.get(Calendar.MONTH) == mois;
        String t = date("LLLLyyyy", k.getTime()); t = t.substring(0, t.offsetByCodePoints(0, 1)).toUpperCase(Locale.getDefault()) + t.substring(t.offsetByCodePoints(0, 1)); if (vif(MOIS)) s.plein(c, 11, y + 10, 29 + s.p14g.measureText(t), y + 46, 6, s.ctl); if (anneau(MOIS)) s.anneau(c, 13, y + 12, 27 + s.p14g.measureText(t), y + 44, 6); s.ecrit(c, t, 21, y + 33, s.p14g); zone(MOIS, 11, y + 8, 257, y + 48, t + fr(", revenir à aujourd’hui", ", back to today"), () -> va(-decalage));
        fleche(c, s, AVANT, "gauche", fr("Mois précédent", "Previous month"), 267, y + 8, -1); fleche(c, s, APRES, "droite", fr("Mois suivant", "Next month"), 311, y + 8, 1);
        float P = (l - 34) / 7, x0 = 17; int premier = k.getFirstDayOfWeek(); Calendar j = (Calendar) k.clone(); SimpleDateFormat f = new SimpleDateFormat("EEEEE", Locale.getDefault()); for (int i = 0; i < 7; i++) { j.set(Calendar.DAY_OF_WEEK, (premier - 1 + i) % 7 + 1); s.centre(c, f.format(j.getTime()).toUpperCase(Locale.getDefault()), x0 + (i + .5f) * P, y + 67, s.p12, s.second); }
        int d = (k.get(Calendar.DAY_OF_WEEK) - premier + 7) % 7, fin = k.getActualMaximum(Calendar.DAY_OF_MONTH); float r = Math.min(15, rang / 2 - 1); for (int i = 1; i <= fin; i++, d++) { float x = x0 + (d % 7 + .5f) * P, h = y + 77 + (d / 7 + .5f) * rang; boolean a = ici && i == aujourdhui; if (a) s.actif(c, x - r, h - r, x + r, h + r, r); s.centre(c, String.format(Locale.getDefault(), "%d", i), x, h + 5, a ? s.p14g : s.p14, a ? s.surAccent : s.texte); }
        y = h - 57; c.save(); c.clipRect(1, y, l - 1, h - 1); s.plein(c, 1, y - 20, l - 1, h - 1, 11, s.pied); c.restore(); s.ligne(c, 1, l - 1, y); if (vif(ALARMES)) s.plein(c, 11, y + 9, 301, y + 49, 8, s.ctl); if (anneau(ALARMES)) s.anneau(c, 13, y + 11, 299, y + 47, 6);
        AlarmManager q = m.c.getSystemService(AlarmManager.class); AlarmManager.AlarmClockInfo a = q == null ? null : q.getNextAlarmClock(); String b = a == null ? fr("Aucune alarme", "No alarm") : fr("Alarme : ", "Alarm: ") + date("EEE", new Date(a.getTriggerTime())) + " " + DateFormat.getTimeFormat(m.c).format(new Date(a.getTriggerTime())); s.picto(c, "alarme", 20, 21, y + 19, s.texte); s.ecrit(c, Style.court(b, s.p14, 240), 53, y + 34, s.p14); zone(ALARMES, 11, y + 9, 301, y + 49, b, () -> m.reglages("android.intent.action.SHOW_ALARMS"));
        if (vif(REGLAGES)) s.controle(c, 311, y + 9, 351, y + 49, 8); if (anneau(REGLAGES)) s.anneau(c, 313, y + 11, 349, y + 47, 6); s.picto(c, "reglages", 20, 321, y + 19, s.texte); zone(REGLAGES, 311, y + 9, 351, y + 49, fr("Réglages de la date et de l’heure", "Date and time settings"), () -> m.reglages("android.settings.DATE_SETTINGS")); }
    private void fleche(Canvas c, Style s, int i, String p, String n, float x, float y, int pas) { if (vif(i)) s.controle(c, x, y, x + 40, y + 40, 8); if (anneau(i)) s.anneau(c, x + 2, y + 2, x + 38, y + 38, 6); s.picto(c, p, 20, x + 10, y + 10, s.texte); zone(i, x, y, x + 40, y + 40, n, () -> va(pas)); }
    private void va(int n) { decalage = Math.max(-1200, Math.min(1200, decalage + n)); m.redessine(this); }
    boolean defile(int n) { decalage = Math.max(-1200, Math.min(1200, decalage + (n > 0 ? 1 : -1))); return true; }
    boolean touche(KeyEvent e) { if (e.getKeyCode() == KeyEvent.KEYCODE_PAGE_DOWN) return defile(1); if (e.getKeyCode() == KeyEvent.KEYCODE_PAGE_UP) return defile(-1); if (e.getKeyCode() == KeyEvent.KEYCODE_MOVE_HOME) { decalage = 0; return true; } return super.touche(e); }
}
