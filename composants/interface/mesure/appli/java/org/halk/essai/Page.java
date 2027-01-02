package org.halk.essai;
import android.app.Activity; import android.graphics.*; import android.os.Bundle; import android.util.Log; import android.view.*; import android.widget.*;
/** Petite application de telephone : note les gestes recus, comme TikTok ou un jeu les verraient. */
public class Page extends Activity {
    int page; static void note(String s) { Log.i("ESSAI", s); }
    @Override public void onCreate(Bundle b) { super.onCreate(b); LinearLayout l = new LinearLayout(this); l.setOrientation(1); EditText t = new EditText(this); t.setHint("texte"); l.addView(t, -1, -2); l.addView(new Vue(), -1, 0); ((LinearLayout.LayoutParams) l.getChildAt(1).getLayoutParams()).weight = 1; setContentView(l); l.getChildAt(1).requestFocus(); }
    class Vue extends View { GestureDetector g; ScaleGestureDetector z; Paint p = new Paint(1); String dernier = "";
        Vue() { super(Page.this); setFocusable(true); setFocusableInTouchMode(true); g = new GestureDetector(Page.this, new GestureDetector.SimpleOnGestureListener() {
            @Override public boolean onDown(MotionEvent e) { return true; }
            @Override public boolean onFling(MotionEvent a, MotionEvent b, float x, float y) { if (Math.abs(y) > Math.abs(x)) { page += y < 0 ? 1 : -1; dit(y < 0 ? "SUIVANTE " + page : "PRECEDENTE " + page); } else dit(x < 0 ? "DROITE" : "GAUCHE"); return true; }
            @Override public boolean onSingleTapConfirmed(MotionEvent e) { dit("CLIC " + Math.round(100 * e.getX() / getWidth()) + " " + Math.round(100 * e.getY() / getHeight())); return true; } @Override public boolean onDoubleTap(MotionEvent e) { dit("DOUBLE"); return true; } });
            z = new ScaleGestureDetector(Page.this, new ScaleGestureDetector.SimpleOnScaleGestureListener() { @Override public void onScaleEnd(ScaleGestureDetector d) { dit("PINCE"); } }); }
        void dit(String s) { dernier = s; note(s); invalidate(); }
        @Override public boolean onTouchEvent(MotionEvent e) { if (e.getActionMasked() != MotionEvent.ACTION_MOVE || e.getPointerCount() > 1) note("DOIGTS " + e.getPointerCount() + " " + MotionEvent.actionToString(e.getAction()) + " src " + Integer.toHexString(e.getSource())); z.onTouchEvent(e); if (e.getPointerCount() == 1) g.onTouchEvent(e); return true; }
        @Override protected void onDraw(Canvas c) { c.drawColor(Color.HSVToColor(new float[]{(page * 47 + 3600) % 360, .55f, .5f})); p.setColor(-1); p.setTextSize(getHeight() / 9f); c.drawText("Video " + page, getWidth() * .08f, getHeight() * .5f, p); p.setTextSize(getHeight() / 18f); c.drawText(dernier, getWidth() * .08f, getHeight() * .65f, p); } }
}
