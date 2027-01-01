package local.rs4.hud;

import java.io.BufferedReader;
import java.io.File;
import java.io.FileReader;
import java.io.FileWriter;
import java.io.IOException;
import java.util.ArrayList;
import java.util.List;

/**
 * Two small files. "hud" is written by control.sh, "hud.pos" by the overlay
 * itself when it is moved. Unknown or damaged lines fall back to defaults.
 */
final class Config {
    static final int LEFT = 0, RIGHT = 1;
    static final int EDGE = 0, MINI = 1;
    static final List<String> METRICS = java.util.Arrays.asList("cpu", "gpu", "chip", "board", "batt", "ram", "power", "hz", "ping");
    static final int LIMIT = 4;

    int size, alpha, rate;
    int revision;
    /** on: show the readings. lock: guard the notification panel, open after this many swipes. */
    boolean on, lock, warn, capture;
    /** Tell the touch chip how the screen is turned while playing. */
    boolean grip;
    int swipes;
    int accent, accent2, base;
    final List<String> items = new ArrayList<>();

    int view = MINI, side = LEFT;
    /** Height on screen from 0 (top) to 1000, upright and in landscape. */
    int upright = 180, wide = 420;

    private final File file, place;
    private long stamp = -1;
    private String look = "";

    Config(String folder) {
        file = new File(folder, "hud");
        place = new File(folder, "hud.pos");
        reset();
        readPlace();
    }

    private void reset() {
        size = 100;
        alpha = 80;
        rate = 1000;
        on = lock = warn = capture = true;
        grip = false;
        swipes = 3;
        accent = 0xffa5adff;
        accent2 = 0xffee9aff;
        base = 0xff10131f;
        items.clear();
        items.add("cpu");
        items.add("gpu");
        items.add("chip");
    }

    /** True when the picture has to be drawn differently. Mostly costs one stat(). */
    boolean refresh() {
        long now = file.lastModified() ^ (file.length() << 48);
        if (now == stamp) return false;
        stamp = now;
        revision++;
        reset();
        for (String line : lines(file)) {
            int cut = line.indexOf('=');
            if (cut > 0) accept(line.substring(0, cut), line.substring(cut + 1).trim());
        }
        String before = look;
        look = size + " " + alpha + " " + capture + " " + accent + " " + accent2 + " " + base + " " + items;
        return !look.equals(before);
    }

    private void accept(String key, String value) {
        if ("size".equals(key)) size = number(value, 70, 150, size);
        else if ("alpha".equals(key)) alpha = number(value, 20, 100, alpha);
        else if ("rate".equals(key)) rate = number(value, 1000, 5000, rate);
        else if ("on".equals(key)) on = !"0".equals(value);
        else if ("lock".equals(key)) lock = !"0".equals(value);
        else if ("warn".equals(key)) warn = !"0".equals(value);
        else if ("grip".equals(key)) grip = "1".equals(value);
        else if ("swipes".equals(key)) swipes = number(value, 2, 4, swipes);
        else if ("capture".equals(key)) capture = !"0".equals(value);
        else if ("items".equals(key)) {
            items.clear();
            for (String item : value.split(","))
                if (items.size() < LIMIT && METRICS.contains(item) && !items.contains(item)) items.add(item);
        } else if ("color".equals(key)) {
            String[] part = value.split("-");
            if (part.length != 3) return;
            try {
                int one = Integer.parseInt(part[0], 16), two = Integer.parseInt(part[1], 16), three = Integer.parseInt(part[2], 16);
                accent = 0xff000000 | one;
                accent2 = 0xff000000 | two;
                base = 0xff000000 | three;
            } catch (NumberFormatException ignored) {
            }
        }
    }

    /** Keep tap order. The existing list remains authoritative until the write succeeds. */
    String toggled(String metric) {
        if (!METRICS.contains(metric)) return null;
        List<String> next = new ArrayList<>(items);
        if (!next.remove(metric)) {
            if (next.size() >= LIMIT) return null;
            next.add(metric);
        }
        return next.isEmpty() ? "none" : String.join(",", next);
    }

    private void readPlace() {
        for (String line : lines(place)) {
            String[] part = line.split(" ");
            if (part.length != 4) continue;
            view = number(part[0], 0, 1, view);
            side = number(part[1], 0, 1, side);
            upright = number(part[2], 0, 1000, upright);
            wide = number(part[3], 0, 1000, wide);
        }
    }

    /** Written only after the user moved something. */
    void savePlace() {
        save(place, view + " " + side + " " + upright + " " + wide + "\n");
    }

    /** The old file stays complete until the new one is. */
    static void save(File file, String text) {
        File fresh = new File(file.getPath() + ".new");
        try (FileWriter out = new FileWriter(fresh)) {
            out.write(text);
        } catch (IOException error) {
            fresh.delete();
            return;
        }
        fresh.renameTo(file);
    }

    static int number(String text, int low, int high, int other) {
        try {
            return Math.max(low, Math.min(high, Integer.parseInt(text.trim())));
        } catch (NumberFormatException error) {
            return other;
        }
    }

    static List<String> lines(File from) {
        List<String> all = new ArrayList<>();
        try (BufferedReader in = new BufferedReader(new FileReader(from))) {
            String line;
            while (all.size() < 5000 && (line = in.readLine()) != null) all.add(line);
        } catch (IOException ignored) {
        }
        return all;
    }
}
