package local.rs4.widget;

import android.content.BroadcastReceiver;
import android.content.ContentResolver;
import android.content.Context;
import android.content.Intent;
import android.os.SystemClock;
import android.provider.Settings;

/** One local observer notification from an Android-managed process. No setting is written. */
public final class GameModeSync extends BroadcastReceiver {
    private static final String MODE = "transsion_game_function_mode";

    // A broadcast can still be delivered after the shell command has timed out.
    static boolean current(int expected, int actual, int active, long sent, long now) {
        return (expected == 1 || expected == 2) && expected == actual && active == 1
                && sent > 0 && sent <= now && now - sent < 4000;
    }

    @Override public void onReceive(Context context, Intent intent) {
        if (!isOrderedBroadcast() || !"local.rs4.widget.SYNC_MLBB".equals(intent.getAction())) return;
        try {
            ContentResolver resolver = context.getContentResolver();
            int mode = intent.getIntExtra("mode", -1);
            long sent = intent.getLongExtra("sent", -1);
            int actual = Settings.Secure.getInt(resolver, MODE, -1);
            int active = Settings.Global.getInt(resolver, "transsion_game_mode", -1);
            if (!current(mode, actual, active, sent, SystemClock.elapsedRealtime())) {
                setResult(0, "RS4:skip", null);
                return;
            }
            // Flag 0: notify observers only, without requesting a network sync.
            resolver.notifyChange(Settings.Secure.getUriFor(MODE), null, 0);
            setResult(1, "RS4:sent", null);
            Journal.add(context, "I", "MLBB: notifikasi mode XArena " + mode + " dikirim ke Android.");
        } catch (RuntimeException error) {
            setResult(0, "RS4:error", null);
            Journal.add(context, "W", "MLBB: gagal meminta baca ulang. " + Journal.site(error));
        }
    }
}
