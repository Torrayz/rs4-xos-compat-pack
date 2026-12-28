package local.rs4.hud;

import android.graphics.Canvas;
import android.graphics.Paint;
import java.util.List;

/** The small view: a tab with only the FPS, or a pill with a few readings. */
final class Chip {
    private static final float TAB = 38, TAB_HIGH = 25, ROOM = 46, ROOM_HIGH = 36;
    private static final float PILL_HIGH = 38, CELL = 39;

    private final Style style;
    private final Sensors now;
    private final int view, side;
    private final List<String> items;
    private final float head;
    private final String widest;
    private String drawn = "";

    Chip(Style style, Sensors now, int view, int side) {
        this.style = style;
        this.now = now;
        this.view = view;
        this.side = side;
        items = style.config.items;
        widest = digits();
        head = 13 + (style.measure(widest, 21, Style.BOLD) + style.measure("FPS", 8, Style.MEDIUM)) / style.unit + 3;
    }

    /** Room for two or three digits, so the pill does not change with every value. */
    private String digits() {
        return Math.max(now.fps, now.goal) >= 100 ? "120" : "60";
    }

    /** False when a game turned out to need more or fewer digits. */
    boolean fits() {
        return view == Config.EDGE || now.fps == Sensors.NONE || widest.equals(digits());
    }

    int width() {
        return Math.round(style.px(view == Config.EDGE ? ROOM : head + (items.isEmpty() ? 13 : 9 + CELL * items.size() + 5)));
    }

    int height() {
        return Math.round(style.px(view == Config.EDGE ? ROOM_HIGH : PILL_HIGH));
    }

    /** Whether the picture would differ from the one on screen. */
    boolean stale() {
        StringBuilder text = new StringBuilder().append(now.fps).append('/').append(now.goal);
        if (view == Config.MINI) for (String item : items) text.append('|').append(value(item)).append(label(item));
        String next = text.toString();
        if (next.equals(drawn)) return false;
        drawn = next;
        return true;
    }

    void paint(Canvas canvas) {
        if (view == Config.EDGE) edge(canvas); else pill(canvas);
    }

    private void edge(Canvas canvas) {
        float high = canvas.getHeight(), wide = canvas.getWidth(), top = (high - style.px(TAB_HIGH)) / 2, bottom = high - top;
        boolean left = side == Config.LEFT;
        // The outer corners fall outside the layer, so only the inner ones are round.
        float from = left ? -style.px(20) : wide - style.px(TAB), to = left ? style.px(TAB) : wide + style.px(20);
        style.block(canvas, from, top, to, bottom, 12, Style.fade(style.config.base, style.config.alpha / 100f));
        style.outline(canvas, from, top, to, bottom, 12, 0x26ffffff);
        float grip = left ? style.px(TAB - 5) : wide - style.px(TAB - 5);
        style.block(canvas, grip - style.px(1), high / 2 - style.px(5), grip + style.px(1), high / 2 + style.px(5), 1, Style.fade(style.config.accent, .9f));
        float middle = left ? style.px(TAB - 7) / 2 : wide - style.px(TAB - 7) / 2;
        style.write(canvas, Style.show(now.fps), middle, high / 2 + style.px(5), 14, Style.BOLD, Style.pace(now.fps, now.goal), Paint.Align.CENTER);
    }

    private void pill(Canvas canvas) {
        float high = canvas.getHeight(), wide = canvas.getWidth(), middle = high / 2;
        style.block(canvas, 0, 0, wide, high, PILL_HIGH / 2, Style.fade(style.config.base, style.config.alpha / 100f));
        style.outline(canvas, 0, 0, wide, high, PILL_HIGH / 2, 0x24ffffff);
        String fps = Style.show(now.fps);
        // Right aligned, so 98 and 101 do not shift the rest.
        float edge = style.px(13) + style.measure(widest, 21, Style.BOLD);
        style.write(canvas, fps, edge, middle + style.px(7.4f), 21, Style.BOLD, Style.pace(now.fps, now.goal), Paint.Align.RIGHT);
        style.write(canvas, "FPS", edge + style.px(3), middle + style.px(7.4f), 8, Style.MEDIUM, Style.MUTED, Paint.Align.LEFT);
        if (items.isEmpty()) return;
        float x = style.px(head + 4);
        style.block(canvas, x, style.px(10), x + style.px(1), high - style.px(10), 1, 0x2effffff);
        x += style.px(5 + CELL / 2);
        for (String item : items) {
            style.write(canvas, value(item), x, middle + style.px(.8f), 12.5f, Style.BOLD, color(item), Paint.Align.CENTER);
            style.write(canvas, label(item), x, middle + style.px(11), 7.6f, Style.MEDIUM, Style.MUTED, Paint.Align.CENTER);
            x += style.px(CELL);
        }
    }

    private String value(String item) {
        if ("cpu".equals(item)) return part(now.load[0]);
        if ("gpu".equals(item)) return part(now.gpu);
        if ("chip".equals(item)) return heat(now.chip);
        if ("board".equals(item)) return heat(now.board);
        if ("batt".equals(item)) return part(now.level);
        if ("ram".equals(item)) return now.ramFree > 0 ? tenths(now.ramFree / 1024f) + "G" : "–";
        if ("power".equals(item)) return Float.isNaN(now.watts) ? "–" : tenths(Math.abs(now.watts)) + "W";
        if ("ping".equals(item)) return Style.show(now.ping);
        return Style.show(now.goal > 0 ? now.goal : Sensors.NONE);
    }

    private String label(String item) {
        if ("cpu".equals(item)) return "CPU";
        if ("gpu".equals(item)) return "GPU";
        if ("chip".equals(item)) return "CHIP";
        if ("board".equals(item)) return "PAPAN";
        if ("batt".equals(item)) return "BAT " + heat(now.battery);
        if ("ram".equals(item)) return "BEBAS";
        if ("power".equals(item)) return now.watts > 0 ? "MASUK" : "PAKAI";
        if ("ping".equals(item)) return "PING";
        return "TARGET";
    }

    private int color(String item) {
        if ("chip".equals(item)) return Style.level(now.chip, 75, 83);
        if ("board".equals(item)) return Style.level(now.board, 48, 55);
        if ("ping".equals(item)) return Style.level(now.ping, 70, 120);
        if ("gpu".equals(item) && now.gpu >= 95) return Style.WARM;
        if ("cpu".equals(item) && now.load[0] >= 90) return Style.WARM;
        return Style.TEXT;
    }

    static String part(int value) {
        return value == Sensors.NONE ? "–" : value + "%";
    }

    static String heat(int value) {
        return value == Sensors.NONE ? "–" : value + "°";
    }

    /** One decimal, with the comma used in Indonesian. */
    static String tenths(float value) {
        int all = Math.round(Math.abs(value) * 10);
        return all / 10 + "," + all % 10;
    }
}
