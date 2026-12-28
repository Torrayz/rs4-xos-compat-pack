package local.rs4.hud;

import android.os.Handler;
import java.io.BufferedReader;
import java.io.File;
import java.io.IOException;
import java.io.InputStreamReader;

/**
 * Buttons of the full panel. The module's own control.sh does the work and
 * undoes it when the game ends, so the overlay never writes a setting itself.
 */
final class Controls {
    interface Listener { void changed(); }
    interface Answer { void come(String text, boolean good); }

    /** 0 saving, 1 balanced, 2 performance, -1 not read yet. */
    int mode = -1;
    boolean bypass, quiet, wifi, data, lock;
    /** On mobile data: offer to keep that for the game instead of the Wi-Fi switch. */
    boolean mobile;
    /** Button being applied, and the answer of the last one. */
    String pending = "", note = "";

    private final String script;
    private final Handler handler;
    private final Listener listener;

    Controls(String script, Handler handler, Listener listener) {
        this.script = script;
        this.handler = handler;
        this.listener = listener;
    }

    void read() {
        if (pending.length() == 0) start("", "play");
    }

    void press(String name, String value) {
        if (pending.length() > 0) return;
        note = "";
        start(name, "play", name, value);
        listener.changed();
    }

    private void start(final String name, String... words) {
        if (name.length() > 0) pending = name;
        call(new Answer() {
            @Override public void come(String text, boolean good) {
                finish(name, text, good);
            }
        }, words);
    }

    /** Runs control.sh with these words. The answer comes on the main thread. */
    void call(final Answer answer, final String... words) {
        Thread worker = new Thread("control") {
            @Override public void run() {
                final StringBuilder out = new StringBuilder();
                boolean good = false;
                try {
                    String[] command = new String[words.length + 2];
                    command[0] = "/system/bin/sh";
                    command[1] = script;
                    System.arraycopy(words, 0, command, 2, words.length);
                    Process process = new ProcessBuilder(command).redirectInput(new File("/dev/null")).redirectErrorStream(true).start();
                    try (BufferedReader in = new BufferedReader(new InputStreamReader(process.getInputStream()))) {
                        String line;
                        while ((line = in.readLine()) != null) out.append(line).append('\n');
                    }
                    good = process.waitFor() == 0;
                } catch (IOException | InterruptedException ignored) {
                }
                final boolean done = good;
                if (answer != null) handler.post(new Runnable() {
                    @Override public void run() {
                        answer.come(out.toString(), done);
                    }
                });
            }
        };
        worker.setDaemon(true);
        worker.start();
    }

    /** Every answer ends with the current state; other lines are for people. */
    private void finish(String name, String answer, boolean good) {
        if (pending.equals(name)) pending = "";
        for (String line : answer.split("\n")) {
            int cut = line.indexOf('=');
            String key = cut > 0 ? line.substring(0, cut) : "", value = line.substring(cut + 1);
            boolean on = "on".equals(value);
            if ("mode".equals(key)) mode = Config.number(value, -1, 2, -1);
            else if ("bypass".equals(key)) bypass = on;
            else if ("quiet".equals(key)) quiet = on;
            else if ("wifi".equals(key)) wifi = on;
            else if ("data".equals(key)) data = on;
            else if ("lock".equals(key)) lock = on;
            else if ("net".equals(key)) mobile = "data".equals(value);
            else if (line.length() > 0) note = line;
        }
        if (!good && name.length() > 0 && note.length() == 0) note = "Belum berhasil. Coba lagi.";
        listener.changed();
    }
}
