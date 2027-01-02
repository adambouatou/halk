package com.android.server.wm;
import android.app.*; import android.content.*; import android.os.*; import android.provider.Settings; import android.graphics.Rect; import android.os.Binder; import android.util.Slog; import android.util.SparseArray; import android.view.SurfaceControl;
/** Fenetres a la souris : deplacer depuis le plein ecran, ranger contre un bord, tirer un cote ou un coin. Appele par le gestionnaire de fenetres d'Android (voir corriger.py), toujours avec son verrou. Une erreur ici est notee et laisse Android faire seul. */
public final class HalkServeur {
    private static final int LARGE = 320, HAUT = 200, COIN = 18, RIEN = 0, PLEIN = 1, GAUCHE = 2, DROITE = 3;
    /** Fenetres rangees contre un bord : [0] leur place d'avant, [1] la place rangee. */
    private static final SparseArray<Rect[]> rangees = new SparseArray<>();
    private static SurfaceControl apercu; private static int ou; private static final Rect depart = new Rect();
    private static float e(DisplayContent d) { return Math.max(1, d.getDisplayMetrics().density); }
    private static Rect zone(Task t) { Rect z = new Rect(); t.getDisplayContent().getStableRect(z); return z; }
    private static Rect cote(Rect z, int q) { int m = (z.left + z.right) / 2; return q == PLEIN ? new Rect(z) : q == GAUCHE ? new Rect(z.left, z.top, m, z.bottom) : new Rect(m, z.top, z.right, z.bottom); }
    /** La barre de titre est prise. Une fenetre agrandie ou rangee reprend d'abord sa taille, sous le pointeur. */
    static void saisit(WindowState w, float x, float y) { ou = RIEN; if (w == null) return; Task t = w.getTask(); if (t == null) return; long id = Binder.clearCallingIdentity();
        try { Rect z = zone(t), b = new Rect(t.getBounds()); Rect[] a = rangees.get(t.mTaskId); boolean libre = t.inFreeformWindowingMode(), rangee = libre && (b.equals(cote(z, GAUCHE)) || b.equals(cote(z, DROITE)) || b.equals(z)); rangees.remove(t.mTaskId);
            if (!libre && !t.supportsFreeform() || libre && !rangee) { depart.set(b); return; }
            Rect v = a != null ? a[0] : !libre ? t.mLastNonFullscreenBounds : null; int l = v == null ? 0 : v.width(), h = v == null ? 0 : v.height();
            if (l <= 0 || h <= 0 || l >= z.width() && h >= z.height()) { l = z.width() * 72 / 100; h = z.height() * 78 / 100; } l = Math.min(l, z.width()); h = Math.min(h, z.height());
            // les trois boutons restent a droite du pointeur
            int g = Math.round(x - (x - b.left) / Math.max(1, b.width()) * l), marge = Math.round(150 * e(t.getDisplayContent())); g = Math.max(g, Math.round(x) - l + marge); int haut = Math.max(z.top, b.top); Rect n = new Rect(g, haut, g + l, haut + h);
            if (!libre) t.setWindowingMode(WindowConfiguration.WINDOWING_MODE_FREEFORM); t.resize(n, 2, false); depart.set(t.getBounds()); Slog.i("HALK", "FENETRE rendue " + t.mTaskId + " " + depart);
        } catch (RuntimeException x0) { Slog.e("HALK", "ECHEC saisie", x0); } finally { Binder.restoreCallingIdentity(id); } }
    /** Cotes tires : 1 gauche, 2 droite, 4 haut, 8 bas. Pres d'un angle, les deux. */
    static int bords(Rect b, float x, float y, DisplayContent d) { int c = 0, k = Math.round(COIN * e(d)); if (x < b.left) c |= 1; else if (x >= b.right) c |= 2; if (y < b.top) c |= 4; else if (y >= b.bottom) c |= 8; if (c == 0) return 0;
        if ((c & 12) == 0) c |= y < b.top + k ? 4 : y >= b.bottom - k ? 8 : 0; if ((c & 3) == 0) c |= x < b.left + k ? 1 : x >= b.right - k ? 2 : 0; return c; }
    static void commence(TaskPositioner p, Rect b) { try { int c = bords(b, p.mStartDragX, p.mStartDragY, p.mDisplayContent); p.mCtrlType = c; float e = e(p.mDisplayContent); p.mMinVisibleWidth = Math.round(LARGE * e); p.mMinVisibleHeight = Math.round(HAUT * e); } catch (RuntimeException x) { Slog.e("HALK", "ECHEC bord", x); } }
    static int fleche(Rect b, int x, int y, DisplayContent d) { int c = bords(b, x, y, d); return c == 0 ? 1 : c == 1 || c == 2 ? 0x3f6 : c == 4 || c == 8 ? 0x3f7 : c == 5 || c == 10 ? 0x3f9 : 0x3f8; }
    /** Un cote tire s'arrete au bord de l'ecran et a la barre des taches. */
    static float borneX(TaskPositioner p, float x) { Rect z = zone(p.mTask); return Math.max(z.left, Math.min(z.right, x)); }
    static float borneY(TaskPositioner p, float y) { Rect z = zone(p.mTask); return Math.max(z.top, Math.min(z.bottom, y)); }
    /** La fenetre suit le pointeur. Elle peut depasser a gauche, a droite et en bas, mais sa barre de titre reste toujours attrapable. */
    static void bouge(TaskPositioner p, int x, int y, Rect z) { Rect o = p.mWindowOriginalBounds, b = p.mWindowDragBounds; float e = e(p.mDisplayContent); int g = o.left + Math.round(x - p.mStartDragX), h = o.top + Math.round(y - p.mStartDragY), reste = Math.round(160 * e), barre = Math.round(36 * e);
        b.set(o); b.offsetTo(Math.max(z.left - o.width() + reste, Math.min(z.right - Math.round(60 * e), g)), Math.max(z.top, Math.min(z.bottom - barre, h)));
        boolean loin = Math.hypot(x - p.mStartDragX, y - p.mStartDragY) > 24 * e; int q = !loin || !p.mTask.supportsFreeform() ? RIEN : x <= z.left + 2 ? GAUCHE : x >= z.right - 3 ? DROITE : y <= z.top + 2 ? PLEIN : RIEN; if (q != ou) { ou = q; montre(p, z); } }
    private static void montre(TaskPositioner p, Rect z) { try { cache(); if (ou == RIEN) return; Rect r = cote(z, ou); r.inset(6, 6); SurfaceControl.Transaction t = new SurfaceControl.Transaction(); apercu = new SurfaceControl.Builder().setName("HALK apercu").setColorLayer().setParent(p.mTask.getParent().getSurfaceControl()).setHidden(true).build();
            t.setColor(apercu, new float[]{.30f, .62f, 1f}).setAlpha(apercu, .34f).setPosition(apercu, r.left, r.top).setWindowCrop(apercu, r.width(), r.height()).setRelativeLayer(apercu, p.mTask.getSurfaceControl(), -1).setVisibility(apercu, true).apply(); t.close(); } catch (RuntimeException x) { Slog.e("HALK", "ECHEC apercu", x); } }
    private static void cache() { if (apercu == null) return; SurfaceControl s = apercu; apercu = null; SurfaceControl.Transaction t = new SurfaceControl.Transaction(); t.remove(s).apply(); t.close(); }
    /** Previent l'interface HALK (Alt+Tab, aide du clavier). Faux sur l'ecran verrouille ou si elle n'est pas prete : Android fait alors comme d'habitude. */
    public static boolean annonce(Context c, String a) { long id = Binder.clearCallingIdentity(); try { android.content.ContentResolver r = c.getContentResolver(); int n = Settings.Global.getInt(r, "halk_panneaux", -1); if (n < 0 || n != Settings.Global.getInt(r, Settings.Global.BOOT_COUNT, -2) || c.getSystemService(KeyguardManager.class).isKeyguardLocked()) return false; new Handler(Looper.getMainLooper()).post(() -> c.sendBroadcastAsUser(new Intent(a).setPackage("org.halk.shell").addFlags(Intent.FLAG_RECEIVER_REGISTERED_ONLY | Intent.FLAG_RECEIVER_FOREGROUND), UserHandle.SYSTEM)); return true; } catch (RuntimeException x) { Slog.e("HALK", "ECHEC annonce", x); return false; } finally { Binder.restoreCallingIdentity(id); } }
    /** La souris est relachee. */
    static void pose(TaskPositioner p) { int q = ou; ou = RIEN; long id = Binder.clearCallingIdentity(); try { cache(); Task t = p.mTask; if (q == RIEN || t == null || p.mCtrlType != 0) return; Rect o = new Rect(depart), z = zone(t), r = cote(z, q);
            if (q == PLEIN) { t.setWindowingMode(WindowConfiguration.WINDOWING_MODE_FULLSCREEN); t.setBounds(null); t.mLastNonFullscreenBounds = o; } else { t.resize(r, 2, false); rangees.put(t.mTaskId, new Rect[]{o, r}); } Slog.i("HALK", "FENETRE rangee " + q + " " + t.mTaskId);
        } catch (RuntimeException x) { Slog.e("HALK", "ECHEC rangement", x); } finally { Binder.restoreCallingIdentity(id); } }
}
