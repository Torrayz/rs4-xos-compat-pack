package local.rs4.hud;

import android.graphics.Canvas;
import android.graphics.DashPathEffect;
import android.graphics.LinearGradient;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.Shader;

/** The full view: graph, gauges and the controls that make sense in a game. */
final class Panel {
    private static final String PIN = "M9 3h6l-1 6 4 4v2H6v-2l4-4-1-6ZM12 15v6";
    private static final String HIDE_LEFT = "M4 4v16M20 12H9M13 7l-5 5 5 5", HIDE_RIGHT = "M20 4v16M4 12h11M11 7l5 5-5 5";
    private static final String CLOSE = "M6 6l12 12M18 6 6 18";
    private static final String BOLT = "M14 2 4 14h7l-1 8 10-12h-7Z";
    private static final String QUIET = "M6 17h12l-1.5-2.5V10a4.5 4.5 0 0 0-9 0v4.500ZM10 20h4M4 4l16 16";
    private static final String WIFI = "M2 9a15 15 0 0 1 20 0M5.500 12.800a10 10 0 0 1 13 0M9 16.500a5 5 0 0 1 6 0M12 20h.02";
    private static final String DATA = "M8 20V5M3.500 9.500 8 5l4.500 4.500M16 4v15M11.500 14.500 16 19l4.500-4.500";
    private static final String BROOM = "M14 4l6 6M11 7l6 6-5 7H4l-1-3 8-10ZM8 20l3-5M5 16l3 4";
    private static final String[] MODES = {"Hemat", "Seimbang", "Performa"};
    private static final String[] MODE_VALUES = {"0", "1", "2"};
    private static final int TOOLS = 5;

    private final Style style;
    private final Sensors now;
    private final Stats stats;
    private final Controls controls;
    private final String title;
    private final boolean wide;
    private final int side;
    boolean pinned;
    int seconds, refresh;

    // Touch areas in units: left, top, right, bottom, then what they do.
    private final float[][] areas = new float[12][];
    private final String[] actions = new String[12];
    private int count;

    Panel(Style style, Sensors now, Stats stats, Controls controls, String title, boolean wide, int side) {
        this.style = style;
        this.now = now;
        this.stats = stats;
        this.controls = controls;
        this.title = title;
        this.wide = wide;
        this.side = side;
    }

    static float unitsWide(boolean wide) {
        return wide ? 448 : 328;
    }

    static float unitsHigh(boolean wide) {
        return wide ? 236 : 414;
    }

    private float px(float units) {
        return style.px(units);
    }

    /** What is under the finger, or null. */
    String hit(float x, float y) {
        float left = x / style.unit, top = y / style.unit;
        for (int i = 0; i < count; i++) {
            float[] a = areas[i];
            if (left >= a[0] && left < a[2] && top >= a[1] && top < a[3]) return actions[i];
        }
        return null;
    }

    private void area(float left, float top, float right, float bottom, String action) {
        areas[count] = new float[]{left, top, right, bottom};
        actions[count++] = action;
    }

    void paint(Canvas canvas) {
        count = 0;
        float width = unitsWide(wide), high = unitsHigh(wide);
        style.block(canvas, 0, 0, px(width), px(high), 24, Style.fade(style.config.base, Math.max(.9f, style.config.alpha / 100f)));
        // A soft light of the theme colour in the corner of the chosen side.
        style.fill.setColor(0xffffffff);
        style.fill.setShader(new LinearGradient(side == Config.LEFT ? 0 : px(width), 0, px(width / 2), px(high * .8f),
                Style.fade(style.config.accent, .2f), 0, Shader.TileMode.CLAMP));
        style.box.set(0, 0, px(width), px(high));
        canvas.drawRoundRect(style.box, px(24), px(24), style.fill);
        style.fill.setShader(null);
        style.outline(canvas, 0, 0, px(width), px(high), 24, 0x24ffffff);

        header(canvas, 14, width - 10);
        if (wide) {
            speed(canvas, 14, 48, 214);
            graph(canvas, 14, 104, 214, 172);
            rings(canvas, 226, 48, 434);
            strip(canvas, 226, 132, 434);
            modes(canvas, 14, 182, 220, 222);
            tools(canvas, 228, 182, 434, 222);
        } else {
            speed(canvas, 14, 48, 314);
            graph(canvas, 14, 106, 314, 182);
            rings(canvas, 14, 194, 314);
            strip(canvas, 14, 278, 314);
            modes(canvas, 14, 326, 314, 360);
            tools(canvas, 14, 366, 314, 402);
        }
    }

    private void header(Canvas canvas, float left, float right) {
        String name = title;
        while (name.length() > 4 && style.measure(name, 14.5f, Style.BOLD) > px(wide ? 150 : 96)) name = name.substring(0, name.length() - 2) + "…";
        style.write(canvas, name, px(left), px(30), 14.5f, Style.BOLD, Style.TEXT, Paint.Align.LEFT);
        float x = left + style.measure(name, 14.5f, Style.BOLD) / style.unit + 8;
        String clock = seconds >= 3600 ? seconds / 3600 + ":" + two(seconds / 60 % 60) + ":" + two(seconds % 60) : seconds / 60 + ":" + two(seconds % 60);
        float room = style.measure(clock, 10.5f, Style.MEDIUM) / style.unit + 16;
        style.block(canvas, px(x), px(15), px(x + room), px(35), 10, Style.fade(style.config.accent, .2f));
        style.write(canvas, clock, px(x + room / 2), px(28.800f), 10.5f, Style.MEDIUM, style.config.accent, Paint.Align.CENTER);

        button(canvas, right - 26, CLOSE, "close", false);
        button(canvas, right - 60, side == Config.LEFT ? HIDE_LEFT : HIDE_RIGHT, "edge", false);
        button(canvas, right - 94, PIN, "pin", pinned);
    }

    private static String two(int value) {
        return value < 10 ? "0" + value : Integer.toString(value);
    }

    private void button(Canvas canvas, float x, String icon, String action, boolean on) {
        if (on) style.block(canvas, px(x - 14), px(11), px(x + 14), px(39), 10, Style.fade(style.config.accent, .28f));
        style.icon(canvas, icon, px(x), px(25), 17, on ? style.config.accent : Style.MUTED);
        area(x - 17, 6, x + 17, 44, action);
    }

    private void speed(Canvas canvas, float left, float top, float right) {
        // A still picture: a quiet zero instead of a loud dash.
        boolean still = now.fps <= 0;
        String fps = still ? "0" : Style.show(now.fps);
        style.write(canvas, fps, px(left - 1), px(top + 40), 46, Style.BOLD, still ? 0x59ffffff : Style.pace(now.fps, now.goal), Paint.Align.LEFT);
        float x = left + style.measure(fps, 46, Style.BOLD) / style.unit + 5;
        style.write(canvas, "FPS", px(x), px(top + 25), 10.5f, Style.BOLD, Style.TEXT, Paint.Align.LEFT);
        style.write(canvas, still ? "diam" : now.goal > 0 ? "/ " + now.goal : "", px(x), px(top + 39), 9.5f, Style.MEDIUM, Style.MUTED, Paint.Align.LEFT);
        String[] names = {"RATA", "RENDAH", "STABIL"};
        String[] values = {Style.show(stats.average()), Style.show(stats.lowest()), Chip.part(stats.steady())};
        float cell = wide ? 31 : 48;
        for (int i = 0; i < 3; i++) {
            float middle = right - cell * (2 - i) - cell / 2;
            style.write(canvas, values[i], px(middle), px(top + 25), wide ? 11.2f : 15, Style.BOLD, Style.TEXT, Paint.Align.CENTER);
            style.write(canvas, names[i], px(middle), px(top + 38), wide ? 6.6f : 8, Style.MEDIUM, Style.MUTED, Paint.Align.CENTER);
        }
    }

    private void graph(Canvas canvas, float left, float top, float right, float bottom) {
        style.block(canvas, px(left), px(top), px(right), px(bottom), 12, 0x12ffffff);
        int peak = Math.max(now.goal, 30);
        for (int i = 0; i < stats.filled; i++) peak = Math.max(peak, stats.point(i));
        float floor = px(bottom - 8), rise = px(bottom - top - 18);
        if (now.goal > 0) {
            float y = floor - rise * now.goal / peak;
            style.line.setPathEffect(new DashPathEffect(new float[]{px(3), px(4)}, 0));
            style.line.setStrokeWidth(px(1));
            style.line.setColor(0x4dffffff);
            canvas.drawLine(px(left + 8), y, px(right - 8), y, style.line);
            style.line.setPathEffect(null);
        }
        if (stats.filled < 2) {
            style.write(canvas, "Grafik 1 menit terakhir", px((left + right) / 2), px((top + bottom) / 2 + 3), 9, Style.MEDIUM, Style.MUTED, Paint.Align.CENTER);
            return;
        }
        Path curve = new Path();
        float step = px(right - left - 20) / (Stats.POINTS - 1), start = px(right - 10) - step * (stats.filled - 1), x = 0, y = 0;
        for (int i = 0; i < stats.filled; i++) {
            x = start + step * i;
            y = floor - rise * stats.point(i) / peak;
            if (i == 0) curve.moveTo(x, y); else curve.lineTo(x, y);
        }
        Path area = new Path(curve);
        area.lineTo(x, floor);
        area.lineTo(start, floor);
        area.close();
        style.fill.setColor(0xffffffff);
        style.fill.setShader(new LinearGradient(0, floor - rise, 0, floor, Style.fade(style.config.accent, .42f), Style.fade(style.config.accent, 0), Shader.TileMode.CLAMP));
        canvas.drawPath(area, style.fill);
        style.fill.setShader(null);
        style.line.setColor(0xffffffff);
        style.line.setShader(style.across(start, x));
        style.line.setStrokeWidth(px(2));
        canvas.drawPath(curve, style.line);
        style.line.setShader(null);
        style.fill.setColor(style.config.accent2);
        canvas.drawCircle(x, y, px(3), style.fill);
    }

    private void rings(Canvas canvas, float left, float top, float right) {
        float cell = (right - left) / 4;
        int used = now.ramTotal > 0 ? 100 - 100 * now.ramFree / now.ramTotal : Sensors.NONE;
        gauge(canvas, left + cell * .5f, top, "CPU", Chip.part(now.load[0]), now.load[0], ghz(now.bigMhz), tint(now.load[0], 0));
        gauge(canvas, left + cell * 1.5f, top, "GPU", Chip.part(now.gpu), now.gpu, now.gpuMhz > 0 ? now.gpuMhz + " MHz" : "–", tint(now.gpu, .4f));
        gauge(canvas, left + cell * 2.5f, top, "RAM", Chip.part(used), used, now.ramTotal > 0 ? Chip.tenths(now.ramFree / 1024f) + " GB" : "–", Style.blend(style.config.accent, style.config.accent2, .75f));
        // The chip steps back at 85 degrees, so that is a full ring.
        gauge(canvas, left + cell * 3.5f, top, "CHIP", Chip.heat(now.chip), now.chip == Sensors.NONE ? now.chip : (now.chip - 25) * 100 / 60,
                "papan " + Chip.heat(now.board), Style.level(now.chip, 75, 83));
    }

    private int tint(int value, float part) {
        return value >= 95 ? Style.WARM : Style.blend(style.config.accent, style.config.accent2, part);
    }

    private static String ghz(int mhz) {
        return mhz > 0 ? Chip.tenths(mhz / 1000f) + " GHz" : "–";
    }

    private void gauge(Canvas canvas, float middle, float top, String name, String value, int part, String below, int color) {
        style.ring(canvas, px(middle), px(top + 24), 21, part == Sensors.NONE ? 0 : part / 100f, color);
        style.write(canvas, value, px(middle), px(top + 28), 12, Style.BOLD, Style.TEXT, Paint.Align.CENTER);
        style.write(canvas, name, px(middle), px(top + 45), 7.4f, Style.BOLD, color, Paint.Align.CENTER);
        style.write(canvas, below, px(middle), px(top + 62), 8.6f, Style.MEDIUM, Style.MUTED, Paint.Align.CENTER);
    }

    /** Load of every core, battery and, for a moment, the answer of a button. */
    private void strip(Canvas canvas, float left, float top, float right) {
        style.block(canvas, px(left), px(top), px(right), px(top + 40), 12, 0x12ffffff);
        if (controls.note.length() > 0) {
            String note = controls.note;
            while (note.length() > 8 && style.measure(note, 9.5f, Style.MEDIUM) > px(right - left - 20)) note = note.substring(0, note.length() - 2) + "…";
            style.write(canvas, note, px((left + right) / 2), px(top + 23.500f), 9.5f, Style.MEDIUM, style.config.accent, Paint.Align.CENTER);
            return;
        }
        float x = left + 10;
        for (int core = 1; core <= Sensors.CORES; core++) {
            style.block(canvas, px(x), px(top + 8), px(x + 5), px(top + 32), 2.5f, 0x1fffffff);
            float part = Math.max(.1f, now.load[core] / 100f);
            style.block(canvas, px(x), px(top + 32 - 24 * part), px(x + 5), px(top + 32), 2.5f, core <= 6 ? style.config.accent : style.config.accent2);
            x += core == 6 ? 11 : 8;
        }
        String power = Float.isNaN(now.watts) ? "–" : (now.watts > 0 ? "+" : "−") + Chip.tenths(now.watts) + " W";
        String time = Power.say(now.minutes), ping = now.ping == Sensors.NONE ? "" : " · " + now.ping + " ms";
        int heat = Style.level(now.battery, 42, 46);
        fit(canvas, (wide ? "Bat " : "Baterai ") + Chip.part(now.level) + " · " + Chip.heat(now.battery) + (time.isEmpty() ? "" : " · sisa " + time), x + 5, top + 17.500f, right - 6, heat == Style.GOOD ? Style.TEXT : heat);
        fit(canvas, power + " · " + refresh + " Hz" + ping, x + 5, top + 31, right - 6, Style.MUTED);
    }

    /** One line that gets a little smaller rather than leave its place. */
    private void fit(Canvas canvas, String text, float x, float y, float right, int color) {
        float size = 9.6f;
        while (size > 7 && style.measure(text, size, Style.MEDIUM) > px(right - x)) size -= .2f;
        style.write(canvas, text, px(x), px(y), size, Style.MEDIUM, color, Paint.Align.LEFT);
    }

    private void modes(Canvas canvas, float left, float top, float right, float bottom) {
        style.block(canvas, px(left), px(top), px(right), px(bottom), 12, 0x14ffffff);
        float cell = (right - left - 6) / 3;
        for (int i = 0; i < 3; i++) {
            float x = left + 3 + cell * i;
            boolean on = controls.mode == i, waits = controls.pending.equals("mode");
            if (on) {
                style.fill.setShader(style.across(px(x), px(x + cell)));
                style.fill.setAlpha(waits ? 120 : 255);
                style.box.set(px(x), px(top + 3), px(x + cell), px(bottom - 3));
                canvas.drawRoundRect(style.box, px(10), px(10), style.fill);
                style.fill.setShader(null);
                style.fill.setAlpha(255);
            }
            style.write(canvas, MODES[i], px(x + cell / 2), px((top + bottom) / 2 + 3.600f), 10.5f, Style.BOLD, on ? Style.ink(style.config.accent) : Style.MUTED, Paint.Align.CENTER);
            area(x, top - 4, x + cell, bottom + 2, "mode " + MODE_VALUES[i]);
        }
    }

    private void tools(Canvas canvas, float left, float top, float right, float bottom) {
        float gap = wide ? 4 : 6, cell = (right - left + gap) / TOOLS;
        for (int i = 0; i < TOOLS; i++) {
            // The network button is about the network in use right now.
            String name = i == 0 ? "bypass" : i == 1 ? "quiet" : i == 2 ? "lock" : i == 3 ? controls.mobile ? "data" : "wifi" : "clean";
            String label = i == 0 ? "Bypass" : i == 1 ? "Senyap" : i == 2 ? "Kunci" : i == 3 ? controls.mobile ? "Data" : "Wi-Fi" : wide ? "Bersih" : "Bersihkan";
            String icon = i == 0 ? BOLT : i == 1 ? QUIET : i == 2 ? Note.LOCK : i == 3 ? controls.mobile ? DATA : WIFI : BROOM;
            boolean on = i == 0 ? controls.bypass : i == 1 ? controls.quiet : i == 2 ? controls.lock : i == 3 && (controls.mobile ? controls.data : controls.wifi);
            float x = left + cell * i, end = x + cell - gap, middle = (x + end) / 2;
            boolean waits = controls.pending.equals(name);
            int color = on ? style.config.accent : Style.MUTED;
            style.block(canvas, px(x), px(top), px(end), px(bottom), 12, on ? Style.fade(style.config.accent, waits ? .14f : .26f) : waits ? 0x0affffff : 0x14ffffff);
            style.icon(canvas, icon, px(middle), px(top + (bottom - top) * .36f), 15, color);
            style.write(canvas, label, px(middle), px(bottom - 5.500f), wide ? 7 : 7.4f, Style.MEDIUM, on ? Style.TEXT : Style.MUTED, Paint.Align.CENTER);
            area(x - gap / 2, top - 4, end + gap / 2, bottom + 6, name + (i == 4 ? " now" : on ? " off" : " on"));
        }
    }
}
