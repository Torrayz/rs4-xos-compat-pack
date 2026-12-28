package local.rs4.widget;

import android.app.Activity;
import android.appwidget.AppWidgetManager;
import android.content.ComponentName;
import android.os.Bundle;
import android.os.Handler;
import android.widget.Toast;
import java.io.File;

/**
 * The icon in the app list: opens the dashboard of the module. With "pin" it offers
 * a widget to the launcher instead, which then asks where it should go.
 */
public final class Open extends Activity implements Runnable {
    private static final int LOOK = 100, PATIENCE = 25;
    private final Handler later = new Handler();
    private File asked;
    private int looks;

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        String pin = getIntent().getStringExtra("pin");
        if (pin != null) {
            pin(pin);
            finish();
            return;
        }
        asked = Board.of(this).ask("open.home");
        later.postDelayed(this, LOOK);
    }

    private void pin(String kind) {
        Class<?> card = "small".equals(kind) ? Card.Small.class : "slim".equals(kind) ? Card.Slim.class : Card.class;
        AppWidgetManager manager = AppWidgetManager.getInstance(this);
        boolean offered = false;
        try {
            offered = manager.isRequestPinAppWidgetSupported() && manager.requestPinAppWidget(new ComponentName(this, card), null, null);
        } catch (RuntimeException ignored) {
        }
        if (!offered) Toast.makeText(this, "Tekan lama beranda, pilih Widget, lalu RS4", Toast.LENGTH_LONG).show();
    }

    /** The module takes the note away as soon as it has read it. */
    @Override public void run() {
        if (asked == null || !asked.exists()) finish();
        else if (++looks < PATIENCE) later.postDelayed(this, LOOK);
        else {
            asked.delete();
            Toast.makeText(this, "Modul RS4 tidak aktif. Periksa di ReSukiSU", Toast.LENGTH_LONG).show();
            finish();
        }
    }

    @Override protected void onDestroy() {
        later.removeCallbacksAndMessages(null);
        super.onDestroy();
    }
}
