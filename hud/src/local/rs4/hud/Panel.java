package local.rs4.hud;

import android.graphics.Canvas;
import android.graphics.DashPathEffect;
import android.graphics.LinearGradient;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.Shader;

/**
 * One card, two live readings and three pages of controls. XArena owns game
 * mode, bypass, do not disturb and memory. No action here needs a game restart.
 */
final class Panel {
    static final int SPEED = 0, DEVICE = 1, TOOLS = 2, DISPLAY = 3, MINI = 4, PAGES = 5;
    static final float WIDE = 304, HIGH = 196;
    private static final float RAIL = 50, TOP = 41, BOTTOM = 185;

    private static final String PIN = "M9 3h6l-1 6 4 4v2H6v-2l4-4-1-6ZM12 15v6";
    private static final String HIDE_LEFT = "M4 4v16M20 12H9M13 7l-5 5 5 5", HIDE_RIGHT = "M20 4v16M4 12h11M11 7l5 5-5 5";
    private static final String CLOSE = "M6 6l12 12M18 6 6 18";
    private static final String WIFI = "M2 9a15 15 0 0 1 20 0M5.500 12.800a10 10 0 0 1 13 0M9 16.500a5 5 0 0 1 6 0M12 20h.02";
    private static final String DATA = "M8 20V5M3.500 9.500 8 5l4.500 4.500M16 4v15M11.500 14.500 16 19l4.500-4.500";
    private static final String HAND = "M8 13V6.500a1.500 1.500 0 0 1 3 0V11M11 10.500V4.500a1.500 1.500 0 0 1 3 0v6M14 11V6a1.500 1.500 0 0 1 3 0v8.500a6.500 6.500 0 0 1-6.500 6.500c-2 0-3.500-1-4.500-2.500l-3-4.500a1.500 1.500 0 0 1 2.400-1.800L8 15";
    private static final String[] TABS = {
            "M3 17l5-6 4 3 8-9M14.500 5H20v5.500",
            "M7 7h10v10H7ZM10 3v4M14 3v4M10 17v4M14 17v4M3 10h4M3 14h4M17 10h4M17 14h4",
            "M4 7h8M18 7h2M4 17h2M12 17h8M15 7m-3 0a3 3 0 1 0 6 0 3 3 0 1 0-6 0M9 17m-3 0a3 3 0 1 0 6 0 3 3 0 1 0-6 0",
            "M5 4h14a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2ZM8 21h8M7 9h10M7 13h6",
            "M8 6h8a6 6 0 0 1 0 12H8A6 6 0 0 1 8 6ZM8 10v4M12 10v4M16 10v4"};
    private static final String[] TAB_NAMES = {"FPS", "Kondisi", "Alat", "Tampil", "Mini"};
    private static final String[] SIZES = {"Kecil", "Sedang", "Besar"};
    private static final String[] SIZE_VALUES = {"85", "100", "120"};
    private static final String[] SWIPES = {"2×", "3×", "4×"}, SWIPE_VALUES = {"2", "3", "4"};
    private static final String[] TOUCH = {"Auto", "Ringan", "Cepat", "Maks"}, TOUCH_VALUES = {"auto", "light", "quick", "max"};
    private static final String[] ALPHA = {"40%", "60%", "80%", "100%"}, ALPHA_VALUES = {"40", "60", "80", "100"};
    private static final String[] RATE = {"1 dtk", "2 dtk", "3 dtk"}, RATE_VALUES = {"1000", "2000", "3000"};
    private static final String[] ITEMS = {"CPU", "GPU", "Suhu chip", "Suhu papan", "Baterai", "RAM bebas", "Daya", "Target FPS", "Ping"};

    private final Style style;
    private final Sensors now;
    private final Stats stats;
    private final Controls controls;
    private final String title;
    private final int side;
    /** The rail with the pages sits at the edge of the screen, the rest starts here. */
    private final float left, right;
    boolean pinned;
    int page, seconds, refresh;
    /** What XArena is set to. Only shown: it is changed over there. */
    String mode = "";

    // Touch areas in units: left, top, right, bottom, then what they do.
    private final float[][] areas = new float[24][4];
    private final String[] actions = new String[areas.length];
    private int count;

    Panel(Style style, Sensors now, Stats stats, Controls controls, String title, int side) {
        this.style = style;
        this.now = now;
        this.stats = stats;
        this.controls = controls;
        this.title = title;
        this.side = side;
        left = side == Config.LEFT ? RAIL + 12 : 14;
        right = left + WIDE - RAIL - 26;
    }

    private float px(float units) {
        return style.px(units);
    }

    /** What is under the finger, or null. */
    String hit(float x, float y) {
        float across = x / style.unit, down = y / style.unit;
        for (int i = 0; i < count; i++) {
            float[] a = areas[i];
            if (across >= a[0] && across < a[2] && down >= a[1] && down < a[3]) return actions[i];
        }
        return null;
    }

    private void area(float left, float top, float right, float bottom, String action) {
        float[] a = areas[count];
        a[0] = left; a[1] = top; a[2] = right; a[3] = bottom;
        actions[count++] = action;
    }

    void paint(Canvas canvas) {
        count = 0;
        // Keep text readable over a bright game even at the lowest mini opacity.
        float opacity = .75f + style.config.alpha / 400f;
        style.block(canvas, 0, 0, px(WIDE), px(HIGH), 22, Style.fade(style.config.base, opacity));
        // A soft light of the theme colour from the side of the rail.
        style.fill.setColor(0xffffffff);
        style.fill.setShader(new LinearGradient(side == Config.LEFT ? 0 : px(WIDE), 0, px(WIDE / 2), px(HIGH),
                Style.fade(style.config.accent, .17f), 0, Shader.TileMode.CLAMP));
        style.box.set(0, 0, px(WIDE), px(HIGH));
        canvas.drawRoundRect(style.box, px(22), px(22), style.fill);
        style.fill.setShader(null);
        style.outline(canvas, 0, 0, px(WIDE), px(HIGH), 22, 0x22ffffff);
        rail(canvas);
        header(canvas);
        switch (page) {
            case DEVICE: device(canvas); break;
            case TOOLS: tools(canvas); break;
            case DISPLAY: display(canvas); break;
            case MINI: mini(canvas); break;
            default: speed(canvas);
        }
    }

    private void rail(Canvas canvas) {
        float from = side == Config.LEFT ? 6 : WIDE - RAIL, to = from + RAIL - 6, cell = (HIGH - 12) / PAGES;
        style.block(canvas, px(from), px(6), px(to), px(HIGH - 6), 17, 0x12ffffff);
        for (int i = 0; i < PAGES; i++) {
            boolean on = i == page;
            float top = 6 + cell * i, middle = top + cell / 2;
            if (on) style.block(canvas, px(from + 3), px(top + 1), px(to - 3), px(top + cell - 1), 11, Style.fade(style.config.accent, .24f));
            style.icon(canvas, TABS[i], px((from + to) / 2), px(middle - 5), 15, on ? style.config.accent : Style.MUTED);
            style.write(canvas, TAB_NAMES[i], px((from + to) / 2), px(middle + 12), 7.6f, on ? Style.BOLD : Style.MEDIUM, on ? Style.TEXT : Style.MUTED, Paint.Align.CENTER);
            area(from - 6, i == 0 ? 0 : top, to + 6, i == PAGES - 1 ? HIGH : top + cell, "page " + i);
        }
    }

    private void header(Canvas canvas) {
        // Controls do not need a clock or a redraw on each sensor tick.
        String clock;
        if (page >= TOOLS) clock = controls.failed ? "Gagal · coba lagi" : !controls.pending.isEmpty() ? "Menyimpan…" : TAB_NAMES[page];
        else clock = seconds >= 3600 ? seconds / 3600 + ":" + two(seconds / 60 % 60) + ":" + two(seconds % 60) : seconds / 60 + ":" + two(seconds % 60);
        float room = style.measure(clock, 9.5f, Style.MEDIUM) / style.unit + 13;
        String name = cut(title, 13, Style.BOLD, right - left - 90 - room);
        style.write(canvas, name, px(left), px(26), 13, Style.BOLD, Style.TEXT, Paint.Align.LEFT);
        float x = left + style.measure(name, 13, Style.BOLD) / style.unit + 7;
        style.block(canvas, px(x), px(13), px(x + room), px(30), 8.5f, 0x1affffff);
        style.write(canvas, clock, px(x + room / 2), px(24.900f), 9.5f, Style.MEDIUM, page >= TOOLS && controls.failed ? Style.HOT : Style.MUTED, Paint.Align.CENTER);
        button(canvas, right - 9, CLOSE, "close", false);
        button(canvas, right - 37, side == Config.LEFT ? HIDE_LEFT : HIDE_RIGHT, "edge", false);
        button(canvas, right - 65, PIN, "pin", pinned);
    }

    private static String two(int value) {
        return value < 10 ? "0" + value : Integer.toString(value);
    }

    /** As much of this as fits, with dots for the rest. */
    private String cut(String text, float size, int face, float room) {
        String all = text;
        while (text.length() > 3 && style.measure(text, size, face) > px(room)) text = text.substring(0, text.length() - (text.endsWith("…") ? 2 : 1)) + "…";
        return text.length() > all.length() ? all : text;
    }

    private void button(Canvas canvas, float x, String icon, String action, boolean on) {
        if (on) style.block(canvas, px(x - 12), px(9.500f), px(x + 12), px(33.500f), 9, Style.fade(style.config.accent, .28f));
        style.icon(canvas, icon, px(x), px(21.500f), 15, on ? style.config.accent : Style.MUTED);
        area(x - 14, 0, x + 14, 38, action);
    }

    // ---- FPS

    private void speed(Canvas canvas) {
        // A still picture: a quiet zero instead of a loud dash.
        boolean still = now.fps <= 0;
        String fps = still ? "0" : Style.show(now.fps);
        style.write(canvas, fps, px(left - 1), px(TOP + 33), 40, Style.BOLD, still ? 0x59ffffff : Style.pace(now.fps, now.goal), Paint.Align.LEFT);
        float x = left + style.measure(fps, 40, Style.BOLD) / style.unit + 5;
        style.write(canvas, "FPS", px(x), px(TOP + 19), 9.5f, Style.BOLD, Style.TEXT, Paint.Align.LEFT);
        style.write(canvas, still ? "diam" : now.goal > 0 ? "dari " + now.goal : "", px(x), px(TOP + 32), 8.8f, Style.MEDIUM, Style.MUTED, Paint.Align.LEFT);
        // Plain words, so nobody takes the mode for a button.
        float end = right - 1;
        if (mode.length() > 0) end = fact(canvas, end, mode, "XARENA", style.config.accent);
        if (now.ping != Sensors.NONE) fact(canvas, end, now.ping + " ms", "PING", now.ping < 70 ? Style.TEXT : Style.level(now.ping, 70, 120));
        graph(canvas, TOP + 42, TOP + 103);
        cell(canvas, 0, 3, "RATA-RATA", Style.show(stats.average()), Style.TEXT);
        cell(canvas, 1, 3, "TERENDAH", Style.show(stats.lowest()), Style.TEXT);
        cell(canvas, 2, 3, "STABIL", Chip.part(stats.steady()), Style.TEXT);
    }

    /** A small reading that ends here. Returns where the next one ends. */
    private float fact(Canvas canvas, float end, String value, String name, int color) {
        style.write(canvas, value, px(end), px(TOP + 19), 11, Style.BOLD, color, Paint.Align.RIGHT);
        style.write(canvas, name, px(end), px(TOP + 30.500f), 6.9f, Style.MEDIUM, Style.MUTED, Paint.Align.RIGHT);
        return end - Math.max(style.measure(value, 11, Style.BOLD), style.measure(name, 6.9f, Style.MEDIUM)) / style.unit - 13;
    }

    /** One reading of the row along the bottom. */
    private void cell(Canvas canvas, int index, int all, String name, String value, int color) {
        float gap = 5, room = (right - left - gap * (all - 1)) / all, from = left + (room + gap) * index, middle = px(from + room / 2), size = 13;
        style.block(canvas, px(from), px(BOTTOM - 36), px(from + room), px(BOTTOM), 10, 0x12ffffff);
        while (size > 8 && style.measure(value, size, Style.BOLD) > px(room - 8)) size -= .5f;
        style.write(canvas, value, middle, px(BOTTOM - 18.500f), size, Style.BOLD, color, Paint.Align.CENTER);
        style.write(canvas, name, middle, px(BOTTOM - 7.500f), 6.9f, Style.MEDIUM, Style.MUTED, Paint.Align.CENTER);
    }

    private void graph(Canvas canvas, float top, float bottom) {
        style.block(canvas, px(left), px(top), px(right), px(bottom), 11, 0x12ffffff);
        // From half the target upwards, so a drop is a drop. A deeper one makes room for itself.
        int peak = Math.max(now.goal, 30), base = now.goal / 2;
        for (int i = 0; i < stats.filled; i++) {
            peak = Math.max(peak, stats.point(i));
            base = Math.min(base, stats.point(i) * 9 / 10);
        }
        float floor = px(bottom - 7), rise = px(bottom - top - 17);
        if (now.goal > 0) {
            float y = floor - rise * (now.goal - base) / (peak - base);
            style.line.setShader(null);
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
            y = floor - rise * (stats.point(i) - base) / (peak - base);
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

    // ---- device

    private void device(Canvas canvas) {
        float wide = (right - left) / 4;
        int used = now.ramTotal > 0 ? 100 - 100 * now.ramFree / now.ramTotal : Sensors.NONE;
        gauge(canvas, left + wide * .5f, "CPU", Chip.part(now.load[0]), now.load[0], "8 inti", tint(now.load[0], 0));
        gauge(canvas, left + wide * 1.5f, "GPU", Chip.part(now.gpu), now.gpu, now.gpuMhz > 0 ? now.gpuMhz + " MHz" : "–", tint(now.gpu, .4f));
        gauge(canvas, left + wide * 2.5f, "RAM", Chip.part(used), used, now.ramTotal > 0 ? "sisa " + Chip.tenths(now.ramFree / 1024f) + " GB" : "–", Style.blend(style.config.accent, style.config.accent2, .75f));
        // The chip steps back at 85 degrees, so that is a full ring.
        gauge(canvas, left + wide * 3.5f, "CHIP", Chip.heat(now.chip), now.chip == Sensors.NONE ? now.chip : (now.chip - 25) * 100 / 60, "batas 85°", Style.level(now.chip, 75, 83));
        cores(canvas, TOP + 63, TOP + 103);
        boolean charging = now.watts > .05f;
        String time = Power.say(now.minutes);
        cell(canvas, 0, 4, "PAPAN", Chip.heat(now.board), Style.level(now.board, 48, 55) == Style.GOOD ? Style.TEXT : Style.level(now.board, 48, 55));
        cell(canvas, 1, 4, "BATERAI " + Chip.heat(now.battery), Chip.part(now.level), Style.level(now.battery, 42, 46) == Style.GOOD ? Style.TEXT : Style.level(now.battery, 42, 46));
        cell(canvas, 2, 4, charging ? "MASUK" : "DAYA", Float.isNaN(now.watts) ? "–" : Chip.tenths(now.watts) + " W", Style.TEXT);
        cell(canvas, 3, 4, "SISA MAIN", charging ? "dicas" : time.isEmpty() ? "–" : time, Style.TEXT);
    }

    private int tint(int value, float part) {
        return value >= 95 ? Style.WARM : Style.blend(style.config.accent, style.config.accent2, part);
    }

    private static String ghz(int mhz) {
        return mhz > 0 ? Chip.tenths(mhz / 1000f) + " GHz" : "–";
    }

    private void gauge(Canvas canvas, float middle, String name, String value, int part, String below, int color) {
        float y = TOP + 21;
        style.ring(canvas, px(middle), px(y), 18, part == Sensors.NONE ? 0 : part / 100f, color);
        style.write(canvas, value, px(middle), px(y + 4), 11, Style.BOLD, Style.TEXT, Paint.Align.CENTER);
        style.write(canvas, name, px(middle), px(y + 19), 7, Style.BOLD, color, Paint.Align.CENTER);
        style.write(canvas, below, px(middle), px(y + 32), 7.6f, Style.MEDIUM, Style.MUTED, Paint.Align.CENTER);
    }

    /** Load of the six small and the two big cores, and how fast both kinds run. */
    private void cores(Canvas canvas, float top, float bottom) {
        style.block(canvas, px(left), px(top), px(right), px(bottom), 11, 0x12ffffff);
        float x = left + 11;
        for (int core = 1; core <= Sensors.CORES; core++) {
            float part = now.load[core] < 0 ? 0 : Math.max(.08f, now.load[core] / 100f);
            style.block(canvas, px(x), px(top + 8), px(x + 8), px(bottom - 8), 3, 0x1fffffff);
            if (part > 0) style.block(canvas, px(x), px(bottom - 8 - (bottom - top - 16) * part), px(x + 8), px(bottom - 8), 3, core <= 6 ? style.config.accent : style.config.accent2);
            x += core == 6 ? 18 : 12;
        }
        x += 4;
        speedOf(canvas, "Inti kecil", now.littleMhz, x, top + 17, style.config.accent);
        speedOf(canvas, "Inti besar", now.bigMhz, x, top + 31, style.config.accent2);
    }

    private void speedOf(Canvas canvas, String name, int mhz, float x, float y, int color) {
        style.fill.setColor(color);
        canvas.drawCircle(px(x + 2.500f), px(y - 3), px(2.500f), style.fill);
        style.write(canvas, name, px(x + 9), px(y), 8.6f, Style.MEDIUM, Style.MUTED, Paint.Align.LEFT);
        style.write(canvas, ghz(mhz), px(right - 11), px(y), 9.2f, Style.BOLD, Style.TEXT, Paint.Align.RIGHT);
    }

    // ---- tools

    private void tools(Canvas canvas) {
        Config c = style.config;
        boolean grip = Grip.able();
        float step = grip ? 37 : 49, top = TOP - 1, high = step - 4;
        tool(canvas, top, high, "lock", Note.LOCK, "Kunci panel", c.lock ? "Usap dari atas" : "Panel notifikasi bisa terbuka", c.lock);
        top += step;
        if ("data".equals(controls.net)) {
            boolean system = "system".equals(controls.data), on = "on".equals(controls.data);
            String text = system ? "Penghemat data milik sistem" : on ? "Aplikasi lain menunggu dulu" : "Data dibagi dengan aplikasi lain";
            tool(canvas, top, high, on || "off".equals(controls.data) ? "data" : null, DATA, "Utamakan data game",
                    "unknown".equals(controls.data) ? "Status data tidak terbaca" : text, on || system);
        } else if ("wifi".equals(controls.net)) {
            tool(canvas, top, high, "wifi", WIFI, "Wi-Fi responsif", controls.wifi ? "Latensi rendah aktif" : "Wi-Fi hemat daya seperti biasa", controls.wifi);
        } else {
            tool(canvas, top, high, null, WIFI, "Jaringan game", controls.reading ? "Membaca jaringan…" : "Perlu game dan koneksi aktif", false);
        }
        top += step;
        if (grip) {
            tool(canvas, top, high, "grip", HAND, "Anti salah sentuh", c.grip ? "Telapak di sisi layar diabaikan" : "Nyalakan kalau sering salah pencet", c.grip);
            top += step;
        }
        if (controls.touch.isEmpty() || !("Seimbang".equals(mode) || "Performa".equals(mode))) {
            tool(canvas, top, high, null, HAND, "Respons sentuhan", controls.reading ? "Membaca pilihan…" : "Saat main di Seimbang atau Performa", false);
        } else {
            style.block(canvas, px(left), px(top), px(right), px(top + high), 11, 0x12ffffff);
            style.write(canvas, "Sentuhan", px(left + 9), px(top + high / 2 - 1), 9.8f, Style.BOLD, Style.TEXT, Paint.Align.LEFT);
            style.write(canvas, mode, px(left + 9), px(top + high / 2 + 10), 8.2f, Style.MEDIUM, Style.MUTED, Paint.Align.LEFT);
            choices(canvas, top, high, left + 60, right - 4, "touch", TOUCH, TOUCH_VALUES, controls.touch);
        }
    }

    private void tool(Canvas canvas, float top, float high, String name, String icon, String label, String state, boolean on) {
        float bottom = top + high, middle = (top + bottom) / 2;
        boolean swipes = on && "lock".equals(name);
        boolean waits = controls.pending.equals(name), said = !swipes && controls.last.equals(name) && !controls.note.isEmpty();
        style.block(canvas, px(left), px(top), px(right), px(bottom), 11, on ? Style.fade(style.config.accent, .15f) : 0x12ffffff);
        style.icon(canvas, icon, px(left + 15), px(middle), 15, on ? style.config.accent : Style.MUTED);
        style.write(canvas, label, px(left + 28), px(middle - 1.5f), swipes ? 9.6f : 10.6f, Style.BOLD, Style.TEXT, Paint.Align.LEFT);
        style.write(canvas, cut(waits ? "Sebentar…" : said ? controls.note : state, 8.2f, Style.MEDIUM, right - left - 75), px(left + 28), px(middle + 10), 8.2f, Style.MEDIUM,
                waits || said ? style.config.accent : Style.MUTED, Paint.Align.LEFT);
        if (name == null) return;
        toggle(canvas, right - 37, middle, on, waits);
        if (swipes) {
            choices(canvas, top, high, left + 88, right - 46, "swipes", SWIPES, SWIPE_VALUES, Integer.toString(style.config.swipes));
            area(left - 4, top - 2, left + 86, bottom + 2, "lock off");
        }
        area(swipes ? right - 44 : left - 4, top - 2, right + 6, bottom + 2, name + (on ? " off" : " on"));
    }

    private void toggle(Canvas canvas, float track, float middle, boolean on, boolean waits) {
        style.block(canvas, px(track), px(middle - 8), px(track + 28), px(middle + 8), 8, on ? Style.fade(style.config.accent, waits ? .5f : 1) : 0x2effffff);
        style.fill.setColor(on ? Style.ink(style.config.accent) : waits ? Style.MUTED : 0xffe6eaf6);
        canvas.drawCircle(px(on ? track + 20 : track + 8), px(middle), px(5.500f), style.fill);
    }

    private void choices(Canvas canvas, float top, float high, float from, float to, String key, String[] labels, String[] values, String current) {
        float cell = (to - from) / labels.length;
        for (int i = 0; i < labels.length; i++) {
            float x = from + cell * i;
            boolean selected = current.equals(values[i]);
            if (selected) style.block(canvas, px(x), px(top + 4), px(x + cell), px(top + high - 4), 8, Style.fade(style.config.accent, .26f));
            style.write(canvas, labels[i], px(x + cell / 2), px(top + high / 2 + 3.3f), 9.2f, Style.BOLD, selected ? style.config.accent : Style.MUTED, Paint.Align.CENTER);
            if (!selected) area(x, top - 2, x + cell, top + high + 2, key + " " + values[i]);
        }
    }

    private void display(Canvas canvas) {
        Config c = style.config;
        setting(canvas, 40, "Ukuran", "size", SIZES, SIZE_VALUES, c.size);
        setting(canvas, 77, "Kepekatan", "alpha", ALPHA, ALPHA_VALUES, c.alpha);
        setting(canvas, 114, "Interval", "rate", RATE, RATE_VALUES, c.rate);
        float middle = (left + right) / 2;
        option(canvas, left, middle - 2, "Peringatan", "warn", c.warn);
        option(canvas, middle + 2, right, "Ikut rekaman", "capture", c.capture);
    }

    private void setting(Canvas canvas, float top, String label, String key, String[] labels, String[] values, int value) {
        style.block(canvas, px(left), px(top), px(right), px(top + 33), 11, 0x12ffffff);
        // The WebUI sliders also allow values between the in-game presets.
        boolean percent = !"rate".equals(key);
        style.write(canvas, label, px(left + 9), px(top + (percent ? 15 : 20)), 10, Style.BOLD, Style.TEXT, Paint.Align.LEFT);
        if (percent) style.write(canvas, value + "%", px(left + 9), px(top + 26), 8.2f, Style.MEDIUM, Style.MUTED, Paint.Align.LEFT);
        choices(canvas, top, 33, left + 68, right - 4, key, labels, values, Integer.toString(value));
    }

    private void option(Canvas canvas, float from, float to, String label, String key, boolean on) {
        style.block(canvas, px(from), px(151), px(to), px(184), 11, on ? Style.fade(style.config.accent, .15f) : 0x12ffffff);
        style.write(canvas, label, px(from + 9), px(171), 9.6f, Style.BOLD, Style.TEXT, Paint.Align.LEFT);
        toggle(canvas, to - 36, 167.5f, on, controls.pending.equals(key));
        area(from, 149, to, 186, key + (on ? " 0" : " 1"));
    }

    private void mini(Canvas canvas) {
        Config c = style.config;
        int n = c.items.size();
        boolean full = n >= Config.LIMIT;
        style.write(canvas, n + "/" + Config.LIMIT + (full ? " · Lepas satu dulu" : " · Info selain FPS"), px(left + 2), px(59), 10, Style.BOLD, Style.MUTED, Paint.Align.LEFT);
        style.block(canvas, px(right - 78), px(40), px(right), px(68), 10, Style.fade(c.accent, .2f));
        style.write(canvas, "Lihat mini", px(right - 39), px(57), 10, Style.BOLD, c.accent, Paint.Align.CENTER);
        if (controls.pending.isEmpty()) area(right - 78, 38, right + 5, 70, "mini");
        float step = (right - left + 4) / 3;
        for (int i = 0; i < ITEMS.length; i++) {
            String key = Config.METRICS.get(i);
            float x = left + step * (i % 3), y = 73 + 38 * (i / 3), end = x + step - 4;
            int order = c.items.indexOf(key);
            boolean selected = order >= 0;
            style.block(canvas, px(x), px(y), px(end), px(y + 34), 10, selected ? Style.fade(c.accent, .18f) : 0x12ffffff);
            if (selected) {
                style.fill.setColor(c.accent);
                canvas.drawCircle(px(x + 11), px(y + 17), px(6.5f), style.fill);
                style.write(canvas, Integer.toString(order + 1), px(x + 11), px(y + 20), 8.4f, Style.BOLD, Style.ink(c.accent), Paint.Align.CENTER);
            }
            style.write(canvas, ITEMS[i], px((x + end) / 2 + (selected ? 8 : 0)), px(y + 20.3f), 9.2f, Style.BOLD,
                    selected ? Style.TEXT : full ? Style.fade(Style.MUTED, .62f) : Style.MUTED, Paint.Align.CENTER);
            if (selected || !full) area(x - 2, y - 2, end + 2, y + 36, "metric " + key);
        }
    }
}
