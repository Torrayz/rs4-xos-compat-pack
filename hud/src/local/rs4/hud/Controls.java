package local.rs4.hud;

import android.os.Handler;
import java.io.BufferedReader;
import java.io.File;
import java.io.IOException;
import java.io.InputStreamReader;

/**
 * Buttons of the full panel. Only the module's control.sh changes preferences
 * or applies temporary game controls. No subprocess until Alat or a tap.
 */
final class Controls {
    interface Listener { void changed(); }
    interface Answer { void come(String text, boolean good); }

    boolean wifi, reading, failed;
    String net = "", data = "", touch = "";
    /** Button being applied, the last one that was pressed, and its answer. */
    String pending = "", last = "", note = "";

    private final String script;
    private final Handler handler;
    private final Listener listener;
    private final int pid;

    Controls(String script, Handler handler, Listener listener, int pid) {
        this.script = script;
        this.handler = handler;
        this.listener = listener;
        this.pid = pid;
    }

    void read() {
        if (pid <= 0 || reading || session(pending)) return;
        reading = true;
        net = data = touch = "";
        start("", "play");
    }

    private static boolean session(String name) {
        return "wifi".equals(name) || "data".equals(name) || "touch".equals(name);
    }

    void press(String name, String value) {
        if (!pending.isEmpty()) return;
        boolean session = session(name);
        if (session && (pid <= 0 || reading)) return;
        note = "";
        failed = false;
        last = name;
        if (session) start(name, "play", name, value, Integer.toString(pid));
        else start(name, "play", name, value);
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

    /** The HUD preferences themselves are read back by Config, never guessed. */
    private void finish(String name, String answer, boolean good) {
        if (name.isEmpty()) reading = false;
        else {
            pending = "";
            failed = !good;
        }
        for (String line : answer.split("\n")) {
            int cut = line.indexOf('=');
            String key = cut > 0 ? line.substring(0, cut) : "", value = line.substring(cut + 1);
            if ("wifi".equals(key)) wifi = "on".equals(value);
            else if ("data".equals(key)) data = value;
            else if ("touch".equals(key)) touch = value;
            else if ("net".equals(key)) net = value;
            else if (line.length() > 0 && !name.isEmpty()) note = line;
        }
        if (!good && name.length() > 0 && note.length() == 0) note = "Belum berhasil. Coba lagi.";
        listener.changed();
    }
}
