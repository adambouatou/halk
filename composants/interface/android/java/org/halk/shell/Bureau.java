package org.halk.shell;
import android.app.*; import android.content.*; import android.graphics.*; import android.os.*; import android.text.format.DateFormat; import android.util.Log; import android.view.*; import java.util.*;
/** Le bureau : l'heure et la date sur le fond d'ecran. */
public final class Bureau extends Activity {
    static Heure heure; @Override protected void onCreate(Bundle b) { super.onCreate(b); Coeur.demarre(getApplicationContext()); Window w = getWindow(); w.addFlags(WindowManager.LayoutParams.FLAG_DRAWS_SYSTEM_BAR_BACKGROUNDS); w.setStatusBarColor(0); w.setNavigationBarColor(0); w.setStatusBarContrastEnforced(false); w.setNavigationBarContrastEnforced(false); w.setDecorFitsSystemWindows(false); heure = new Heure(this); setContentView(heure); }
    @Override protected void onDestroy() { if (heure != null && heure.getContext() == this) heure = null; super.onDestroy(); }
    @Override public void onBackPressed() {}
    @Override protected void onNewIntent(Intent i) { super.onNewIntent(i); if (Coeur.moi != null) Coeur.moi.ferme(); }
    @Override public void onTopResumedActivityChanged(boolean h) { super.onTopResumedActivityChanged(h); if (Coeur.moi != null) Coeur.moi.taches(); }
    static final class Heure extends View { private final Region vide = new Region(); String t = "", d = ""; boolean attente = !"1".equals(SystemProperties.get("sys.boot_completed")) ; private final boolean cache; // ordinateur protege par un code : rien n'est montre avant l'ecran de verrouillage
        // au demarrage, le bureau dessine lui-meme le fond : celui d'Android arrive plus tard
        Heure(Context c) { super(c); cache = attente && c.getSystemService(KeyguardManager.class).isDeviceSecure(); setImportantForAccessibility(IMPORTANT_FOR_ACCESSIBILITY_YES); setOnTouchListener((v, e) -> { if (e.getAction() == MotionEvent.ACTION_DOWN && e.isButtonPressed(MotionEvent.BUTTON_SECONDARY) && Coeur.moi != null) Coeur.moi.contexteBureau(e.getRawX(), e.getRawY()); return true; }); lit(); }
        private void suite() { if (!"1".equals(SystemProperties.get("sys.boot_completed"))) { postDelayed(this::suite, 5000); return; } postDelayed(() -> { attente = false; place(); invalidate(); }, 60000); }
        void lit() { Date n = new Date(); String a = DateFormat.getTimeFormat(getContext()).format(n), b = new java.text.SimpleDateFormat(DateFormat.getBestDateTimePattern(Locale.getDefault(), "EEEEdMMMM"), Locale.getDefault()).format(n); if (a.equals(t) && b.equals(d)) return; t = a; d = b; setContentDescription(a + ", " + b); place(); invalidate(); }
        /** Hors du texte, la fenetre est vide : Android n'a pas a la melanger au fond d'ecran. */
        void place() { Coeur m = Coeur.moi; if (m == null || m.style == null) return; float e = m.style.e; vide.set(0, 0, 8192, 8192); vide.op(Math.round(32 * e), Math.round(30 * e), Math.round((90 + Math.max(m.style.p84.measureText(t), m.style.p18.measureText(d))) * e), Math.round(200 * e), Region.Op.DIFFERENCE); if (attente) vide.setEmpty(); if (getParent() != null) getParent().requestTransparentRegion(this); }
        @Override public boolean gatherTransparentRegion(Region r) { if (r != null) r.set(vide); return false; }
        @Override protected void onAttachedToWindow() { super.onAttachedToWindow(); if (attente) suite(); place(); try { getContext().getSystemService(WallpaperManager.class).setWallpaperZoomOut(getWindowToken(), 1f); } catch (RuntimeException e) { Log.w(Coeur.T, "fond", e); } }
        @Override protected void onDraw(Canvas c) { Coeur m = Coeur.moi; if (m == null || m.style == null) return; Style s = m.style; if (cache && attente) return; if (attente) m.fond(c); c.scale(s.e, s.e); for (Paint p : new Paint[]{s.p84, s.p18}) p.setShadowLayer(s.clair ? 7 : 10, 0, s.clair ? 1 : 2, s.clair ? 0x73FFFFFF : 0x59000000); s.ecrit(c, t, 56, 124, s.p84); s.ecrit(c, d, 56, 161, s.p18); for (Paint p : new Paint[]{s.p84, s.p18}) p.clearShadowLayer(); } }
}
