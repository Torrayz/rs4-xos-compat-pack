package local.rs4.hud;

import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.LinearGradient;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.RectF;
import android.graphics.Shader;
import android.graphics.Typeface;
import android.util.PathParser;
import java.util.HashMap;
import java.util.Map;

/** Colours, type and the few shapes shared by the small and the full view. */
final class Style {
    static final int GOOD = 0xff62e6a4, WARM = 0xffffc457, HOT = 0xffff7272;
    static final int TEXT = 0xfff5f7ff, MUTED = 0xffa7b0c6;
    static final int BOLD = 0, MEDIUM = 1;

    private static final String[] FONTS = {"/product/fonts/TOS_VF.ttf", "/system/fonts/Roboto-Regular.ttf"};
    private static final Map<String, Path> ICONS = new HashMap<>();
    private static Typeface[] faces;

    final Paint fill = new Paint(Paint.ANTI_ALIAS_FLAG);
    final Paint line = new Paint(Paint.ANTI_ALIAS_FLAG);
    final Paint text = new Paint(Paint.ANTI_ALIAS_FLAG | Paint.SUBPIXEL_TEXT_FLAG);
    final RectF box = new RectF();
    final Config config;
    /** Pixels per unit: display density times the size chosen in the WebUI. */
    final float unit;

    Style(Config config, float density) {
        this.config = config;
        unit = density * config.size / 100f;
        line.setStyle(Paint.Style.STROKE);
        line.setStrokeCap(Paint.Cap.ROUND);
        line.setStrokeJoin(Paint.Join.ROUND);
        text.setFontFeatureSettings("tnum");
        if (faces == null) faces = new Typeface[]{face(760), face(560)};
    }

    private static Typeface face(int weight) {
        for (String font : FONTS) try {
            Typeface face = new Typeface.Builder(font).setFontVariationSettings("'wght' " + weight).build();
            if (face != null) return face;
        } catch (RuntimeException ignored) {
        }
        return null;
    }

    float px(float units) {
        return units * unit;
    }

    static int fade(int color, float alpha) {
        return Color.argb(Math.round(Color.alpha(color) * alpha), Color.red(color), Color.green(color), Color.blue(color));
    }

    static int blend(int one, int two, float part) {
        return Color.rgb(Math.round(Color.red(one) + (Color.red(two) - Color.red(one)) * part),
                Math.round(Color.green(one) + (Color.green(two) - Color.green(one)) * part),
                Math.round(Color.blue(one) + (Color.blue(two) - Color.blue(one)) * part));
    }

    /** Dark or light text, whichever reads better on this colour. */
    static int ink(int color) {
        return 0.299 * Color.red(color) + 0.587 * Color.green(color) + 0.114 * Color.blue(color) > 140 ? 0xff10121a : 0xffffffff;
    }

    static int level(int value, int warm, int hot) {
        return value == Sensors.NONE ? MUTED : value >= hot ? HOT : value >= warm ? WARM : GOOD;
    }

    static int pace(int fps, int goal) {
        // Zero is a still picture, not a slow one.
        if (fps <= 0 || goal <= 0) return TEXT;
        return fps * 10 >= goal * 9 ? GOOD : fps * 10 >= goal * 7 ? WARM : HOT;
    }

    static String show(int value) {
        return value == Sensors.NONE ? "–" : Integer.toString(value);
    }

    void write(Canvas canvas, String what, float x, float y, float size, int face, int color, Paint.Align align) {
        text.setTypeface(faces[face]);
        text.setTextSize(px(size));
        text.setColor(color);
        text.setTextAlign(align);
        canvas.drawText(what, x, y, text);
    }

    float measure(String what, float size, int face) {
        text.setTypeface(faces[face]);
        text.setTextSize(px(size));
        return text.measureText(what);
    }

    void block(Canvas canvas, float left, float top, float right, float bottom, float radius, int color) {
        fill.setShader(null);
        fill.setColor(color);
        box.set(left, top, right, bottom);
        canvas.drawRoundRect(box, px(radius), px(radius), fill);
    }

    void outline(Canvas canvas, float left, float top, float right, float bottom, float radius, int color) {
        line.setShader(null);
        line.setColor(color);
        line.setStrokeWidth(px(1));
        float half = px(.5f);
        box.set(left + half, top + half, right - half, bottom - half);
        canvas.drawRoundRect(box, px(radius), px(radius), line);
    }

    /** A 270 degree gauge that opens downwards. */
    void ring(Canvas canvas, float x, float y, float radius, float part, int color) {
        line.setShader(null);
        line.setStrokeWidth(px(4));
        box.set(x - px(radius), y - px(radius), x + px(radius), y + px(radius));
        line.setColor(0x24ffffff);
        canvas.drawArc(box, 135, 270, false, line);
        if (part <= 0) return;
        line.setColor(color);
        canvas.drawArc(box, 135, 270 * Math.min(1, part), false, line);
    }

    /** 24 x 24 outline icons, the same drawings as in the WebUI. */
    void icon(Canvas canvas, String data, float x, float y, float size, int color) {
        Path path = ICONS.get(data);
        if (path == null) {
            path = PathParser.createPathFromPathData(data);
            ICONS.put(data, path);
        }
        float scale = px(size) / 24;
        line.setShader(null);
        line.setColor(color);
        line.setStrokeWidth(2);
        canvas.save();
        canvas.translate(x - px(size) / 2, y - px(size) / 2);
        canvas.scale(scale, scale);
        canvas.drawPath(path, line);
        canvas.restore();
    }

    Shader across(float left, float right) {
        return new LinearGradient(left, 0, right, 0, config.accent, config.accent2, Shader.TileMode.CLAMP);
    }
}
