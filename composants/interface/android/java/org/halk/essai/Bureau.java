package org.halk.essai;
import android.app.*; import android.content.*; import android.graphics.*; import android.hardware.HardwareBuffer; import android.os.*; import android.util.Log; import android.view.*; import android.view.animation.PathInterpolator; import android.widget.FrameLayout;
import java.io.*; import java.lang.reflect.Method;
/** Essai de fluidite : une barre et un seul menu en verre. Le menu est une image finie que l'on deplace. */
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
    static final class Couche { long p; SurfaceControl sc; Surface s; int x, y, l, h; }
    static final class Coeur implements Choreographer.FrameCallback {
        final Context c; final WindowManager wm; final Choreographer ch = Choreographer.getInstance(); FrameLayout support; Couche menu, barre; Menu contenu; View dehors; SurfaceControlViewHost hote; /* garde : sans reference, Android la detruit */ SurfaceControl entrees; Object session; Method cible; Handler fil;
        Method jeton, capture, tampon; Class<?> args; boolean ouvert, anime; long debut; int dernier; StringBuilder trace = new StringBuilder();
        final PathInterpolator entre = new PathInterpolator(0f, 0f, 0f, 1f), sort = new PathInterpolator(1f, 0f, 1f, 1f);
        static final int HAUT_BARRE = 540, ENTREE = 200, SORTIE = 100;
        Coeur(Context c) {
            this.c = c; wm = c.getSystemService(WindowManager.class);
            try {
                Class<?> k = SurfaceControl.class; jeton = k.getMethod("getInternalDisplayToken"); args = Class.forName("android.view.SurfaceControl$DisplayCaptureArgs"); capture = k.getMethod("captureDisplay", args); tampon = Class.forName("android.view.SurfaceControl$ScreenshotHardwareBuffer").getMethod("getHardwareBuffer");
                Bitmap f = BitmapFactory.decodeStream(c.getAssets().open("fond.png")); WallpaperManager.getInstance(c).setBitmap(f);
            } catch (Throwable e) { Log.e(T, "ECHEC preparation", e); }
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
                SurfaceControl.Transaction t = support.getRootSurfaceControl().buildReparentTransaction(entrees); t.setLayer(entrees, 3).setVisibility(entrees, false).apply(); Log.i(T, "ENTREES pretes"); } catch (Throwable e) { Log.e(T, "ECHEC entrees", e); } }), 3000);
            FrameLayout b = new FrameLayout(c); b.setWillNotDraw(true); b.setOnTouchListener((v, e) -> { if (e.getAction() == MotionEvent.ACTION_DOWN) bascule(e.getEventTime(), "clic"); return true; });
            b.setOnHoverListener((v, e) -> { if (e.getAction() == MotionEvent.ACTION_HOVER_ENTER) approche(); return true; });
            b.addOnAttachStateChangeListener(new View.OnAttachStateChangeListener() { public void onViewAttachedToWindow(View v) { v.getParent().requestTransparentRegion(v); } public void onViewDetachedFromWindow(View v) {} });
            wm.addView(b, place("bouton HALK", 8, HAUT_BARRE, 56, 52, WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE));
            c.registerReceiver(new BroadcastReceiver() { public void onReceive(Context x, Intent i) { try { for (int r : new int[]{1, 2, 4, 16}) { long[] v = new long[15]; for (int k = 0; k < 15; k++) { long a = System.nanoTime(); photo(menu, r).close(); v[k] = (System.nanoTime() - a) / 1000; Thread.sleep(60); } java.util.Arrays.sort(v); Log.i(T, "PHOTO reduite " + r + " : " + v[7] + " us, pire " + v[14]); } } catch (Throwable e) { Log.e(T, "ECHEC photos", e); } } }, new IntentFilter("org.halk.essai.PHOTOS"));
            c.registerReceiver(new BroadcastReceiver() { public void onReceive(Context x, Intent i) { Log.i(T, "fermeture demandee : " + i.getStringExtra("reason")); if ("assist".equals(i.getStringExtra("reason"))) bascule(SystemClock.uptimeMillis(), "super"); } }, new IntentFilter(Intent.ACTION_CLOSE_SYSTEM_DIALOGS));
        }
        WindowManager.LayoutParams place(String n, int x, int y, int l, int h, int d) { WindowManager.LayoutParams p = new WindowManager.LayoutParams(l, h, x, y, TYPE, d | WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN | WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS, PixelFormat.TRANSLUCENT); p.gravity = Gravity.TOP | Gravity.LEFT; p.setTitle(n); p.setFitInsetsTypes(0); p.layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS; return p; }
        Couche couche(String n, int z) throws IOException {
            Couche k = new Couche(); ByteArrayOutputStream o = new ByteArrayOutputStream(); try (InputStream i = c.getAssets().open(n + ".halk")) { byte[] t = new byte[65536]; int q; while ((q = i.read(t)) > 0) o.write(t, 0, q); }
            k.p = Verre.creer(o.toByteArray()); if (k.p == 0) throw new IOException(n); k.x = Verre.mesure(k.p, 6); k.y = Verre.mesure(k.p, 7); k.l = Verre.mesure(k.p, 8); k.h = Verre.mesure(k.p, 9);
            k.sc = new SurfaceControl.Builder().setName("HALK " + n).setBufferSize(k.l, k.h).setFormat(PixelFormat.TRANSLUCENT).setHidden(true).build(); k.s = new Surface(k.sc);
            SurfaceControl.Transaction t = support.getRootSurfaceControl().buildReparentTransaction(k.sc); t.setLayer(k.sc, z).apply(); return k;
        }
        void prepare() { try { periode = (long) (1e9 / wm.getDefaultDisplay().getRefreshRate()); ch.postFrameCallback(this); menu = couche("menu", 1); contenu = new Menu(c); Verre.contenu(menu.p, contenu.contenu); barre = couche("barre", 2); peint(barre); new SurfaceControl.Transaction().setGeometry(barre.sc, new Rect(0, 0, barre.l, barre.h), new Rect(barre.x, barre.y, barre.x + barre.l, barre.y + barre.h), 0).setVisibility(barre.sc, true).apply(); Log.i(T, "PRET"); } catch (Throwable e) { Log.e(T, "ECHEC barre", e); } }
        final java.util.HashMap<Couche, Object> demandes = new java.util.HashMap<>();
        /** Photo reduite de ce qui est derriere. La demande est preparee une seule fois. */
        HardwareBuffer photo(Couche k, int r) throws Exception { Object d = r == 1 ? demandes.get(k) : null; if (d == null) { int[] m = new int[6]; for (int i = 0; i < 6; i++) m[i] = Verre.mesure(k.p, i);
                Object q = Class.forName("android.view.SurfaceControl$DisplayCaptureArgs$Builder").getConstructor(IBinder.class).newInstance(jeton.invoke(null)); Class<?> K = q.getClass();
                K.getMethod("setSourceCrop", Rect.class).invoke(q, new Rect(m[2], m[3], m[2] + m[4], m[3] + m[5])); K.getMethod("setSize", int.class, int.class).invoke(q, m[0] / r, m[1] / r); d = K.getMethod("build").invoke(q); if (r == 1) demandes.put(k, d); }
            return (HardwareBuffer) tampon.invoke(capture.invoke(null, d)); }
        /** Photographie ce qui est derriere, en reduction, puis calcule le verre dans la surface. */
        void peint(Couche k) {
            try { long a = System.nanoTime(); HardwareBuffer f = photo(k, 1); long b = System.nanoTime(); int e = Verre.peindre(k.p, f, k.s); f.close(); long d = System.nanoTime();
                trace.append(" photo=").append((b - a) / 1000).append(" verre=").append((d - b) / 1000).append(" erreur=").append(e);
            } catch (Throwable e) { Log.e(T, "ECHEC verre", e); } }
        // --- verre prepare a l'avance ---
        boolean dessus, focus, fondBureau; long vu; final Runnable prechauffe = () -> { if (dessus && focus && !ouvert && !anime && menu != null && !fondBureau) { trace.setLength(0); peint(menu); fondBureau = true; Log.i(T, "PREPARE bureau" + trace); } };
        /** Le bureau seul est visible : ce qui est derriere le menu ne bouge plus, le verre peut etre pret d'avance. Des qu'autre chose passe devant, il ne vaut plus rien. */
        void bureau(boolean d, boolean f) { dessus = d; focus = f; if (d && f) { support.removeCallbacks(prechauffe); if (!fondBureau) support.postDelayed(prechauffe, 700); } else if (!d || !ouvert && !anime) { fondBureau = false; support.removeCallbacks(prechauffe); } }
        /** La souris arrive sur le bouton : le verre est calcule avant le clic. Il sert s'il a moins d'une seconde. */
        void approche() { if (menu == null || ouvert || anime || fondBureau) return; trace.setLength(0); peint(menu); vu = SystemClock.uptimeMillis(); Log.i(T, "PREPARE survol" + trace); }
        void bascule(long evt, String quoi) { if (menu == null) return; if (anime) { anime = false; ch.removeFrameCallback(this); support.removeCallbacks(finit); Log.i(T, trace + " interrompu"); }
            if (!ouvert) propre();
            ouvert = !ouvert; trace.setLength(0); trace.append(ouvert ? "OUVRE " : "FERME ").append(quoi).append(" retard=").append(SystemClock.uptimeMillis() - evt);
            if (ouvert) { boolean pret = fondBureau || SystemClock.uptimeMillis() - vu < 1000; vu = 0; if (pret) trace.append(" pret erreur=0"); else peint(menu); }
            // chaque image du mouvement a son heure d'affichage, la premiere comprise ; AVANCE images sont envoyees tout de suite
            long m = System.nanoTime(); debut = m - Math.floorMod(m - phase, periode) + periode; if (debut - m < 5000000) debut += periode; /* trop pres du battement : la premiere image serait fusionnee avec la deuxieme */ rang = 0; dernier = -1; fin = (int) Math.ceil((ouvert ? ENTREE : SORTIE) * 1e6 / periode); anime = true; avance(1); ch.postFrameCallback(this); recoit(ouvert); }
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
        void propre() { if (!contenu.recherche.isEmpty() || contenu.choix >= 0 || contenu.premier > 0) { contenu.filtre(""); Verre.contenu(menu.p, contenu.contenu); if (fondBureau) Verre.recomposer(menu.p, menu.s); } }
        /** Le contenu a change : le verre deja calcule est garde. */
        void refait(String quoi, long evt) { long a = System.nanoTime(); Verre.contenu(menu.p, contenu.contenu); int e = Verre.recomposer(menu.p, menu.s); Log.i(T, "REFAIT " + quoi + " retard=" + (SystemClock.uptimeMillis() - evt) + " compose=" + (System.nanoTime() - a) / 1000 + " erreur=" + e); }
        boolean dansMenu(float x, float y) { return x >= 8 && x < 568 && y >= 222 && y < 532; }
        int appuye = -1;
        void pointe(int q, float x, float y, long t) { if (!ouvert) return; if (q == MotionEvent.ACTION_DOWN) { appuye = contenu.sous(x, y); if (!dansMenu(x, y)) bascule(t, "dehors"); else if (appuye >= 0 && contenu.choisit(appuye)) refait("appui", t); } else if (appuye >= 0) { if (contenu.sous(x, y) == appuye) lance(appuye, t); appuye = -1; } }
        void survole(float x, float y, long t) { if (!ouvert) return; int n = contenu.sous(x, y); if (n >= 0 && contenu.choisit(n)) refait("survol", t); }
        void tape(KeyEvent e) { if (!ouvert) return; switch (e.getKeyCode()) { case KeyEvent.KEYCODE_ESCAPE: case KeyEvent.KEYCODE_BACK: bascule(e.getEventTime(), "echap"); return; case KeyEvent.KEYCODE_ENTER: case KeyEvent.KEYCODE_NUMPAD_ENTER: if (contenu.choix >= 0) lance(contenu.choix, e.getEventTime()); return; } if (contenu.touche(e)) refait("touche", e.getEventTime()); }
        void lance(int n, long t) { ComponentName q = contenu.vues.get(n).c; bascule(t, "lance"); Log.i(T, "LANCE " + q.getPackageName()); try { c.startActivity(new Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER).setComponent(q).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED)); } catch (RuntimeException e) { Log.e(T, "ECHEC lancement", e); } }
        static final int MONTEE = 350;
        static final int AVANCE = 4; long periode = 16666667L, phase; int rang, fin; java.lang.reflect.Field natif;
        /** Descente du menu, en pixels, a l'image `k` du mouvement. */
        int position(int k) { float f = Math.min(1f, k * (periode / 1e6f) / (ouvert ? ENTREE : SORTIE)); return ouvert ? Math.round((1 - entre.getInterpolation(f)) * (MONTEE - 1)) : Math.round(sort.getInterpolation(f) * (MONTEE - 1)); }
        /** Place le menu, coupe au bord haut de la barre. `heure` : pas avant cette image de l'ecran (0 : des que possible). Android l'applique seul, meme si l'application est occupee. */
        void envoie(int d, boolean premiere, long heure) { if (d == dernier) return; SurfaceControl.Transaction t = new SurfaceControl.Transaction(); int v = Math.max(1, menu.h - d);
            if (!ouvert && d >= MONTEE - 1) t.setVisibility(menu.sc, false); else { t.setGeometry(menu.sc, new Rect(0, 0, menu.l, v), new Rect(menu.x, HAUT_BARRE - v, menu.x + menu.l, HAUT_BARRE), 0); if (premiere && ouvert) t.setVisibility(menu.sc, true); }
            if (heure != 0) try { if (natif == null) { natif = SurfaceControl.Transaction.class.getDeclaredField("mNativeObject"); natif.setAccessible(true); } Verre.heure(natif.getLong(t), heure); } catch (Throwable e) { Log.e(T, "ECHEC heure", e); }
            t.apply(); dernier = d; trace.append(' ').append(d); }
        void avance(int courant) { while (rang < fin && rang < courant + AVANCE - 1) { rang++; envoie(position(rang), rang == 1, debut + (rang - 2) * periode + periode * 3 / 2); } }
        public void doFrame(long n) { phase = n; if (!anime) return;
            int courant = 2 + (int) Math.floorDiv(n - debut + periode / 2, periode); avance(courant);
            trace.append(" |").append((System.nanoTime() - n) / 1000);
            if (rang < fin) ch.postFrameCallback(this); else support.postDelayed(finit, (fin - courant + 4) * periode / 1000000); } // tout est envoye : le mouvement se termine sans l'application
        final Runnable finit = () -> { if (!anime) return; anime = false; Log.i(T, trace.toString()); if (!ouvert) support.postDelayed(() -> { if (!ouvert && !anime) { if (!(dessus && focus)) { fondBureau = false; } propre(); bureau(dessus, focus); } }, 400); };
    }
}
