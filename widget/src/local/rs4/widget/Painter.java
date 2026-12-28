package local.rs4.widget;

import android.graphics.Bitmap;
import android.graphics.BitmapShader;
import android.graphics.Canvas;
import android.graphics.ColorMatrix;
import android.graphics.ColorMatrixColorFilter;
import android.graphics.ComposeShader;
import android.graphics.LinearGradient;
import android.graphics.Matrix;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.PorterDuff;
import android.graphics.RadialGradient;
import android.graphics.Rect;
import android.graphics.RectF;
import android.graphics.Shader;
import android.graphics.Typeface;
import java.util.Arrays;

/**
 * Draws the card into a picture. Everything is measured in units: a wide card is
 * 313 x 150 of them, and other sizes follow from there.
 *
 * There are two layers. STILL is everything that rarely changes and takes long to
 * draw: glass, liquid, graph and buttons. LIVE is the text with the readings. The
 * first one is kept by Board, so most updates cost a tenth of a whole picture.
 */
final class Painter {
    static final int STILL = 1, LIVE = 2;
    static final int OVERLAY = 0, LOCK = 1, BYPASS = 2, CLEAN = 3, BUTTONS = 4;
    /** Places that open a page of the dashboard, after the buttons. */
    static final int HOME = 4, HEAT = 5, GAME = 6, SPOTS = 7;
    static final String[] NAMES = {"Overlay FPS", "Kunci panel", "Bypass charging", "Tutup aplikasi latar", "Buka dashboard", "Buka monitor", "Buka halaman gaming"};

    private static final int BOLD = 0, SEMI = 1, MEDIUM = 2, SIZE = 34;
    /** Which buttons stay when there is no room for all of them. */
    private static final int[] THREE = {OVERLAY, LOCK, CLEAN}, TWO = {OVERLAY, CLEAN};
    private static final Paint.Align LEFT = Paint.Align.LEFT, RIGHT = Paint.Align.RIGHT;
    private static final Shader.TileMode CLAMP = Shader.TileMode.CLAMP;
    private static final String[] FONTS = {"/product/fonts/TOS_VF.ttf", "/system/fonts/Roboto-Regular.ttf"};
    private static final String[] DRAWN = {Icons.OVERLAY, Icons.LOCK, Icons.BOLT, Icons.BROOM};
    private static Typeface[] faces;

    /** Where a finger finds each button and page. Empty: not in this size. */
    final RectF[] spots = new RectF[SPOTS];

    private final Paint fill = new Paint(Paint.ANTI_ALIAS_FLAG | Paint.FILTER_BITMAP_FLAG | Paint.DITHER_FLAG);
    private final Paint line = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint text = new Paint(Paint.ANTI_ALIAS_FLAG | Paint.SUBPIXEL_TEXT_FLAG);
    private final Rect bounds = new Rect();
    private final Look look;
    private final Now now;
    private Canvas g;
    /** Pixels per unit. */
    private float u;
    private int layers;

    Painter(Look look, Now now) {
        this.look = look;
        this.now = now;
        line.setStyle(Paint.Style.STROKE);
        line.setStrokeCap(Paint.Cap.ROUND);
        line.setStrokeJoin(Paint.Join.ROUND);
        text.setFontFeatureSettings("tnum");
        if (faces == null) faces = new Typeface[]{face(800), face(660), face(540)};
        for (int i = 0; i < SPOTS; i++) spots[i] = new RectF();
    }

    private static Typeface face(int weight) {
        for (String font : FONTS) try {
            Typeface face = new Typeface.Builder(font).setFontVariationSettings("'wght' " + weight).build();
            if (face != null) return face;
        } catch (RuntimeException ignored) {
        }
        return Typeface.create(Typeface.DEFAULT, weight, false);
    }

    /** part: the piece of the blurred wallpaper behind this card. layers: STILL, LIVE or both. */
    void draw(Canvas canvas, RectF card, RectF part, int layers) {
        g = canvas;
        this.layers = layers;
        float w = card.width(), h = card.height();
        if (h < w * .36f) {
            u = Math.min(h / 73, w / 240);
            slim(card, part);
        } else if (w < h * 1.5f) {
            u = Math.min(h / 138, w / (w < h * 1.12f ? 115 : 160));
            small(card, part);
        } else {
            u = Math.min(h / 150, w / 240);
            wide(card, part);
        }
    }

    // ---- the three shapes

    private void wide(RectF c, RectF part) {
        glass(c, 26, part);
        float pad = 9 * u, tile = c.width() > 290 * u ? 124 : 106;
        RectF tank = new RectF(c.left + pad, c.top + pad, c.left + pad + tile * u, c.bottom - pad);
        // A narrower card leaves things out before anything gets too small.
        float left = tank.right + 9 * u, right = c.right - pad, wide = right - left;
        RectF game = new RectF(left, c.top + pad + 37 * u, right, c.top + pad + 91 * u);
        spots[GAME].set(game);
        spots[HOME].set(tank);
        tank(tank, 18);
        battery(tank, true);
        facts(left + 3 * u, c.top + pad + 5 * u, right, wide > 150 * u ? 3 : 2);
        spots[HEAT].set(left, c.top, right, c.top + pad + 32 * u);
        match(game);
        buttons(left, right, c.bottom - pad - 17 * u, wide > 150 * u ? 4 : 3);
    }

    /** One tank with nothing around it. A little wider, and buttons fit next to it. */
    private void small(RectF c, RectF part) {
        glass(c, 26, part);
        if (draws(STILL)) {
            liquid(c, 26, .8f);
            rim(c, 26, 0x73ffffff, 0x18ffffff, 0x40ffffff);
        }
        boolean room = c.width() > 150 * u;
        RectF words = new RectF(c.left, c.top, room ? c.right - 50 * u : c.right, c.bottom);
        battery(words, words.width() > 112 * u);
        if (draws(LIVE)) {
            float y = c.bottom - 13 * u, x = c.left + 14 * u;
            icon(Icons.HEAT, x + 4 * u, y - 4.6f * u, 12.5f, Look.TEXT);
            float end = x + 12 * u + write(degrees(now.heat), x + 12 * u, y, 11.5f, SEMI, Look.TEXT, LEFT);
            if (now.chip != Now.NONE) {
                icon(Icons.CHIP, end + 15 * u, y - 4.2f * u, 12.5f, Look.TEXT);
                write(degrees(now.chip), end + 24 * u, y, 11.5f, SEMI, Look.TEXT, LEFT);
            }
        }
        spots[HOME].set(words);
        if (!room) return;
        float gap = (c.height() - 24 * u - 3 * SIZE * u) / 2;
        for (int i = 0; i < 3; i++) button(THREE[i], c.right - 12 * u - SIZE * u / 2, c.top + 12 * u + SIZE * u / 2 + i * (SIZE * u + gap), 6 * u, gap / 2);
    }

    private void slim(RectF c, RectF part) {
        glass(c, 24, part);
        float pad = 8 * u;
        RectF tank = new RectF(c.left + pad, c.top + pad, c.left + pad + (c.width() > 290 * u ? 106 : 94) * u, c.bottom - pad);
        tank(tank, 17);
        float x = tank.left + 11 * u;
        level(x, tank.top + 32 * u, 30);
        if (draws(LIVE)) fit(left(), x, tank.top + 47 * u, 10.5f, SEMI, Look.TEXT, tank.right - 6 * u);
        if (draws(LIVE)) icon(Icons.BOLT, tank.right - 14 * u, tank.top + 14 * u, 12.5f, now.plugged ? Look.TEXT : Look.SOFT);
        spots[HOME].set(tank);
        float left = tank.right + 11 * u, right = c.right - pad - 3 * u, wide = right - left;
        int buttons = wide > 205 * u ? 3 : wide > 120 * u ? 2 : 1;
        float strip = (buttons * SIZE + (buttons - 1) * 8) * u, end = right - strip - 9 * u;
        facts(left, c.centerY() - 14 * u, end, end - left > 146 * u ? 3 : end - left > 86 * u ? 2 : 1);
        spots[HEAT].set(tank.right, c.top, end + 4 * u, c.bottom);
        buttons(right - strip, right, c.centerY(), buttons);
    }

    // ---- what they are made of

    private boolean draws(int layer) {
        return (layers & layer) != 0;
    }

    /** Everything that the still layer depends on. */
    static String still(Now now) {
        return now.level + " " + (now.plugged || now.level > 15) + now.alive + Arrays.toString(now.on) + now.game + now.fps + " " + now.mins + " " + Arrays.hashCode(now.trace) + now.say;
    }

    private void battery(RectF c, boolean roomy) {
        float x = c.left + 13 * u, top = c.top, edge = c.right - 9 * u;
        level(x, top + 70 * u, roomy ? 52 : 46);
        if (!draws(LIVE)) return;
        icon(Icons.BOLT, x + 4.5f * u, top + 17.5f * u, 13, Look.TEXT);
        // Without the module nobody says when to look again, so say when this was.
        write(!now.alive && !now.clock.isEmpty() ? "Pukul " + now.clock : !now.plugged ? "Dipakai" : now.full ? "Penuh" : now.charging ? "Mengisi" : "Tercolok", x + 13.5f * u, top + 21.2f * u, 10, SEMI, Look.SOFT, LEFT);
        // Plugged in and still being used up: that deserves its sign.
        if (roomy && !Float.isNaN(now.watts)) write((now.plugged && now.watts < -.05f ? "−" : "") + tenth(Math.abs(now.watts)) + " W", c.right - 12 * u, top + 21.2f * u, 10, SEMI, Look.SOFT, RIGHT);
        fit(left(), x, top + 90 * u, 12.5f, SEMI, Look.TEXT, edge);
        // Only where nothing else is written below.
        if (c.height() > 135 * u) return;
        if (!now.plugged && now.play != Now.NONE) fit("atau " + say(now.play) + " main", x, top + 105.5f * u, 9.6f, MEDIUM, Look.SOFT, edge);
        else if (now.plugged && !now.full && !now.until.isEmpty()) fit("penuh pukul " + now.until, x, top + 105.5f * u, 9.6f, MEDIUM, Look.SOFT, edge);
    }

    /** The big number. Its first digit starts exactly at x, whatever digit it is. */
    private void level(float x, float y, float size) {
        if (!draws(STILL)) return;
        String what = now.level == Now.NONE ? "–" : Integer.toString(now.level);
        text.setTypeface(faces[BOLD]);
        text.setTextSize(size * u);
        text.setLetterSpacing(-.045f);
        text.setTextAlign(LEFT);
        text.getTextBounds(what, 0, 1, bounds);
        float at = x - bounds.left, wide = write(what, at, y, size, BOLD, Look.TEXT, LEFT);
        if (now.level != Now.NONE) write("%", at + wide, y, size * .47f, BOLD, 0xd9ffffff, LEFT);
    }

    private void facts(float x, float y, float right, int count) {
        if (!draws(LIVE)) return;
        float step = count > 1 ? Math.min(64 * u, (right - x - 44 * u) / (count - 1)) : 0;
        fact(x, y, Icons.HEAT, Look.level(now.heat, 40, 43), degrees(now.heat), "Baterai");
        if (count > 1) fact(x + step, y, Icons.CHIP, Look.level(now.chip, 75, 83), degrees(now.chip), "Chip");
        if (count > 2) fact(x + 2 * step, y, Icons.RAM, look.one, now.ramFree == Now.NONE ? "–" : tenth(now.ramFree / 1024f), "GB bebas");
    }

    private void fact(float x, float y, String icon, int tint, String value, String name) {
        icon(icon, x + 5.5f * u, y + 5.2f * u, 12.5f, tint);
        write(value, x + 14.5f * u, y + 9.8f * u, 13, BOLD, Look.TEXT, LEFT);
        write(name, x, y + 22 * u, 8.4f, MEDIUM, Look.SOFT, LEFT);
    }

    /** The last match, or for a moment the answer to a button. */
    private void match(RectF c) {
        if (!draws(STILL)) return;
        block(c, 15, 0x14ffffff);
        rim(c, 15, 0x26ffffff, 0x0affffff, 0x14ffffff);
        float x = c.left + 11 * u;
        if (!now.say.isEmpty()) {
            int cut = now.say.indexOf(" • ");
            boolean busy = now.on[CLEAN];
            icon(now.bad ? Icons.NOTE : busy ? Icons.BROOM : Icons.CHECK, c.left + 19 * u, c.centerY(), 17, now.bad ? Look.WARM : busy ? look.one : Look.GOOD);
            String one = cut < 0 ? now.say : now.say.substring(0, cut), two = cut < 0 ? "" : now.say.substring(cut + 3);
            fit(one, c.left + 33 * u, cut < 0 ? c.centerY() + 4 * u : c.centerY() - 2.5f * u, 11, SEMI, Look.TEXT, c.right - 8 * u);
            fit(two, c.left + 33 * u, c.centerY() + 12 * u, 10, MEDIUM, Look.SOFT, c.right - 8 * u);
            return;
        }
        if (now.fps == Now.NONE) {
            icon(Icons.GAME, c.left + 19 * u, c.centerY(), 17, look.one);
            fit(now.alive ? "Belum ada match" : "Modul belum terhubung", c.left + 34 * u, c.centerY() + 4 * u, 10.5f, SEMI, Look.SOFT, c.right - 8 * u);
            return;
        }
        float wide = write(Integer.toString(now.fps), x - u, c.top + 27 * u, 24, BOLD, Look.TEXT, LEFT);
        write("FPS", x + wide + 1.5f * u, c.top + 27 * u, 8.6f, BOLD, look.one, LEFT);
        float from = x + wide + 24 * u;
        if (c.right - from > 40 * u) trace(from, c.top + 12 * u, c.right - 11 * u, c.bottom - 20 * u, c.bottom);
        fit(now.game + " · " + now.mins + " mnt", x, c.top + 43.5f * u, 8.6f, MEDIUM, Look.SOFT, c.right - 8 * u);
    }

    private void buttons(float left, float right, float y, int count) {
        float step = count > 1 ? (right - left - SIZE * u) / (count - 1) : 0, reach = count > 1 ? (step - SIZE * u) / 2 : 6 * u;
        for (int i = 0; i < count; i++) button(count == 4 ? i : count == 3 ? THREE[i] : TWO[i], left + SIZE * u / 2 + step * i, y, reach, 6 * u);
    }

    /** across, down: how far around it a finger still counts. */
    private void button(int which, float x, float y, float across, float down) {
        float half = SIZE * u / 2;
        RectF b = new RectF(x - half, y - half, x + half, y + half);
        spots[which].set(b.left - across, b.top - down, b.right + across, b.bottom + down);
        if (!draws(STILL)) return;
        boolean on = now.on[which];
        if (on) {
            fill.setColor(0xffffffff);
            fill.setShader(new LinearGradient(b.left, b.top, b.right, b.bottom, look.deep1, look.deep2, CLAMP));
            g.drawRoundRect(b, 13 * u, 13 * u, fill);
            fill.setShader(null);
        } else block(b, 13, 0x1cffffff);
        rim(b, 13, on ? 0x66ffffff : 0x30ffffff, 0x10ffffff, 0x1effffff);
        icon(DRAWN[which], x, y, 18, now.alive ? on ? Look.TEXT : 0xe6ffffff : 0x66ffffff);
    }

    private void trace(float l, float t, float r, float b, float floor) {
        int[] v = now.trace;
        if (v.length < 2) return;
        int most = 30, least = 1000;
        for (int one : v) {
            most = Math.max(most, one);
            least = Math.min(least, one);
        }
        // Small dips stay small: the scale always reaches down to two thirds.
        least = Math.min(least, most * 2 / 3);
        Path way = new Path();
        float px = 0, py = 0;
        for (int i = 0; i < v.length; i++) {
            float x = l + (r - l) * i / (v.length - 1), y = b - (b - t) * (v[i] - least) / Math.max(1, most - least);
            if (i == 0) way.moveTo(x, y);
            else way.cubicTo((px + x) / 2, py, (px + x) / 2, y, x, y);
            px = x;
            py = y;
        }
        Path area = new Path(way);
        area.lineTo(r, floor);
        area.lineTo(l, floor);
        area.close();
        fill.setColor(0xffffffff);
        fill.setShader(new ComposeShader(new LinearGradient(l, 0, l + (r - l) * .35f, 0, 0x00ffffff, 0xffffffff, CLAMP),
                new LinearGradient(0, t, 0, floor - 2 * u, Look.fade(look.two, .42f), Look.fade(look.two, 0), CLAMP), PorterDuff.Mode.SRC_IN));
        g.drawPath(area, fill);
        fill.setShader(null);
        line.setColor(0xffffffff);
        line.setStrokeWidth(2 * u);
        line.setShader(new LinearGradient(l, 0, r, 0, new int[]{Look.fade(look.one, 0), look.one, look.two}, new float[]{0, .18f, 1}, CLAMP));
        g.drawPath(way, line);
        line.setShader(null);
        fill.setColor(Look.fade(look.two, .4f));
        g.drawCircle(px, py, 4.6f * u, fill);
        fill.setColor(0xffffffff);
        g.drawCircle(px, py, 2.3f * u, fill);
    }

    /** A dark well with the liquid in it, as on the first page of the module. */
    private void tank(RectF c, float radius) {
        if (!draws(STILL)) return;
        fill.setColor(0xffffffff);
        fill.setShader(new LinearGradient(c.left, c.top, c.right, c.bottom, Look.fade(look.night1, .78f), Look.fade(look.night2, .78f), CLAMP));
        g.drawRoundRect(c, radius * u, radius * u, fill);
        fill.setShader(null);
        liquid(c, radius, .95f);
        rim(c, radius, 0x59ffffff, 0x14ffffff, 0x33ffffff);
    }

    private void liquid(RectF c, float radius, float strength) {
        g.save();
        g.clipPath(outline(c, radius));
        float w = c.width(), level = now.level == Now.NONE ? 50 : now.level, high = c.bottom - c.height() * Math.max(5, level) * .9f / 100;
        int top = look.deep1, low = look.deep2, shine = look.one;
        if (!now.plugged && level <= 15) {
            top = 0xffdf5750;
            low = 0xff9b2a54;
            shine = Look.HOT;
        }
        for (int i = 0; i < 2; i++) {
            float lift = i == 0 ? 3.4f * u : 0, size = (i == 0 ? 3.6f : 2.7f) * u, turn = i == 0 ? 2.4f : 5.1f, wide = i == 0 ? 78 * u : 64 * u;
            Path wave = new Path();
            wave.moveTo(c.left, c.bottom);
            for (float x = 0; x <= w + 2 * u; x += 2 * u) wave.lineTo(c.left + x, high - lift + size * (float) Math.sin(x / wide * 2 * Math.PI + turn));
            wave.lineTo(c.right + 2 * u, c.bottom);
            wave.close();
            fill.setColor(0xffffffff);
            fill.setShader(i == 0 ? new LinearGradient(c.left, 0, c.right, 0, Look.fade(top, .5f * strength), Look.fade(low, .5f * strength), CLAMP)
                    : new LinearGradient(c.left, high, c.right, c.bottom, Look.fade(top, strength), Look.fade(low, strength), CLAMP));
            g.drawPath(wave, fill);
            if (i == 0) continue;
            // Light on the surface that fades with the depth, and a glint to the right.
            g.clipPath(wave);
            fill.setShader(new LinearGradient(0, high - size, 0, high + 34 * u, Look.fade(shine, .46f), Look.fade(shine, 0), CLAMP));
            g.drawRect(c.left, high - size, c.right, high + 34 * u, fill);
            fill.setShader(new RadialGradient(c.right - w * .08f, high, w * .75f, 0x2effffff, 0x00ffffff, CLAMP));
            g.drawRect(c.left, high - size, c.right, c.bottom, fill);
        }
        fill.setShader(null);
        g.restore();
    }

    /**
     * Frosted glass: the wallpaper behind the card, blurred, dimmed and livelier. There
     * is nothing sharp in it, so it is mixed in an eighth of the size and in finer
     * steps than the screen has, and only the last pass covers the whole card.
     */
    private void glass(RectF c, float radius, RectF part) {
        if (!draws(STILL)) return;
        int w = Math.max(8, Math.round(c.width() / 8)), h = Math.max(8, Math.round(c.height() / 8));
        Bitmap mix = Bitmap.createBitmap(w, h, Bitmap.Config.RGBA_F16);
        Canvas on = new Canvas(mix);
        RectF all = new RectF(0, 0, w, h);
        fill.setColor(0xffffffff);
        if (look.glass != null && part != null) {
            ColorMatrix lively = new ColorMatrix();
            lively.setSaturation(1.45f);
            fill.setShader(null);
            fill.setColorFilter(new ColorMatrixColorFilter(lively));
            on.drawBitmap(look.glass, new Rect(Math.round(part.left), Math.round(part.top), Math.round(part.right), Math.round(part.bottom)), all, fill);
            fill.setColorFilter(null);
            fill.setShader(new LinearGradient(0, 0, 0, h, Look.fade(look.base, .46f), Look.fade(look.base, .66f), CLAMP));
        } else fill.setShader(new LinearGradient(0, 0, w, h, Look.fade(Look.tone(look.one, .27f, .55f), .95f), Look.fade(look.base, .95f), CLAMP));
        on.drawRect(all, fill);
        float reach = Math.max(h, w * .3f);
        fill.setShader(new RadialGradient(w * .02f, 0, reach * 1.35f, Look.fade(look.one, .22f), Look.fade(look.one, 0), CLAMP));
        on.drawRect(all, fill);
        fill.setShader(new RadialGradient(w, h, reach * 1.25f, Look.fade(look.two, .2f), Look.fade(look.two, 0), CLAMP));
        on.drawRect(all, fill);

        BitmapShader wide = new BitmapShader(mix, CLAMP, CLAMP);
        Matrix place = new Matrix();
        place.setScale(c.width() / w, c.height() / h);
        place.postTranslate(c.left, c.top);
        wide.setLocalMatrix(place);
        fill.setShader(wide);
        g.drawRoundRect(c, radius * u, radius * u, fill);
        fill.setShader(null);
        mix.recycle();
        rim(c, radius, 0x66ffffff, 0x14ffffff, 0x3cffffff);
    }

    // ---- small helpers

    private Path outline(RectF c, float radius) {
        Path shape = new Path();
        shape.addRoundRect(c, radius * u, radius * u, Path.Direction.CW);
        return shape;
    }

    private void block(RectF c, float radius, int color) {
        fill.setShader(null);
        fill.setColor(color);
        g.drawRoundRect(c, radius * u, radius * u, fill);
    }

    /** A hairline that catches light in two corners. */
    private void rim(RectF c, float radius, int from, int middle, int to) {
        float half = u / 2;
        line.setStrokeWidth(u);
        line.setColor(0xffffffff);
        line.setShader(new LinearGradient(c.left, c.top, c.right, c.bottom, new int[]{from, middle, to}, new float[]{0, .5f, 1}, CLAMP));
        g.drawRoundRect(c.left + half, c.top + half, c.right - half, c.bottom - half, radius * u - half, radius * u - half, line);
        line.setShader(null);
    }

    private void icon(String data, float x, float y, float size, int color) {
        line.setShader(null);
        line.setColor(color);
        line.setStrokeWidth(1.55f * u);
        Icons.draw(g, data, x, y, size * u, line);
    }

    private float write(String what, float x, float y, float size, int face, int color, Paint.Align align) {
        text.setTypeface(faces[face]);
        text.setTextSize(size * u);
        text.setLetterSpacing(size >= 20 ? -.045f : size >= 12 ? -.015f : 0);
        text.setColor(color);
        text.setTextAlign(align);
        g.drawText(what, x, y, text);
        return text.measureText(what);
    }

    /** Smaller, and then shorter, when there is no room for all of it. */
    private void fit(String what, float x, float y, float size, int face, int color, float right) {
        text.setTypeface(faces[face]);
        text.setTextSize(size * u);
        text.setLetterSpacing(0);
        float wide = text.measureText(what), room = right - x;
        if (wide > room) {
            size = Math.max(size * .82f, size * room / wide * .985f);
            text.setTextSize(size * u);
            int fits = text.breakText(what, true, room, null);
            if (fits < what.length()) what = what.substring(0, Math.max(1, fits - 1)).trim() + "…";
        }
        write(what, x, y, size, face, color, LEFT);
    }

    private String left() {
        // Without a place of its own, an answer borrows this line.
        if (!now.say.isEmpty() && spots[GAME].isEmpty()) return now.say.substring(now.say.indexOf(" • ") < 0 ? 0 : now.say.indexOf(" • ") + 3);
        if (now.plugged && now.full) return "Boleh dicabut";
        if (now.plugged && !now.charging) return now.watts < -.5f ? "Baterai ikut terpakai" : "Daya dari charger";
        if (now.plugged && now.minutes >= 1440) return "Mengisi sangat pelan";
        String time = say(now.minutes);
        return time.isEmpty() ? "Menghitung…" : time + " lagi";
    }

    /** For a screen reader. */
    String words() {
        return "Baterai " + (now.level == Now.NONE ? "belum terbaca" : now.level + " persen, " + now.heat + " derajat, " + left()) + (now.fps == Now.NONE ? "" : ". Match terakhir " + now.game + ", " + now.fps + " FPS");
    }

    static String degrees(int value) {
        return value == Now.NONE ? "–" : value + "°";
    }

    static String tenth(float value) {
        int t = Math.round(value * 10);
        return t / 10 + "," + Math.abs(t % 10);
    }

    /** Rounded the way a person would say it. */
    static String say(int minutes) {
        if (minutes == Now.NONE) return "";
        if (minutes < 60) return Math.max(5, minutes / 5 * 5) + " mnt";
        int all = minutes / 10 * 10, days = all / 1440;
        if (days > 0) return days + " hari" + (all % 1440 < 60 ? "" : " " + all % 1440 / 60 + " j");
        return all / 60 + " j" + (all % 60 == 0 ? "" : " " + all % 60 + " m");
    }
}
