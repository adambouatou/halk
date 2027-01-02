package org.halk.parametres;
import static org.halk.parametres.Ui.t;
import android.content.*; import android.os.*;
/** Niveau et economie d'energie. */
public final class Batterie extends Fenetre.Page {
    static boolean presente(Context c) { Intent i = c.registerReceiver(null, new IntentFilter(Intent.ACTION_BATTERY_CHANGED)); return i != null && i.getBooleanExtra(BatteryManager.EXTRA_PRESENT, false); }
    private int vu = -1; @Override void cree() { ecoute(Intent.ACTION_BATTERY_CHANGED, PowerManager.ACTION_POWER_SAVE_MODE_CHANGED); } @Override void recoit(Intent i) { int n = i.getIntExtra(BatteryManager.EXTRA_LEVEL, -2) * 10 + i.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0); if (n != vu) { vu = n; f.bientot(); } }
    @Override void montre() { Intent i = f.registerReceiver(null, new IntentFilter(Intent.ACTION_BATTERY_CHANGED)); int n = i == null ? 0 : i.getIntExtra(BatteryManager.EXTRA_LEVEL, 0) * 100 / Math.max(1, i.getIntExtra(BatteryManager.EXTRA_SCALE, 100)); boolean c = i != null && i.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0) != 0; PowerManager p = service(PowerManager.class); java.time.Duration r = c ? null : p.getBatteryDischargePrediction(); u.ligne("battery_9", n + " %", c ? t("Branchée", "Plugged in") : r != null ? t("Encore environ ", "About ") + r.toHours() + " h " + r.toMinutes() % 60 + " min" : t("Sur batterie", "On battery"), u.jauge(n / 100f, 210), null);
        u.bascule("timer", t("Économie d’énergie", "Power saving"), t("Réduit les tâches en arrière-plan", "Reduces background tasks"), p.isPowerSaveMode(), v -> f.fais(() -> p.setPowerSaveModeEnabled(v))); }
}
