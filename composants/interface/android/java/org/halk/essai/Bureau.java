package org.halk.essai;
import android.app.*; import android.content.*; import android.graphics.*; import android.os.*; import android.util.Log; import android.view.*; import android.widget.FrameLayout;
import java.io.*; import java.lang.reflect.Method;
/** Essai de fluidite : une barre et un menu en verre. L'application dessine le contenu et dit seulement « le menu est la » ou « il n'est plus la » : le verre et le mouvement sont faits par halk-hwc. */
public final class Bureau extends Activity {
    static final String T = "HALKV"; static final int TYPE = 2041; // fenetre du systeme, sous l'ecran verrouille
    static Coeur coeur;
    @Override protected void onCreate(Bundle b) { super.onCreate(b); setContentView(new Vide(this)); if (coeur == null) coeur = new Coeur(getApplicationContext()); }
    @Override public void onBackPressed() {}
    @Override public void onTopResumedActivityChanged(boolean h) { super.onTopResumedActivityChanged(h); if (coeur != null) coeur.bureau(h, hasWindowFocus()); }
    @Override public void onWindowFocusChanged(boolean f) { super.onWindowFocusChanged(f); if (coeur != null) coeur.bureau(coeur.dessus, f); }
    /** Bureau vide : Android n'a pas a le melanger au fond d'ecran, ni a agrandir celui-ci de 10 % a chaque image. */
    static final class Vide extends View { Vide(Context c) { super(c); setWillNotDraw(true); }
        public boolean gatherTransparentRegion(Region r) { if (r != null) r.set(0, 0, 4096, 4096); return false; }
        @Override protected void onAttachedToWindow() { super.onAttachedToWindow(); getParent().requestTransparentRegion(this); try { WallpaperManager.class.getMethod("setWallpaperZoomOut", IBinder.class, float.class).invoke(getContext().getSystemService(WallpaperManager.class), getWindowToken(), 1f); } catch (Throwable e) { Log.e(T, "ECHEC fond", e); } } }
    static final class Couche { SurfaceControl sc; Surface s; Bitmap image; int x, y, l, h; }
    static final class Coeur {
        final Context c; final WindowManager wm; FrameLayout support; Couche menu, barre; Menu contenu; View dehors; SurfaceControlViewHost hote; /* garde : sans reference, Android la detruit */ SurfaceControl entrees; Object session; Method cible; Handler fil;
        boolean ouvert; int annonces; static final int HAUT_BARRE = 540; final Paint copie = new Paint();
        Coeur(Context c) {
            this.c = c; wm = c.getSystemService(WindowManager.class);
            copie.setXfermode(new PorterDuffXfermode(PorterDuff.Mode.SRC));
            try { WallpaperManager.getInstance(c).setBitmap(BitmapFactory.decodeStream(c.getAssets().open("fond.png"))); } catch (Throwable e) { Log.e(T, "ECHEC fond", e); }
            android.os.Process.setThreadPriority(android.os.Process.THREAD_PRIORITY_URGENT_DISPLAY);
            support = new FrameLayout(c); support.setWillNotDraw(true); support.addOnAttachStateChangeListener(new View.OnAttachStateChangeListener() { public void onViewAttachedToWindow(View v) { v.getParent().requestTransparentRegion(v); v.postDelayed(() -> prepare(), 6000); } public void onViewDetachedFromWindow(View v) {} });
            wm.addView(support, place("support HALK", 0, 0, 1024, 600, WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE | WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE));
            // fenetre qui recoit les clics hors du menu et le clavier : sur son propre fil, pour ne jamais retenir le mouvement
            HandlerThread h = new HandlerThread("entree"); h.start(); fil = new Handler(h.getLooper());
            support.postDelayed(() -> fil.post(() -> { try { dehors = new FrameLayout(c) { @Override public void onWindowFocusChanged(boolean f) { super.onWindowFocusChanged(f); if (!f) cacheEntrees.run(); } }; dehors.setWillNotDraw(true); dehors.setOnTouchListener((v, e) -> { int q = e.getAction(); float x = e.getX(), y = e.getY(); long t = e.getEventTime(); if (q == MotionEvent.ACTION_DOWN || q == MotionEvent.ACTION_UP) support.post(() -> pointe(q, x, y, t)); return true; });
                dehors.setOnHoverListener((v, e) -> { float x = e.getX(), y = e.getY(); long t = e.getEventTime(); support.post(() -> survole(x, y, t)); return true; });
                dehors.setOnGenericMotionListener((v, e) -> { if (e.getAction() != MotionEvent.ACTION_SCROLL) return false; int n = e.getAxisValue(MotionEvent.AXIS_VSCROLL) > 0 ? -1 : 1; long t = e.getEventTime(); support.post(() -> { if (ouvert && contenu.defile(n)) refait("molette", t); }); return true; });
                dehors.setFocusableInTouchMode(true); dehors.setDefaultFocusHighlightEnabled(false); dehors.setOnKeyListener((v, k, e) -> { if (e.isSystem() && k != KeyEvent.KEYCODE_BACK) return false; if (e.getAction() == KeyEvent.ACTION_DOWN) { KeyEvent f = new KeyEvent(e); support.post(() -> tape(f)); } return true; });
                dehors.addOnAttachStateChangeListener(new View.OnAttachStateChangeListener() { public void onViewAttachedToWindow(View v) { v.getParent().requestTransparentRegion(v); v.requestFocus(); } public void onViewDetachedFromWindow(View v) {} });
                hote = new SurfaceControlViewHost(c, wm.getDefaultDisplay(), jetonDe(support)); hote.setView(dehors, 1024, HAUT_BARRE);
                Object paquet = hote.getSurfacePackage(); entrees = (SurfaceControl) paquet.getClass().getMethod("getSurfaceControl").invoke(paquet);
                session = Class.forName("android.view.WindowManagerGlobal").getMethod("getWindowSession").invoke(null); cible = Class.forName("android.view.IWindowSession").getMethod("grantEmbeddedWindowFocus", Class.forName("android.view.IWindow"), IBinder.class, boolean.class);
                SurfaceControl.Transaction t = support.getRootSurfaceControl().buildReparentTransaction(entrees); t.setLayer(entrees, 3).setVisibility(entrees, false); /* fenetre vide : rien a melanger a l'ecran */ SurfaceControl.Transaction.class.getMethod("setTransparentRegionHint", SurfaceControl.class, Region.class).invoke(t, entrees, new Region(0, 0, 1024, HAUT_BARRE)); t.apply(); Log.i(T, "ENTREES pretes"); } catch (Throwable e) { Log.e(T, "ECHEC entrees", e); } }), 3000);
            FrameLayout b = new FrameLayout(c) { /* Android previent chaque fenetre directement, sans la file d'attente des annonces */ public void onCloseSystemDialogs(String r) { if ("assist".equals(r)) { annonces++; bascule(SystemClock.uptimeMillis(), "super"); } } }; b.setWillNotDraw(true); b.setOnTouchListener((v, e) -> { if (e.getAction() == MotionEvent.ACTION_DOWN) bascule(e.getEventTime(), "clic"); return true; });
            b.addOnAttachStateChangeListener(new View.OnAttachStateChangeListener() { public void onViewAttachedToWindow(View v) { v.getParent().requestTransparentRegion(v); } public void onViewDetachedFromWindow(View v) {} });
            wm.addView(b, place("bouton HALK", 8, HAUT_BARRE, 56, 52, WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE));
            c.registerReceiver(new BroadcastReceiver() { public void onReceive(Context x, Intent i) { Log.i(T, "fermeture demandee : " + i.getStringExtra("reason")); if ("assist".equals(i.getStringExtra("reason")) && --annonces < 0) { annonces = 0; Log.i(T, "SUPER par annonce"); bascule(SystemClock.uptimeMillis(), "super"); } } }, new IntentFilter(Intent.ACTION_CLOSE_SYSTEM_DIALOGS));
        }
        WindowManager.LayoutParams place(String n, int x, int y, int l, int h, int d) { WindowManager.LayoutParams p = new WindowManager.LayoutParams(l, h, x, y, TYPE, d | WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN | WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS, PixelFormat.TRANSLUCENT); p.gravity = Gravity.TOP | Gravity.LEFT; p.setTitle(n); p.setFitInsetsTypes(0); p.layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS; return p; }
        /** Couche en verre : la marque du fichier dit a halk-hwc ou est le panneau ; `glisse` : il entre et sort par le bas. */
        Couche couche(String n, int z, boolean glisse) throws IOException {
            byte[] o = Menu.lit(c, n + ".halk"); int[] m = new int[8]; java.nio.ByteBuffer.wrap(o).order(java.nio.ByteOrder.LITTLE_ENDIAN).asIntBuffer().get(m); Couche k = new Couche(); k.x = m[0]; k.y = m[1]; k.l = m[2]; k.h = m[3];
            k.image = Bitmap.createBitmap(k.l, k.h, Bitmap.Config.ARGB_8888); Menu.marque(o, glisse); k.image.copyPixelsFromBuffer(java.nio.ByteBuffer.wrap(o, 32, k.l * k.h * 4));
            k.sc = new SurfaceControl.Builder().setName("HALK " + n).setBufferSize(k.l, k.h).setFormat(PixelFormat.TRANSLUCENT).setHidden(true).build(); k.s = new Surface(k.sc); int bas = glisse ? HAUT_BARRE : k.y + k.h;
            SurfaceControl.Transaction t = support.getRootSurfaceControl().buildReparentTransaction(k.sc); t.setLayer(k.sc, z).setGeometry(k.sc, new Rect(0, 0, k.l, bas - k.y), new Rect(k.x, k.y, k.x + k.l, bas), 0).apply(); return k;
        }
        void peint(Couche k, Bitmap b) { Canvas t = k.s.lockCanvas(null); t.drawBitmap(b, 0, 0, copie); k.s.unlockCanvasAndPost(t); }
        void prepare() { try { menu = couche("menu", 1, true); contenu = new Menu(c); peint(menu, contenu.contenu); barre = couche("barre", 2, false); peint(barre, barre.image); new SurfaceControl.Transaction().setVisibility(barre.sc, true).apply(); Log.i(T, "PRET"); } catch (Throwable e) { Log.e(T, "ECHEC barre", e); } }
        boolean dessus, focus; void bureau(boolean d, boolean f) { dessus = d; focus = f; }
        void bascule(long evt, String quoi) { if (menu == null) return; long a = System.nanoTime(); support.removeCallbacks(propre); if (!ouvert) propre.run();
            ouvert = !ouvert; new SurfaceControl.Transaction().setVisibility(menu.sc, ouvert).apply();
            Log.i(T, (ouvert ? "OUVRE " : "FERME ") + quoi + " retard=" + (SystemClock.uptimeMillis() - evt) + " ordre=" + (System.nanoTime() - a) / 1000); recoit(ouvert); if (!ouvert) support.postDelayed(propre, 400); }
        static IBinder jetonDe(View v) throws Exception { Object r = View.class.getMethod("getViewRootImpl").invoke(v); return (IBinder) r.getClass().getMethod("getInputToken").invoke(r); }
        IBinder clavier;
        IBinder jetonClavier() throws Exception { if (clavier != null) return clavier;
            try { clavier = (IBinder) SurfaceControlViewHost.class.getMethod("getFocusGrantToken").invoke(hote); } catch (NoSuchMethodException e) {
                Object w = null; for (java.lang.reflect.Field f : SurfaceControlViewHost.class.getDeclaredFields()) if (f.getType().getSimpleName().equals("WindowlessWindowManager")) { f.setAccessible(true); w = f.get(hote); }
                for (java.lang.reflect.Field f : w.getClass().getDeclaredFields()) if (f.getType() == IBinder.class && f.getName().toLowerCase().contains("focus")) { f.setAccessible(true); clavier = (IBinder) f.get(w); } }
            if (clavier == null) clavier = jetonDe(dehors); Log.i(T, "jeton du clavier trouve"); return clavier; }
        /** Clavier pour le menu, ou rendu a l'application. Les clics suivent l'affichage de la couche : Android n'a rien a reorganiser. */
        volatile boolean voulu; final Runnable cacheEntrees = () -> { if (!voulu && entrees != null) new SurfaceControl.Transaction().setVisibility(entrees, false).apply(); };
        /** A la fermeture, le clavier est d'abord rendu ; la fenetre n'est cachee qu'apres la confirmation d'Android (voir onWindowFocusChanged de dehors), sinon plus personne ne recoit le clavier. */
        void recoit(boolean o) { voulu = o; if (entrees != null) fil.post(() -> { if (o != voulu) return; fil.removeCallbacks(cacheEntrees); try { if (o) new SurfaceControl.Transaction().setVisibility(entrees, true).apply(); cible.invoke(session, null, jetonClavier(), o); } catch (Throwable e) { Log.e(T, "ECHEC clavier", e); } if (!o) fil.postDelayed(cacheEntrees, 500); }); }
        /** Efface la recherche une fois le menu ferme. */
        final Runnable propre = () -> { if (!contenu.recherche.isEmpty() || contenu.choix >= 0 || contenu.premier > 0) { contenu.filtre(""); peint(menu, contenu.contenu); } };
        /** Le contenu a change : halk-hwc garde le verre deja calcule. */
        void refait(String quoi, long evt) { long a = System.nanoTime(); peint(menu, contenu.contenu); Log.i(T, "REFAIT " + quoi + " retard=" + (SystemClock.uptimeMillis() - evt) + " copie=" + (System.nanoTime() - a) / 1000); }
        boolean dansMenu(float x, float y) { return x >= 8 && x < 568 && y >= 222 && y < 532; }
        int appuye = -1;
        void pointe(int q, float x, float y, long t) { if (!ouvert) return; if (q == MotionEvent.ACTION_DOWN) { appuye = contenu.sous(x, y); if (!dansMenu(x, y)) bascule(t, "dehors"); else if (appuye >= 0 && contenu.choisit(appuye)) refait("appui", t); } else if (appuye >= 0) { if (contenu.sous(x, y) == appuye) lance(appuye, t); appuye = -1; } }
        void survole(float x, float y, long t) { if (!ouvert) return; int n = contenu.sous(x, y); if (n >= 0 && contenu.choisit(n)) refait("survol", t); }
        void tape(KeyEvent e) { if (!ouvert) return; switch (e.getKeyCode()) { case KeyEvent.KEYCODE_ESCAPE: case KeyEvent.KEYCODE_BACK: bascule(e.getEventTime(), "echap"); return; case KeyEvent.KEYCODE_ENTER: case KeyEvent.KEYCODE_NUMPAD_ENTER: if (contenu.choix >= 0) lance(contenu.choix, e.getEventTime()); return; } if (contenu.touche(e)) refait("touche", e.getEventTime()); }
        void lance(int n, long t) { ComponentName q = contenu.vues.get(n).c; bascule(t, "lance"); Log.i(T, "LANCE " + q.getPackageName()); try { c.startActivity(new Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER).setComponent(q).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED)); } catch (RuntimeException e) { Log.e(T, "ECHEC lancement", e); } }
    }
}
