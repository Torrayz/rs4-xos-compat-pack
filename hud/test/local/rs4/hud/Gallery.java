package local.rs4.hud;

import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.BlurMaskFilter;
import android.graphics.Canvas;
import android.graphics.LinearGradient;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.PorterDuff;
import android.graphics.PorterDuffXfermode;
import android.graphics.RadialGradient;
import android.graphics.RectF;
import android.graphics.Shader;
import android.os.Handler;
import android.os.Looper;
import java.io.File;
import java.io.FileOutputStream;

/**
 * Pictures for docs/preview, drawn by the overlay's own code with sample values:
 *   Gallery overlay OUT SETTINGS
 *   Gallery pages OUT SETTINGS      the two readings and three control pages
 *   Gallery phone IN OUT            a screenshot in a phone frame
 *   Gallery banner PHONE1 PHONE2 PHONE3 OUT SETTINGS
 */
public final class Gallery {
    private static final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG | Paint.FILTER_BITMAP_FLAG);

    public static void main(String[] args) throws Exception {
        Looper.prepareMainLooper();
        if (!Hud.fonts()) throw new IllegalStateException("Font sistem");
        if ("overlay".equals(args[0])) overlay(args[1], args[2]);
        else if ("pages".equals(args[0])) pages(args[1], args[2]);
        else if ("phone".equals(args[0])) save(frame(BitmapFactory.decodeFile(args[1]), 14, 46), args[2]);
        else banner(args);
        System.exit(0);
    }

    private static void save(Bitmap all, String path) throws Exception {
        try (FileOutputStream out = new FileOutputStream(new File(path))) {
            all.compress(path.endsWith(".webp") ? Bitmap.CompressFormat.WEBP : Bitmap.CompressFormat.PNG, path.endsWith(".webp") ? 92 : 100, out);
        }
        System.out.println(path + " " + all.getWidth() + "x" + all.getHeight());
    }

    private static Paint fill(int color) {
        paint.reset();
        paint.setFlags(Paint.ANTI_ALIAS_FLAG | Paint.FILTER_BITMAP_FLAG);
        paint.setColor(color);
        return paint;
    }

    private static Paint fade(float x0, float y0, float x1, float y1, int... colors) {
        fill(0xffffffff).setShader(new LinearGradient(x0, y0, x1, y1, colors, null, Shader.TileMode.CLAMP));
        return paint;
    }

    /** Dusk, hills and a neon road: a game that belongs to nobody. */
    static void scene(Canvas canvas, float w, float h) {
        canvas.drawRect(0, 0, w, h, fade(0, 0, 0, h * .62f, 0xff141a45, 0xff3d2f7c, 0xffb4527f, 0xfff2986b));
        float x = w * .31f, y = h * .5f;
        fill(0xffffffff).setShader(new RadialGradient(x, y, h * .5f, new int[]{0xffffe3b0, 0x66ff9d6e, 0x00ff7a7a}, new float[]{0, .35f, 1}, Shader.TileMode.CLAMP));
        canvas.drawCircle(x, y, h * .5f, paint);
        canvas.drawCircle(x, y, h * .15f, fill(0xffffe9c4));
        int[] hills = {0xff5a3a78, 0xff3a2a66, 0xff201b48};
        for (int i = 0; i < 3; i++) {
            Path hill = new Path();
            hill.moveTo(0, h);
            for (float at = 0; at <= w + 8; at += 8) {
                double t = at / w * 6.283;
                hill.lineTo(at, (float) (h * (.5 + i * .045) + h * .05 * Math.sin(t * (1.6 + i) + i * 2) + h * .025 * Math.sin(t * (5 + i * 2) + i)));
            }
            hill.lineTo(w, h);
            canvas.drawPath(hill, fill(hills[i]));
        }
        float horizon = h * .64f;
        canvas.drawRect(0, horizon, w, h, fade(0, horizon, 0, h, 0xff17143a, 0xff0a0a1f));
        for (int i = -14; i <= 14; i++) {
            fill(0x386fd6ff).setStrokeWidth(2);
            canvas.drawLine(x + i * w * .018f, horizon, x + i * w * .16f, h, paint);
        }
        for (int i = 0; i < 9; i++) {
            float at = horizon + (h - horizon) * (float) Math.pow(i / 9f, 2.1);
            fill(0x306fd6ff).setStrokeWidth(2);
            canvas.drawLine(0, at, w, at, paint);
        }
        Path road = new Path();
        road.moveTo(x - w * .02f, horizon);
        road.lineTo(x + w * .02f, horizon);
        road.lineTo(x + w * .26f, h);
        road.lineTo(x - w * .26f, h);
        road.close();
        canvas.drawPath(road, fade(0, horizon, 0, h, 0xff201c4a, 0xff12122c));
        for (int side = -1; side <= 1; side += 2) {
            fill(side < 0 ? 0xff7ee7ff : 0xffff8bd6).setStrokeWidth(6);
            paint.setMaskFilter(new BlurMaskFilter(7, BlurMaskFilter.Blur.SOLID));
            canvas.drawLine(x + side * w * .02f, horizon, x + side * w * .26f, h, paint);
        }
        // A small racer seen from behind.
        float cx = x - w * .03f, cy = h * .86f, s = h / 720f;
        fill(0x66ff5fae).setMaskFilter(new BlurMaskFilter(26 * s, BlurMaskFilter.Blur.NORMAL));
        canvas.drawOval(new RectF(cx - 92 * s, cy + 6 * s, cx + 92 * s, cy + 44 * s), paint);
        canvas.drawRoundRect(new RectF(cx - 78 * s, cy - 22 * s, cx + 78 * s, cy + 24 * s), 18 * s, 18 * s, fade(0, cy - 22 * s, 0, cy + 24 * s, 0xffff8a5c, 0xffc93b72));
        canvas.drawRoundRect(new RectF(cx - 50 * s, cy - 54 * s, cx + 50 * s, cy - 14 * s), 20 * s, 20 * s, fill(0xff2a1f52));
        canvas.drawRoundRect(new RectF(cx - 40 * s, cy - 47 * s, cx + 40 * s, cy - 22 * s), 12 * s, 12 * s, fade(0, cy - 47 * s, 0, cy - 22 * s, 0xff9be8ff, 0xff4a6fd0));
        for (int side = -1; side <= 1; side += 2) {
            canvas.drawRoundRect(new RectF(cx + side * 64 * s - 16 * s, cy + 14 * s, cx + side * 64 * s + 16 * s, cy + 40 * s), 8 * s, 8 * s, fill(0xff0d0b20));
            canvas.drawRoundRect(new RectF(cx + side * 58 * s - 13 * s, cy - 8 * s, cx + side * 58 * s + 13 * s, cy + 2 * s), 5 * s, 5 * s, fill(0xffffe08a));
        }
        // Touch controls, as every game has them.
        canvas.drawCircle(w * .095f, h * .79f, h * .125f, fill(0x24ffffff));
        fill(0x55ffffff).setStyle(Paint.Style.STROKE);
        paint.setStrokeWidth(3);
        canvas.drawCircle(w * .095f, h * .79f, h * .125f, paint);
        canvas.drawCircle(w * .107f, h * .765f, h * .052f, fill(0x88ffffff));
    }

    private static Sensors sensors() {
        Sensors now = new Sensors("/nothing", 0);
        now.fps = 118; now.goal = 120; now.gpu = 71; now.gpuMhz = 754; now.chip = 62; now.board = 45; now.battery = 38;
        int[] load = {42, 31, 28, 44, 22, 35, 18, 76, 64};
        System.arraycopy(load, 0, now.load, 0, 9);
        now.level = 72; now.watts = -2.13f; now.ramFree = 3280; now.ramTotal = 7692; now.bigMhz = 2200; now.littleMhz = 2000; now.ping = 38; now.minutes = 200;
        return now;
    }

    private static Bitmap paint(int width, int height) {
        return Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888);
    }

    private static Stats stats() {
        Stats stats = new Stats();
        int[] dip = {118, 117, 112, 101, 93, 96, 108, 115};
        for (int i = 0; i < 60; i++) stats.add(i >= 30 && i < 38 ? dip[i - 30] : 116 + (i * 7) % 5, 120, 1);
        return stats;
    }

    private static Panel panel(Style style, int page, int side) {
        Controls controls = new Controls("", new Handler(Looper.myLooper()), null, 42);
        controls.wifi = true; controls.net = "wifi"; controls.touch = "auto";
        Panel panel = new Panel(style, sensors(), stats(), controls, "Neon Racer", side);
        panel.page = page;
        panel.seconds = 761;
        panel.refresh = 120;
        panel.mode = "Performa";
        return panel;
    }

    private static Bitmap play(String settings) {
        Config config = new Config(settings);
        config.refresh();
        Style style = new Style(config, 2);
        Sensors now = sensors();
        Handler handler = new Handler(Looper.myLooper());
        int w = 1612, h = 720;
        Bitmap all = paint(w, h);
        Canvas canvas = new Canvas(all);
        scene(canvas, w, h);
        Chip chip = new Chip(style, now, Config.MINI, Config.LEFT);
        canvas.drawBitmap(part(chip.width(), chip.height(), chip, null, null), 28, 132, null);
        Panel panel = panel(style, Panel.SPEED, Config.RIGHT);
        int across = (int) style.px(Panel.WIDE), down = (int) style.px(Panel.HIGH);
        canvas.drawBitmap(part(across, down, null, panel, null), w - across - 26, 170, null);
        Note note = new Note(handler);
        int width = note.set(style, w, Note.LOCK, "Panel terkunci · usap 2x lagi untuk membuka", config.accent);
        canvas.drawBitmap(part(width, Math.round(style.px(Note.HIGH)), null, null, note), (w - width) / 2f, 26, null);
        return all;
    }

    private static Bitmap part(int width, int height, Chip chip, Panel panel, Note note) {
        Bitmap one = paint(width, height);
        Canvas own = new Canvas(one);
        if (chip != null) chip.paint(own); else if (panel != null) panel.paint(own); else note.paint(own);
        return one;
    }

    /** Rounded picture inside a dark frame, on a transparent ground. */
    static Bitmap frame(Bitmap picture, int edge, float radius) {
        int w = picture.getWidth(), h = picture.getHeight();
        Bitmap round = paint(w, h);
        Canvas inner = new Canvas(round);
        inner.drawRoundRect(new RectF(0, 0, w, h), radius, radius, fill(0xffffffff));
        fill(0xffffffff).setXfermode(new PorterDuffXfermode(PorterDuff.Mode.SRC_IN));
        inner.drawBitmap(picture, 0, 0, paint);
        Bitmap all = paint(w + 2 * edge, h + 2 * edge);
        Canvas canvas = new Canvas(all);
        canvas.drawRoundRect(new RectF(0, 0, all.getWidth(), all.getHeight()), radius + edge, radius + edge, fade(0, 0, all.getWidth(), all.getHeight(), 0xff3a3d4d, 0xff14151d, 0xff2a2c3a));
        canvas.drawRoundRect(new RectF(4, 4, all.getWidth() - 4, all.getHeight() - 4), radius + edge - 4, radius + edge - 4, fill(0xff050609));
        canvas.drawBitmap(round, edge, edge, fill(0xffffffff));
        return all;
    }

    private static void overlay(String out, String settings) throws Exception {
        save(frame(play(settings), 20, 54), out);
    }

    private static void pages(String out, String settings) throws Exception {
        Config config = new Config(settings);
        config.refresh();
        Style style = new Style(config, 2);
        int across = (int) style.px(Panel.WIDE), down = (int) style.px(Panel.HIGH), gap = 40, w = 3 * across + 4 * gap, h = 2 * down + 3 * gap;
        Bitmap all = paint(w, h);
        Canvas canvas = new Canvas(all);
        canvas.drawRoundRect(new RectF(0, 0, w, h), 54, 54, fade(0, 0, w, h, 0xff2c6e58, 0xff3d2f7c, 0xffb4527f));
        for (int page = 0; page < Panel.PAGES; page++) {
            float column = page < Panel.TOOLS ? page + .5f : page - Panel.TOOLS;
            canvas.drawBitmap(part(across, down, null, panel(style, page, Config.LEFT), null),
                    gap + column * (across + gap), page < Panel.TOOLS ? gap : down + 2 * gap, null);
        }
        save(all, out);
    }

    private static void banner(String[] args) throws Exception {
        int w = 1800, h = 760;
        Bitmap all = paint(w, h);
        Canvas canvas = new Canvas(all);
        Config config = new Config(args[5]);
        config.refresh();
        Style style = new Style(config, 2);
        Path shape = new Path();
        shape.addRoundRect(new RectF(0, 0, w, h), 44, 44, Path.Direction.CW);
        canvas.clipPath(shape);
        canvas.drawRect(0, 0, w, h, fade(0, 0, w, h, 0xff0d1022, 0xff17142f, 0xff0c1626));
        int[][] lights = {{160, -40, 620, 0x558a7bff}, {1500, 700, 760, 0x4466d4ff}, {1080, 60, 520, 0x33ff8bd6}};
        for (int[] light : lights) {
            fill(0xffffffff).setShader(new RadialGradient(light[0], light[1], light[2], light[3], light[3] & 0xffffff, Shader.TileMode.CLAMP));
            canvas.drawCircle(light[0], light[1], light[2], paint);
        }
        // The mark of the WebUI: two leaning bars.
        canvas.save();
        canvas.translate(96, 118);
        canvas.scale(2.1f, 2.1f);
        Path mark = new Path();
        mark.moveTo(14, 2); mark.lineTo(26, 2); mark.lineTo(12, 32); mark.lineTo(0, 32); mark.close();
        canvas.drawPath(mark, fill(config.accent));
        mark.reset();
        mark.moveTo(30, 2); mark.lineTo(42, 2); mark.lineTo(28, 32); mark.lineTo(16, 32); mark.close();
        canvas.drawPath(mark, fill(config.accent2));
        canvas.restore();
        style.write(canvas, "RS4 XOS", 96, 282, 38, Style.BOLD, 0xffffffff, Paint.Align.LEFT);
        style.write(canvas, "Compatibility Pack", 96, 362, 38, Style.BOLD, 0xffffffff, Paint.Align.LEFT);
        style.write(canvas, "Mode performa untuk semua game, overlay FPS,", 98, 432, 14.5f, Style.MEDIUM, 0xffb9c0d8, Paint.Align.LEFT);
        style.write(canvas, "kunci panel, dan perbaikan fitur XOS.", 98, 470, 14.5f, Style.MEDIUM, 0xffb9c0d8, Paint.Align.LEFT);
        String[] tags = {"itel RS4", "XOS 17 · 000470054", "KernelSU", "DWYOR"};
        float x = 96;
        for (int i = 0; i < tags.length; i++) {
            float width = style.measure(tags[i], 12, Style.BOLD) + 44;
            boolean last = i == tags.length - 1;
            style.block(canvas, x, 524, x + width, 574, 13, last ? 0x33ffc457 : 0x1fffffff);
            style.write(canvas, tags[i], x + width / 2, 557, 12, Style.BOLD, last ? Style.WARM : 0xffe7eaf6, Paint.Align.CENTER);
            x += width + 14;
        }
        // Three pages, the middle one in front.
        float[][] places = {{908, 150, .74f, -7}, {1408, 150, .74f, 7}, {1144, 74, .86f, 0}};
        int[] order = {0, 2, 1};
        for (int i = 0; i < 3; i++) {
            Bitmap phone = BitmapFactory.decodeFile(args[1 + order[i]]);
            float scale = places[i][2] * 420 / phone.getWidth(), wide = phone.getWidth() * scale, tall = phone.getHeight() * scale;
            canvas.save();
            canvas.translate(places[i][0] + wide / 2, places[i][1] + tall / 2);
            canvas.rotate(places[i][3]);
            fill(0xb0000000).setMaskFilter(new BlurMaskFilter(38, BlurMaskFilter.Blur.NORMAL));
            canvas.drawRoundRect(new RectF(-wide / 2 + 10, -tall / 2 + 26, wide / 2 - 10, tall / 2 + 26), 40, 40, paint);
            canvas.drawBitmap(phone, null, new RectF(-wide / 2, -tall / 2, wide / 2, tall / 2), fill(0xffffffff));
            canvas.restore();
        }
        save(all, args[4]);
    }
}
