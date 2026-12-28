package local.rs4.hud;

import android.graphics.Canvas;
import android.graphics.Paint;
import android.os.Handler;

/** One short sentence at the top of the screen. Touches go straight through it. */
final class Note implements Layer.Client {
    static final String LOCK = "M6 11h12v9H6ZM8.500 11V8a3.500 3.500 0 0 1 7 0v3M12 14.500v2";
    static final String BATTERY = "M3 8h15v9H3ZM21 11v3M6.500 11v3";
    static final String HEAT = "M9 13V5a3 3 0 0 1 6 0v8a5 5 0 1 1-6 0ZM12 9v8";
    static final float HIGH = 36;
    private final Handler handler;
    private final Runnable end = new Runnable() {
        @Override public void run() {
            leave();
        }
    };
    private Layer layer;
    private Motion move;
    private Style style;
    private String text, icon;
    private int color;
    private float size;

    Note(Handler handler) {
        this.handler = handler;
    }

    void show(Style style, int stack, int wide, int high, String icon, String text, int color, int millis) {
        float dp = style.unit * 100 / style.config.size, x, y;
        boolean fresh = layer == null;
        close();
        int width = set(style, wide - 24 * dp, icon, text, color);
        layer = new Layer("RS4 HUD note", stack, width, Math.round(style.px(HIGH)), style.config.capture, Layer.PASS, this);
        move = new Motion(layer);
        layer.draw();
        // Upright, stay clear of the camera and the clock.
        x = (wide - width) / 2f;
        y = (wide > high ? 12 : 44) * dp;
        // A sentence that replaces another one changes in place.
        layer.place(x, fresh ? y - 14 * dp : y, fresh ? 0 : 1);
        if (fresh) move.go(x, y, 1, 220, null);
        handler.postDelayed(end, millis);
    }

    /** Returns the width that this sentence needs. */
    int set(Style style, float room, String icon, String text, int color) {
        this.style = style;
        this.text = text;
        this.icon = icon;
        this.color = color;
        size = 12.5f;
        while (size > 8 && style.px(48) + style.measure(text, size, Style.MEDIUM) > room) size -= .5f;
        return Math.round(style.px(48) + style.measure(text, size, Style.MEDIUM));
    }

    @Override public void paint(Canvas canvas) {
        float high = canvas.getHeight(), wide = canvas.getWidth();
        style.block(canvas, 0, 0, wide, high, HIGH / 2, Style.fade(style.config.base, .94f));
        style.outline(canvas, 0, 0, wide, high, HIGH / 2, Style.fade(color, .5f));
        style.icon(canvas, icon, style.px(21), high / 2, 17, color);
        style.write(canvas, text, style.px(35), high / 2 + style.px(size * .36f), size, Style.MEDIUM, Style.TEXT, Paint.Align.LEFT);
    }

    @Override public void touch(int action, float x, float y, float rawX, float rawY, long time) {
    }

    private void leave() {
        if (layer == null) return;
        final Layer old = layer;
        layer = null;
        move.go(old.x, old.y - style.px(10), 0, 180, new Runnable() {
            @Override public void run() {
                old.close();
            }
        });
    }

    void close() {
        handler.removeCallbacks(end);
        if (layer == null) return;
        move.stop();
        layer.close();
        layer = null;
    }
}
