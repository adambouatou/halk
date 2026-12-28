package org.halk.shell;
import android.app.Activity; import android.os.Bundle; import android.view.KeyEvent;
/** Super et une touche : Android ouvre l'activite associee dans sa table (bookmarks), sans rien afficher. Le nom de l'activite est celui de la touche. */
public final class Raccourci extends Activity {
    @Override protected void onCreate(Bundle b) { super.onCreate(b); String n = getComponentName().getClassName(); int k = KeyEvent.keyCodeFromString("KEYCODE_" + n.substring(n.length() - 1)); Coeur.demarre(getApplicationContext()); finish(); overridePendingTransition(0, 0); Coeur.moi.poste(() -> Coeur.moi.raccourci(k)); }
}
