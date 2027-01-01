package local.rs4.widget;

import android.app.Activity;
import android.app.AlertDialog;
import android.appwidget.AppWidgetManager;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.ComponentName;
import android.content.DialogInterface;
import android.os.Bundle;
import android.os.Handler;
import android.widget.Toast;
import java.io.File;
import java.lang.ref.WeakReference;

/**
 * The icon in the app list: opens the dashboard of the module. With "pin" it offers
 * a widget to the launcher instead, which then asks where it should go.
 */
public final class Open extends Activity implements Runnable {
    private static final int LOOK = 100, PATIENCE = 25;
    private final Handler later = new Handler();
    private File asked;
    private int looks;
    private boolean accepted;
    private static WeakReference<Open> waiting = new WeakReference<>(null);

    static void failed(String ticket) {
        Open screen = waiting.get();
        if (screen == null || screen.asked == null || !screen.asked.getName().equals(ticket)
                || screen.isFinishing() || !screen.hasWindowFocus()) return;
        screen.later.removeCallbacks(screen);
        screen.showLog();
    }

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        if (Journal.LOG.equals(getIntent().getAction())) {
            showLog();
            return;
        }
        String pin = getIntent().getStringExtra("pin");
        if (pin != null) {
            pin(pin);
            finish();
            return;
        }
        asked = Board.of(this).ask("open.home");
        if (asked == null) {
            showLog();
            return;
        }
        waiting = new WeakReference<>(this);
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
        Journal.add(this, offered ? "I" : "W", offered ? "Permintaan widget dikirim ke launcher" : "Launcher tidak menawarkan pemasangan widget");
        if (!offered) Toast.makeText(this, "Tekan lama beranda, pilih Widget, lalu RS4", Toast.LENGTH_LONG).show();
    }

    /** The module takes the note away as soon as it has read it. */
    @Override public void run() {
        // The worker taking the note only acknowledges delivery. If the manager
        // really opened we will have lost the foreground before this check.
        if (!asked.exists()) {
            if (!accepted) {
                accepted = true;
                later.postDelayed(this, 1800);
            } else if (hasWindowFocus()) {
                Journal.add(this, "E", "Permintaan diterima, tetapi dashboard tidak muncul. Periksa manager.");
                showLog();
            } else finish();
        }
        else if (++looks < PATIENCE) later.postDelayed(this, LOOK);
        else {
            asked.delete();
            Journal.add(this, "E", "Modul tidak menjawab dalam 2,5 detik. Periksa ReSukiSU.");
            showLog();
        }
    }

    @Override protected void onStop() {
        super.onStop();
        if (asked != null) {
            later.removeCallbacks(this);
            finish();
        }
    }

    private void showLog() {
        if (waiting.get() == this) waiting.clear();
        final String text = Journal.display(this);
        AlertDialog sheet = new AlertDialog.Builder(this).setTitle(R.string.log).setMessage(text)
                .setPositiveButton("Tutup", null)
                .setNeutralButton("Salin", new DialogInterface.OnClickListener() {
                    @Override public void onClick(DialogInterface dialog, int which) {
                        getSystemService(ClipboardManager.class).setPrimaryClip(ClipData.newPlainText("RS4", text));
                    }
                }).create();
        sheet.setOnDismissListener(new DialogInterface.OnDismissListener() {
            @Override public void onDismiss(DialogInterface dialog) { finish(); }
        });
        sheet.show();
    }

    @Override protected void onDestroy() {
        if (waiting.get() == this) waiting.clear();
        later.removeCallbacksAndMessages(null);
        super.onDestroy();
    }
}
