package org.halk.fenetres;
import android.app.Activity; import android.content.*; import android.content.pm.*; import android.content.res.*; import android.graphics.*; import android.graphics.drawable.Drawable; import android.graphics.fonts.*; import android.util.*; import android.view.*; import android.widget.FrameLayout;
import com.android.internal.policy.PhoneWindow; import com.android.internal.widget.DecorCaptionView;
import java.io.*; import java.nio.charset.StandardCharsets; import java.util.*;
/** Barre de titre Fluent des fenetres HALK. Cette classe vit dans chaque application : elle ne fait que dessiner la barre et transmettre ses clics, ne lit rien de l'application et n'enregistre rien. */
public final class Titre extends DecorCaptionView {
    static final int FERMER = 0x102023f, AGRANDIR = 0x102036e, REDUIRE = 0x1020388, RETOUR = 0x10201f9, VIGNETTE = 0x1020405, CLAVIER = 0x7e48414c; static final String D = "/system/etc/halk/fenetres/";
    PhoneWindow fenetre; private final Paint trait = new Paint(Paint.ANTI_ALIAS_FLAG); private final float e;
    private final ViewOutlineProvider arrondi = new ViewOutlineProvider() { @Override public void getOutline(View v, Outline o) { o.setRoundRect(0, 0, v.getWidth(), v.getHeight(), 12 * e); } };
    public Titre(Context c, AttributeSet a) { super(c, a); e = echelle(c); trait.setStyle(Paint.Style.STROKE); }
    /** Jamais plus petit que les maquettes : sur un petit ecran, Android reduit tout. */
    static float echelle(Context c) { return Math.max(1, c.getResources().getDisplayMetrics().densityDpi / 160f); }
    static boolean nuit() { return (Resources.getSystem().getConfiguration().uiMode & Configuration.UI_MODE_NIGHT_MASK) != Configuration.UI_MODE_NIGHT_NO; }
    /** Agrandie, la fenetre se prend aussi par sa barre : Android lui rend d'abord sa taille, sous le pointeur. */
    boolean attrape() { int m = getResources().getConfiguration().windowConfiguration.getWindowingMode(); return m == 5 || m == 1 && fenetre != null && fenetre.getWindowControllerCallback() != null; }
    boolean flotte() { return getResources().getConfiguration().windowConfiguration.getWindowingMode() == 5; }
    @Override public void setPhoneWindow(PhoneWindow w, boolean montre) { super.setPhoneWindow(w, montre); fenetre = w; forme(); }
    @Override public void onConfigurationChanged(boolean montre) { super.onConfigurationChanged(montre); forme(); }
    private void forme() { if (fenetre == null) return; View d = fenetre.getDecorView(); boolean f = flotte(); // le theme des Parametres laisse deborder le contenu des vues : ni coins arrondis, ni ombre
        if (d instanceof ViewGroup) { ((ViewGroup) d).setClipChildren(d.isHardwareAccelerated() || !f); ((ViewGroup) d).setClipToPadding(true); } setClipChildren(true); setClipToPadding(true);
        d.setOutlineProvider(f ? arrondi : ViewOutlineProvider.BOUNDS); d.setClipToOutline(f); d.invalidateOutline(); invalidate(); View b = getCaption(); if (b instanceof Barre) ((Barre) b).change(); if (f && d.isAttachedToWindow() && !d.isHardwareAccelerated()) { removeCallbacks(neuf); postDelayed(neuf, 60); } }
    /** Sans moteur graphique, Android ne repeint jamais la marge de l'ombre quand la fenetre change de forme : une marge un peu differente lui fait prendre une surface neuve. */
    private final Runnable neuf = () -> { float v = 6.5f * getResources().getDisplayMetrics().density; if (fenetre != null && flotte() && Math.abs(fenetre.getDecorView().getElevation() - v) > .01f) fenetre.setElevation(v); };
    @Override public boolean onInterceptTouchEvent(MotionEvent v) { return false; }
    @Override public boolean onTouch(View v, MotionEvent m) { return false; }
    @Override public boolean onTouchEvent(MotionEvent m) { return false; }
    /** Android remet parfois son propre contour apres nous (creation de la fenetre, Galerie, Parametres) : verifie avant chaque image. */
    private final ViewTreeObserver.OnPreDrawListener garde = () -> { View d = fenetre == null ? null : fenetre.getDecorView(); if (d != null && flotte() && (d.getOutlineProvider() != arrondi || !d.getClipToOutline())) forme(); return true; };
    @Override protected void onAttachedToWindow() { super.onAttachedToWindow(); if (fenetre != null) try { Touches.pose(fenetre); } catch (RuntimeException x) { Log.w("HALK", "raccourcis", x); } getViewTreeObserver().addOnPreDrawListener(garde); forme(); }
    @Override protected void onDetachedFromWindow() { getViewTreeObserver().removeOnPreDrawListener(garde); super.onDetachedFromWindow(); }
    @Override protected void dispatchDraw(Canvas c) { super.dispatchDraw(c); if (!flotte()) return; if (!c.isHardwareAccelerated()) logiciel(c); float r = 12 * e, k = Math.max(1, Math.round(e)) / 2f; boolean n = nuit(); trait.setStrokeWidth(k * 2); trait.setShader(new LinearGradient(0, 0, 0, 40 * e, n ? 0x42FFFFFF : 0xF2FFFFFF, n ? 0x24FFFFFF : 0x291E3C5A, Shader.TileMode.CLAMP)); c.drawRoundRect(k, k, getWidth() - k, getHeight() - k, r - k, r - k, trait); }
    private final Path coins = new Path(); private final Paint gomme = new Paint(Paint.ANTI_ALIAS_FLAG), ombre = new Paint(Paint.ANTI_ALIAS_FLAG);
    /** Les Parametres se dessinent sans le moteur graphique d'Android : ni coins ni ombre automatiques. Ils sont faits ici. */
    private void logiciel(Canvas c) { int w = getWidth(), h = getHeight(); float r = 12 * e; coins.rewind(); coins.setFillType(Path.FillType.EVEN_ODD); coins.addRect(-60, -60, w + 60, h + 60, Path.Direction.CW); coins.addRoundRect(0, 0, w, h, r, r, Path.Direction.CW); gomme.setXfermode(new PorterDuffXfermode(PorterDuff.Mode.CLEAR)); c.drawPath(coins, gomme);
        ombre.setStyle(Paint.Style.STROKE); ombre.setStrokeWidth(1.5f); for (int i = 1; i <= 9; i++) { float a = 1 - i / 10f; ombre.setColor((int) (70 * a * a) << 24); c.drawRoundRect(.5f - i, 1.5f - i, w - .5f + i, h + .5f + i, r + i, r + i, ombre); } }
    void agrandit() { Window.WindowControllerCallback r = fenetre == null ? null : fenetre.getWindowControllerCallback(); if (r != null) try { r.toggleFreeformWindowingMode(); } catch (RuntimeException x) { /* application qui refuse de changer de taille */ } }
    void reduit() { for (Context c = getContext(); c != null; c = c instanceof ContextWrapper ? ((ContextWrapper) c).getBaseContext() : null) if (c instanceof Activity) { ((Activity) c).moveTaskToBack(true); return; } }
    void ferme() { if (fenetre != null) fenetre.dispatchOnWindowDismissed(true, false); }

    /** La barre elle-meme : fond Mica, icone, nom, trois boutons. */
    public static final class Barre extends FrameLayout {
        private final float e; private static Bitmap[] micas = new Bitmap[2]; private static Typeface police; private static Bitmap icone; private static String nom; private final Paint fond = new Paint(Paint.FILTER_BITMAP_FLAG | Paint.DITHER_FLAG), texte = new Paint(Paint.ANTI_ALIAS_FLAG | Paint.SUBPIXEL_TEXT_FLAG), image = new Paint(Paint.ANTI_ALIAS_FLAG | Paint.FILTER_BITMAP_FLAG); private final Matrix place = new Matrix(); private final int[] ou = new int[2];
        private float x0, y0; private boolean pris; private long clic; private float cx, cy; static float sx = -1, sy = -1;
        public Barre(Context c, AttributeSet a) { super(c, a); e = echelle(c); setWillNotDraw(false); int l = Math.round(44 * e);
            bouton(FERMER, 0, l, "Fermer", "Close"); bouton(AGRANDIR, l, l, "Agrandir", "Maximize"); bouton(REDUIRE, 2 * l, l, "Réduire", "Minimize"); if (Touches.pour(c)) bouton(CLAVIER, 3 * l, l, "Raccourcis clavier", "Keyboard shortcuts"); for (int i : new int[] {RETOUR, VIGNETTE}) { Muet m = new Muet(c); m.setId(i); addView(m, new LayoutParams(0, 0)); } }
        private void bouton(int id, int marge, int l, String f, String en) { Bouton b = new Bouton(getContext(), this, id); b.setId(id); b.setContentDescription("fr".equals(Locale.getDefault().getLanguage()) ? f : en); LayoutParams p = new LayoutParams(l, LayoutParams.MATCH_PARENT, Gravity.RIGHT); p.rightMargin = marge; addView(b, p); }
        Titre titre() { return getParent() instanceof Titre ? (Titre) getParent() : null; }
        @Override public void setBackgroundColor(int c) { /* Android y met la couleur de la barre d'etat de l'application */ }
        void change() { boolean a = titre() != null && titre().fenetre != null && titre().fenetre.getWindowControllerCallback() != null; for (int i : new int[] {AGRANDIR, REDUIRE}) findViewById(i).setVisibility(a ? VISIBLE : GONE); for (int i : new int[] {AGRANDIR, REDUIRE, FERMER, CLAVIER}) { View v = findViewById(i); if (v != null) { v.setHovered(false); v.invalidate(); } } invalidate(); }
        @Override public void onWindowFocusChanged(boolean f) { super.onWindowFocusChanged(f); change(); }
        private void prepare() { String p = getContext().getPackageName(); if (nom == null) { boolean fr = "fr".equals(Locale.getDefault().getLanguage());
                try (BufferedReader r = new BufferedReader(new InputStreamReader(new FileInputStream(D + "noms.tsv"), StandardCharsets.UTF_8))) { String l; while ((l = r.readLine()) != null) { String[] t = l.split("\t"); if (t[0].equals(p)) { nom = t[fr ? 1 : 2]; break; } } } catch (IOException x) { /* sans liste, le nom d'Android */ }
                if (nom == null) { CharSequence n = getContext().getApplicationInfo().loadLabel(getContext().getPackageManager()); nom = n == null ? "" : n.toString(); } }
            int t = Math.round(20 * e); if (icone == null) { icone = BitmapFactory.decodeFile(D + p + (e > 1.01f ? "-40.png" : "-20.png")); if (icone == null) { icone = Bitmap.createBitmap(t, t, Bitmap.Config.ARGB_8888); try { Drawable d = getContext().getPackageManager().getApplicationIcon(getContext().getApplicationInfo()).mutate(); d.setBounds(0, 0, t, t); d.draw(new Canvas(icone)); } catch (RuntimeException x) { /* icone illisible : place vide */ } } }
            police(); }
        static Typeface police() {  if (police == null) { try { Font f = new Font.Builder(new File(D + "inter.ttf")).setFontVariationSettings("'wght' 600").build(), g = new Font.Builder(new File(D + "inter-ext.ttf")).setFontVariationSettings("'wght' 600").build(); police = new Typeface.CustomFallbackBuilder(new android.graphics.fonts.FontFamily.Builder(f).build()).addCustomFallback(new android.graphics.fonts.FontFamily.Builder(g).build()).setSystemFallback("sans-serif").build(); } catch (IOException | RuntimeException x) { police = Typeface.create(Typeface.DEFAULT, 600, false); } } return police; }
        @Override protected void onDraw(Canvas c) { prepare(); boolean n = nuit(); int i = n ? 0 : 1, w = getWidth(), h = getHeight(); if (micas[i] == null) { micas[i] = BitmapFactory.decodeFile(D + (n ? "mica-nuit.png" : "mica-clair.png")); }
            if (micas[i] == null) c.drawColor(n ? 0xFF181B28 : 0xFFF1F6FC); else { DisplayMetrics m = new DisplayMetrics(); getDisplay().getRealMetrics(m); getLocationOnScreen(ou); BitmapShader s = new BitmapShader(micas[i], Shader.TileMode.CLAMP, Shader.TileMode.CLAMP); place.setScale(m.widthPixels / (float) micas[i].getWidth(), m.heightPixels / (float) micas[i].getHeight()); place.postTranslate(-ou[0], -ou[1]); s.setLocalMatrix(place); fond.setShader(s); c.drawRect(0, 0, w, h, fond); }
            boolean vif = hasWindowFocus(); float t = 20 * e, g = 12 * e, y = (h - t) / 2; image.setAlpha(vif ? 255 : 150); c.drawBitmap(icone, null, new RectF(Math.round(g), Math.round(y), Math.round(g) + Math.round(t), Math.round(y) + Math.round(t)), image);
            texte.setTypeface(police); texte.setTextSize(13 * e); texte.setColor(n ? 0xFFFFFFFF : 0xFF14202B); texte.setAlpha(vif ? 255 : 150); float d = g + t + 9 * e, libre = w - d - (findViewById(CLAVIER) != null ? 4 : 3) * 44 * e - 8 * e; String s = TextUtilsCourt(nom, libre); Paint.FontMetrics f = texte.getFontMetrics(); c.drawText(s, d, h / 2f - (f.ascent + f.descent) / 2, texte); }
        private String TextUtilsCourt(String s, float l) { if (texte.measureText(s) <= l) return s; int n = texte.breakText(s, true, Math.max(0, l - texte.measureText("…")), null); return n <= 0 ? "" : s.substring(0, n) + "…"; }
        /** Deplacement, et double-clic pour agrandir ou rendre sa taille. */
        @Override public boolean onTouchEvent(MotionEvent m) { Titre t = titre(); if (t == null) return false; switch (m.getActionMasked()) {
            case MotionEvent.ACTION_DOWN: if (m.isButtonPressed(MotionEvent.BUTTON_SECONDARY)) return true; x0 = m.getRawX(); y0 = m.getRawY(); pris = true; return true;
            case MotionEvent.ACTION_MOVE: if (pris && t.attrape() && Math.hypot(m.getRawX() - x0, m.getRawY() - y0) > (t.flotte() ? 4 : 8) * e) { pris = false; clic = 0; startMovingTask(x0, y0); } return true;
            case MotionEvent.ACTION_UP: if (pris) { long k = m.getEventTime(); if (k - clic < 400 && Math.hypot(m.getRawX() - cx, m.getRawY() - cy) < 8 * e) { clic = 0; t.agrandit(); } else { clic = k; cx = m.getRawX(); cy = m.getRawY(); } } pris = false; return true;
            default: pris = false; return true; } }
    }
    /** Bouton exige par Android mais absent de la barre HALK. */
    static final class Muet extends View { Muet(Context c) { super(c); super.setVisibility(GONE); } @Override public void setVisibility(int v) { } @Override public void setBackgroundResource(int r) { } }
    static final class Bouton extends View { private final Barre b; private final int id; private final float e; private final Paint p = new Paint(Paint.ANTI_ALIAS_FLAG), f = new Paint();
        Bouton(Context c, Barre b, int id) { super(c); this.b = b; this.id = id; e = echelle(c); setClickable(true); setFocusable(false); p.setStyle(Paint.Style.STROKE); p.setStrokeCap(Paint.Cap.ROUND); p.setStrokeJoin(Paint.Join.ROUND); }
        @Override public void setBackgroundResource(int r) { /* les images d'origine d'Android */ }
        /** Apres un clic, la fenetre a pu bouger sous une souris immobile : pas de survol avant que la souris ne bouge vraiment. */
        @Override public boolean onHoverEvent(MotionEvent m) { if (Math.hypot(m.getRawX() - Barre.sx, m.getRawY() - Barre.sy) < 2) { setHovered(false); return true; } Barre.sx = Barre.sy = -1; return super.onHoverEvent(m); }
        @Override public boolean onTouchEvent(MotionEvent m) { if (m.getActionMasked() == MotionEvent.ACTION_UP) { Barre.sx = m.getRawX(); Barre.sy = m.getRawY(); setHovered(false); } return super.onTouchEvent(m); }
        @Override public void onHoverChanged(boolean h) { invalidate(); }
        @Override protected void drawableStateChanged() { super.drawableStateChanged(); invalidate(); }
        @Override public boolean performClick() { super.performClick(); Titre t = b.titre(); if (t != null) { if (id == FERMER) t.ferme(); else if (id == CLAVIER) { Window.Callback k = t.fenetre == null ? null : t.fenetre.getCallback(); if (k instanceof Touches) ((Touches) k).bascule(); } else if (id == AGRANDIR) t.agrandit(); else t.reduit(); } return true; }
        @Override protected void onDraw(Canvas c) { boolean n = nuit(), ap = isPressed(), s = isHovered(); int w = getWidth(), h = getHeight(), encre = n ? 0xFFFFFFFF : 0xFF14202B; if (ap || s) { f.setColor(id == FERMER ? ap ? 0xFFB3261E : 0xFFC42B1C : n ? ap ? 0x14FFFFFF : 0x21FFFFFF : ap ? 0x1414202B : 0x1F14202B); c.drawRect(0, 0, w, h, f); if (id == FERMER) encre = 0xFFFFFFFF; }
            p.setColor(encre); if (!hasWindowFocus() && !s) p.setAlpha(150); float t = Math.max(1, Math.round(1.15f * e)); p.setStrokeWidth(t); float r = Math.round(5 * e), x = Math.round(w / 2f) + (t % 2) / 2f, y = Math.round(h / 2f) + (t % 2) / 2f;
            if (id == CLAVIER) { float q = Math.round(7 * e), z = Math.round(4.5f * e); c.drawRoundRect(x - q, y - z, x + q, y + z, 2 * e, 2 * e, p); for (int i = -1; i < 2; i++) c.drawPoint(x + i * 3.6f * e, y - 1.5f * e, p); c.drawLine(x - 2.6f * e, y + 1.8f * e, x + 2.6f * e, y + 1.8f * e, p); } else if (id == REDUIRE) c.drawLine(x - r, y, x + r, y, p); else if (id == FERMER) { c.drawLine(x - r, y - r, x + r, y + r, p); c.drawLine(x + r, y - r, x - r, y + r, p); }
            else { float k = 1.8f * e; Titre q = b.titre(); if (q == null || q.flotte()) c.drawRoundRect(x - r, y - r, x + r, y + r, k, k, p); else { float d = Math.round(2 * e); c.drawRoundRect(x - r, y - r + d, x + r - d, y + r, k, k, p); Path l = new Path(); l.moveTo(x - r + d + k, y - r); l.lineTo(x + r - k, y - r); l.quadTo(x + r, y - r, x + r, y - r + k); l.lineTo(x + r, y + r - d - k); c.drawPath(l, p); } } }
    }
}
