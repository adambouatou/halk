package org.halk.shell;
import android.app.*; import android.content.*; import android.os.*; import android.service.notification.*; import android.util.Log; import java.util.*;
/** Recoit les notifications d'Android et les prepare pour l'affichage. Rien n'est enregistre. */
public final class Ecoute extends NotificationListenerService {
    static final class Carte { String cle, groupe; Applis.Appli appli; String titre = "", texte = ""; long quand; boolean effacable; float avance = -1; PendingIntent ouvre; boolean ferme; List<Notification.Action> actions = new ArrayList<>(); }
    static Ecoute moi; final Coeur m; Ecoute(Coeur m) { this.m = m; }
    void demarre() { moi = this; try { registerAsSystemService(m.c, new ComponentName(m.c, Ecoute.class), UserHandle.myUserId()); } catch (RemoteException | RuntimeException e) { Log.e(Coeur.T, "ECHEC notifications", e); } }
    @Override public void onListenerConnected() { Log.i(Coeur.T, "NOTIFICATIONS reliees"); refait(null); }
    @Override public void onNotificationPosted(StatusBarNotification n, RankingMap r) { refait(n); }
    @Override public void onNotificationRemoved(StatusBarNotification n, RankingMap r) { refait(null); }
    @Override public void onNotificationRankingUpdate(RankingMap r) {}
    private void refait(StatusBarNotification nouvelle) { StatusBarNotification[] t; RankingMap r; try { t = getActiveNotifications(); r = getCurrentRanking(); } catch (RuntimeException e) { Log.w(Coeur.T, "notifications", e); return; } if (t == null) return;
        // le resume d'un groupe n'est montre que s'il est seul
        Map<String, Integer> enfants = new HashMap<>(); for (StatusBarNotification s : t) if (s.isGroup() && !s.getNotification().isGroupSummary()) enfants.merge(s.getGroupKey(), 1, Integer::sum);
        List<Carte> l = new ArrayList<>(); Carte neuve = null; Ranking k = new Ranking(); for (StatusBarNotification s : t) { if (s.getNotification().isGroupSummary() && enfants.containsKey(s.getGroupKey())) continue; Carte c = carte(s); if (c.titre.isEmpty() && c.texte.isEmpty()) continue; l.add(c);
            if (nouvelle != null && s.getKey().equals(nouvelle.getKey()) && r.getRanking(s.getKey(), k) && k.getImportance() >= NotificationManager.IMPORTANCE_DEFAULT && k.matchesInterruptionFilter() && k.getLockscreenVisibilityOverride() != Notification.VISIBILITY_SECRET && (s.getNotification().flags & Notification.FLAG_ONLY_ALERT_ONCE) == 0 && !s.isOngoing()) neuve = c; }
        l.sort((a, b) -> Long.compare(b.quand, a.quand)); Carte q = neuve; m.poste(() -> m.notifications(l, q)); }
    private static String mot(CharSequence s) { return s == null ? "" : s.toString().replaceAll("\\s+", " ").trim(); }
    private Carte carte(StatusBarNotification s) { Notification n = s.getNotification(); Bundle e = n.extras; Carte c = new Carte(); c.cle = s.getKey(); c.appli = m.applis.de(s.getPackageName()); c.titre = mot(e.getCharSequence(Notification.EXTRA_TITLE)); c.texte = mot(e.getCharSequence(Notification.EXTRA_TEXT)); if (c.texte.isEmpty()) c.texte = mot(e.getCharSequence(Notification.EXTRA_BIG_TEXT)); if (c.titre.isEmpty()) { c.titre = c.texte; c.texte = ""; } c.quand = n.when > 0 ? n.when : s.getPostTime(); c.effacable = s.isClearable(); c.ouvre = n.contentIntent; c.ferme = (n.flags & Notification.FLAG_AUTO_CANCEL) != 0;
        int max = e.getInt(Notification.EXTRA_PROGRESS_MAX); if (max > 0 && !e.getBoolean(Notification.EXTRA_PROGRESS_INDETERMINATE)) c.avance = Math.max(0, Math.min(1, e.getInt(Notification.EXTRA_PROGRESS) / (float) max)); if (n.actions != null) for (Notification.Action a : n.actions) if (a != null && a.title != null && a.actionIntent != null && (a.getRemoteInputs() == null || a.getRemoteInputs().length == 0) && c.actions.size() < 3) c.actions.add(a); return c; }
    void efface(String cle) { try { cancelNotification(cle); } catch (RuntimeException e) { Log.w(Coeur.T, "effacer", e); } }
    void effaceTout() { try { cancelAllNotifications(); } catch (RuntimeException e) { Log.w(Coeur.T, "effacer", e); } }
}
