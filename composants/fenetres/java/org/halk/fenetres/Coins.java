package org.halk.fenetres;
import android.graphics.PixelFormat; import android.opengl.*; import android.view.View;
/** Coins du bas d'une vue dessinee par OpenGL (Galerie) : sa surface est sous la fenetre, l'arrondi de la fenetre ne la coupe pas. */
public final class Coins {
    private Coins() { }
    private static boolean flotte(View v) { return v.getResources().getConfiguration().windowConfiguration.getWindowingMode() == 5; }
    /** La transparence ne sert qu'aux coins d'une fenetre : agrandie, la surface reste opaque, plus rapide a afficher. */
    public static void format(GLSurfaceView v) { Boolean f = flotte(v); if (f.equals(v.getTag())) return; v.setTag(f); v.getHolder().setFormat(f ? PixelFormat.TRANSLUCENT : PixelFormat.RGB_888); }
    /** Fil OpenGL, apres chaque image. */
    public static void coupe(GLSurfaceView v) { boolean f = flotte(v); if (!Boolean.valueOf(f).equals(v.getTag())) v.post(() -> format(v)); if (!f) return;
        int[] b = new int[4]; float[] c = new float[4]; boolean s = GLES20.glIsEnabled(GLES20.GL_SCISSOR_TEST); GLES20.glGetIntegerv(GLES20.GL_SCISSOR_BOX, b, 0); GLES20.glGetFloatv(GLES20.GL_COLOR_CLEAR_VALUE, c, 0);
        GLES20.glEnable(GLES20.GL_SCISSOR_TEST); GLES20.glClearColor(0, 0, 0, 0); float r = 12 * Titre.echelle(v.getContext()); int w = v.getWidth();
        for (int y = 0; y < r; y++) { double h = r - y - .5; int d = (int) Math.round(r - Math.sqrt(Math.max(0, r * r - h * h))); if (d <= 0) break; GLES20.glScissor(0, y, d, 1); GLES20.glClear(GLES20.GL_COLOR_BUFFER_BIT); GLES20.glScissor(w - d, y, d, 1); GLES20.glClear(GLES20.GL_COLOR_BUFFER_BIT); }
        GLES20.glClearColor(c[0], c[1], c[2], c[3]); GLES20.glScissor(b[0], b[1], b[2], b[3]); if (!s) GLES20.glDisable(GLES20.GL_SCISSOR_TEST); }
}
