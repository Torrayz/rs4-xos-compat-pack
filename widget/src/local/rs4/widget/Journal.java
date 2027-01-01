package local.rs4.widget;

import android.app.Application;
import android.content.Context;
import android.content.SharedPreferences;
import android.text.format.DateFormat;

/** Private to RS4. Only actions, failures and crash sites, never the contents of a card. */
public final class Journal extends Application {
    static final String LOG = "local.rs4.widget.LOG", CLEAR = "local.rs4.widget.CLEAR";
    private static final int LIMIT = 48;

    @Override public void onCreate() {
        super.onCreate();
        final Thread.UncaughtExceptionHandler previous = Thread.getDefaultUncaughtExceptionHandler();
        if (previous == null) return;
        Thread.setDefaultUncaughtExceptionHandler(new Thread.UncaughtExceptionHandler() {
            @Override public void uncaughtException(Thread thread, Throwable error) {
                try {
                    save(Journal.this, "E", "Crash: " + site(error), true);
                } finally {
                    previous.uncaughtException(thread, error);
                }
            }
        });
    }

    // Android wraps exceptions from activities and receivers. Find the actual
    // failure without copying exception messages, which can contain user data.
    static String site(Throwable error) {
        String at = error.getClass().getSimpleName();
        for (int depth = 0; error != null && depth < 8; depth++, error = error.getCause()) {
            for (StackTraceElement frame : error.getStackTrace()) {
                if (!frame.getClassName().startsWith("local.rs4.widget.")) continue;
                at = error.getClass().getSimpleName() + " di " + frame.getFileName() + ":" + frame.getLineNumber() + " " + frame.getMethodName();
                break;
            }
        }
        return at;
    }

    private static SharedPreferences prefs(Context context) {
        return context.getSharedPreferences("diagnostic", MODE_PRIVATE);
    }

    static void add(Context context, String level, String text) {
        save(context, level, text, false);
    }

    private static synchronized void save(Context context, String level, String text, boolean crash) {
        try {
            SharedPreferences.Editor edit = prefs(context).edit().putString("events", prepend(read(context), level, text));
            if (crash) edit.commit(); else edit.apply();
        } catch (RuntimeException ignored) {
            // A storage error must not break the launcher or the crash handler.
        }
    }

    static String prepend(String old, String level, String text) {
        text = text.substring(0, Math.min(150, text.length())).replaceAll("[;|\\p{Cntrl}]", " ");
        int end = -1;
        for (int i = 1; i < LIMIT; i++) {
            end = old.indexOf(';', end + 1);
            if (end < 0) break;
        }
        if (end >= 0) old = old.substring(0, end);
        String row = System.currentTimeMillis() + "|" + level + "|APK|" + text;
        return old.isEmpty() ? row : row + ";" + old;
    }

    static String read(Context context) {
        return prefs(context).getString("events", "");
    }

    static synchronized boolean clear(Context context) {
        return prefs(context).edit().remove("events").commit();
    }

    /** Also available when neither the manager nor its dashboard can open. */
    static String display(Context context) {
        try {
            return format(read(context));
        } catch (RuntimeException unavailable) {
            return "Log APK tidak bisa dibaca. Periksa penyimpanan.";
        }
    }

    static String format(String events) {
        StringBuilder out = new StringBuilder();
        for (String row : events.split(";")) {
            String[] fields = row.split("\\|", 4);
            if (fields.length != 4) continue;
            try {
                out.append(DateFormat.format("dd/MM HH:mm:ss", Long.parseLong(fields[0])));
            } catch (NumberFormatException invalid) {
                continue;
            }
            out.append(" · ").append("I".equals(fields[1]) ? "Info" : "S".equals(fields[1]) ? "Berhasil" :
                    "W".equals(fields[1]) ? "Peringatan" : "Gagal");
            out.append('\n').append(fields[3]).append("\n\n");
        }
        return out.length() == 0 ? "Belum ada catatan APK." : out.toString().trim();
    }
}
