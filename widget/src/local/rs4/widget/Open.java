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
        if (!asked.exists()) finish();
        else if (++looks < PATIENCE) later.postDelayed(this, LOOK);
        else {
            asked.delete();
            Journal.add(this, "E", "Modul tidak menjawab dalam 2,5 detik. Periksa ReSukiSU.");
            showLog();
        }
    }

    private void showLog() {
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
        later.removeCallbacksAndMessages(null);
        super.onDestroy();
    }
}
