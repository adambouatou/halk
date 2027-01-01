package org.halk.shell;
import android.app.Application; import android.content.*; import android.os.*; import android.util.Log;
/** Debut de l'interface. Apres trois arrets en cinq minutes, l'ecran d'accueil d'origine d'Android reprend la main. */
public final class Depart extends Application {
    @Override public void onCreate() { super.onCreate(); android.view.ThreadedRenderer.sRendererEnabled = false; /* tout est dessine par le processeur : OpenGL prendrait 20 Mo pour rien */ SharedPreferences p = createDeviceProtectedStorageContext().getSharedPreferences("departs", 0);
        /* l'accueil d'origine a la main : rien ne s'affiche, et le retour repartira d'un compte neuf */ if ("1".equals(SystemProperties.get("halk.interface.secours", "0"))) { p.edit().clear().commit(); Log.w(Coeur.T, "SECOURS : en attente"); return; }
        long n = SystemClock.elapsedRealtime(); String[] l = p.getString("heures", "").split(" "); StringBuilder s = new StringBuilder(); int k = 0; String b = String.valueOf(android.provider.Settings.Global.getInt(getContentResolver(), android.provider.Settings.Global.BOOT_COUNT, 0)); if (b.equals(p.getString("demarrage", ""))) for (String t : l) if (!t.isEmpty() && n - Long.parseLong(t) < 300000) { s.append(t).append(' '); k++; }
        /* le premier depart apres l'allumage n'est pas un arret */ if (b.equals(p.getString("demarrage", ""))) { s.append(n); k++; }
        p.edit().putString("heures", s.toString()).putString("demarrage", b).commit(); if (k >= 3) { Log.e(Coeur.T, "SECOURS : trois arrets en cinq minutes"); android.provider.Settings.Global.putInt(getContentResolver(), "halk_panneaux", -1); SystemProperties.set("halk.interface.secours", "1"); return; }
        new Handler(Looper.getMainLooper()).post(() -> Coeur.demarre(this)); }
}
