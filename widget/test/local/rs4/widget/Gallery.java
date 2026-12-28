package local.rs4.widget;

import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Canvas;
import android.graphics.LinearGradient;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.RadialGradient;
import android.graphics.RectF;
import android.graphics.Shader;
import android.graphics.Typeface;
import android.os.Looper;
import android.util.Base64;
import java.io.File;
import java.io.FileOutputStream;
import java.nio.file.Files;

/**
 * Pictures with sample values:
 *   Gallery sheet OUT COLORS
 *   Gallery home OUT COLORS WALLPAPER GLASS   as they sit on the home screen
 *   Gallery picker FOLDER COLORS              for the list of widgets of the launcher
 *   Gallery show OUT                          for docs/preview, on a wallpaper of our own
 *   Gallery cost COLORS GLASS TIMES           CPU time of one picture, in ms
 */
public final class Gallery {
    static Now sample() {
        Now now = new Now();
        now.level = 72;
        now.heat = 34;
        now.minutes = 562;
        now.ramFree = 3270;
        now.watts = -2.13f;
        now.chip = 46;
        now.play = 262;
        now.alive = true;
        now.on = new boolean[]{true, true, false, false};
        now.game = "MLBB";
        now.fps = 114;
        now.goal = 120;
        now.mins = 21;
        now.trace = new int[]{114, 117, 118, 112, 97, 109, 118, 116, 119, 117, 118, 104, 115, 119, 118, 117};
        return now;
    }

    public static void main(String[] a) throws Exception {
        Looper.prepareMainLooper();
        // An app gets the fonts from its parent process, this one has none.
        Typeface.class.getDeclaredMethod("loadPreinstalledSystemFontMap").invoke(null);
        try {
            if ("home".equals(a[0])) home(a);
            else if ("picker".equals(a[0])) picker(a);
            else if ("cost".equals(a[0])) cost(a);
            else if ("show".equals(a[0])) show(a[1]);
            else sheet(a);
        } catch (Throwable error) {
            error.printStackTrace(System.out);
        }
        System.exit(0);
    }

    private static void sheet(String[] a) throws Exception {
        Bitmap all = Bitmap.createBitmap(1440, 1612, Bitmap.Config.ARGB_8888), wall = Bitmap.createBitmap(720, 1612, Bitmap.Config.ARGB_8888);
        Canvas g = new Canvas(all), w = new Canvas(wall);
        Paint p = new Paint(Paint.ANTI_ALIAS_FLAG | Paint.FILTER_BITMAP_FLAG);
        p.setShader(new LinearGradient(0, 0, 720, 1612, new int[]{0xff20325e, 0xff6d4a8f, 0xffd98a7a, 0xff2d5b78}, null, Shader.TileMode.CLAMP));
        w.drawRect(0, 0, 720, 1612, p);
        p.setShader(null);
        g.drawBitmap(wall, 0, 0, p);
        g.drawBitmap(wall, 720, 0, p);
        Bitmap small = Bitmap.createScaledBitmap(wall, 45, 101, true);
        Look look = new Look(a[2], small), plain = new Look(a[2], null);
        Now now = sample(), charging = sample(), low = sample(), told = sample(), fresh = new Now();
        charging.plugged = charging.charging = true;
        charging.level = 41;
        charging.watts = 18.4f;
        charging.minutes = 55;
        charging.until = "20.15";
        charging.heat = 41;
        low.level = 12;
        low.minutes = 65;
        low.play = 34;
        low.heat = 30;
        told.say = "5 aplikasi ditutup • RAM +312 MB";
        told.level = 93;
        fresh.level = 50;
        fresh.heat = 31;
        fresh.ramFree = 2800;
        one(g, look, now, 47, 60, 626, 300);
        one(g, plain, charging, 767, 60, 626, 300);
        one(g, look, told, 47, 400, 626, 300);
        one(g, look, fresh, 767, 400, 626, 300);
        one(g, look, now, 47, 740, 230, 300);
        one(g, look, low, 311, 740, 230, 276);
        one(g, look, charging, 575, 740, 230, 276);
        one(g, look, now, 839, 740, 362, 300);
        one(g, look, now, 47, 1080, 626, 146);
        one(g, plain, low, 767, 1080, 626, 146);
        one(g, look, now, 47, 1266, 494, 300);
        one(g, look, now, 575, 1266, 494, 146);
        one(g, look, now, 1095, 1266, 300, 276);
        try (FileOutputStream f = new FileOutputStream(a[1])) {
            all.compress(Bitmap.CompressFormat.PNG, 100, f);
        }
    }

    private static void show(String out) throws Exception {
        int w = 1680, h = 1020;
        Bitmap all = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888);
        Canvas g = new Canvas(all);
        Paint p = new Paint(Paint.ANTI_ALIAS_FLAG | Paint.DITHER_FLAG);
        // Night sky, three soft lights, and ribbons that fold over each other.
        p.setShader(new LinearGradient(0, 0, w, h, new int[]{0xff0b0f24, 0xff1a1440, 0xff0a1826}, null, Shader.TileMode.CLAMP));
        g.drawRect(0, 0, w, h, p);
        float[][] lights = {{.16f, .12f, .55f}, {.62f, .3f, .5f}, {.9f, .92f, .6f}, {.36f, .98f, .5f}};
        int[] tints = {0xaa5b6bff, 0x99d357d8, 0xaa12b5c9, 0x88ff7a6b};
        for (int i = 0; i < lights.length; i++) {
            p.setShader(new RadialGradient(lights[i][0] * w, lights[i][1] * h, lights[i][2] * h, tints[i], tints[i] & 0xffffff, Shader.TileMode.CLAMP));
            g.drawRect(0, 0, w, h, p);
        }
        int[][] bands = {{0x66ffffff, 0x005b6bff}, {0x55ffd6f6, 0x00d357d8}, {0x55c8fbff, 0x0012b5c9}, {0x44ffe1d6, 0x00ff7a6b}};
        for (int i = 0; i < bands.length; i++) {
            Path band = new Path();
            float base = h * (.12f + .26f * i);
            band.moveTo(0, base);
            for (int x = 0; x <= w; x += 12) band.lineTo(x, base + (float) (Math.sin(x / 260.0 + i * 1.7) * 70 + Math.sin(x / 97.0 + i) * 18));
            band.lineTo(w, base + 330);
            band.lineTo(0, base + 330);
            band.close();
            p.setShader(new LinearGradient(0, base - 80, 0, base + 300, bands[i], null, Shader.TileMode.CLAMP));
            g.drawPath(band, p);
        }
        p.setShader(null);
        // Small and large again and again: a blur that needs no code of its own.
        Bitmap blur = all;
        for (int side = 4; side <= 16; side *= 2) blur = Bitmap.createScaledBitmap(blur, w / side, h / side, true);
        for (int i = 0; i < 2; i++) blur = Bitmap.createScaledBitmap(Bitmap.createScaledBitmap(blur, w / 40, h / 40, true), w / 16, h / 16, true);
        Now now = sample(), charging = sample(), told = sample(), low = sample();
        charging.plugged = charging.charging = true;
        charging.level = 41;
        charging.watts = 31.6f;
        charging.minutes = 55;
        charging.until = "20.15";
        charging.heat = 37;
        told.level = 88;
        told.minutes = 700;
        told.play = 330;
        told.say = "5 aplikasi ditutup • RAM +312 MB";
        low.level = 14;
        low.minutes = 105;
        low.play = 48;
        String aurora = "aab5ff-f6a9ee-0e101a", neon = "f498ec-00e3ed-160d16", ocean = "81c5fe-6cddd9-07121a", sunset = "ff9a9e-ffb46d-190c0d";
        on(g, blur, aurora, now, 60, 64, 782, 375);
        on(g, blur, sunset, charging, 60, 475, 255, 306);
        on(g, blur, neon, low, 351, 475, 491, 306);
        on(g, blur, aurora, now, 60, 817, 782, 139);
        on(g, blur, ocean, charging, 898, 64, 722, 346);
        on(g, blur, sunset, told, 898, 446, 722, 346);
        on(g, blur, neon, now, 898, 828, 722, 128);
        try (FileOutputStream f = new FileOutputStream(out)) {
            all.compress(Bitmap.CompressFormat.WEBP, 90, f);
        }
    }

    private static void on(Canvas g, Bitmap blur, String colors, Now now, float x, float y, float w, float h) {
        new Painter(new Look(colors, blur), now).draw(g, new RectF(x, y, x + w, y + h), new RectF(x / 16, y / 16, (x + w) / 16, (y + h) / 16), Painter.STILL | Painter.LIVE);
    }

    private static void cost(String[] a) throws Exception {
        byte[] data = Base64.decode(new String(Files.readAllBytes(new File(a[2]).toPath())).trim(), 0);
        Look look = new Look(a[1], BitmapFactory.decodeByteArray(data, 0, data.length));
        int times = Integer.parseInt(a[3]);
        long make = 0, draw = 0, live = 0;
        for (int i = 0; i < times; i++) {
            Now now = sample();
            now.level = 40 + i % 50;
            long t0 = android.os.Debug.threadCpuTimeNanos() / 1000;
            Bitmap one = Bitmap.createBitmap(652, 348, Bitmap.Config.ARGB_8888);
            Canvas g = new Canvas(one);
            long t1 = android.os.Debug.threadCpuTimeNanos() / 1000;
            new Painter(look, now).draw(g, new RectF(13, 24, 639, 324), new RectF(2, 10, 43, 29), Painter.STILL);
            long t2 = android.os.Debug.threadCpuTimeNanos() / 1000;
            new Painter(look, now).draw(g, new RectF(13, 24, 639, 324), null, Painter.LIVE);
            long t3 = android.os.Debug.threadCpuTimeNanos() / 1000;
            one.recycle();
            if (i >= times / 3) {
                make += t1 - t0;
                draw += t2 - t1;
                live += t3 - t2;
            }
            Thread.sleep(300);
        }
        int n = times - times / 3;
        System.out.println("buat " + make / n / 1000f + " ms, lapisan diam " + draw / n / 1000f + " ms, angka " + live / n / 1000f + " ms");
    }

    /** The size of a slot on XOS, with the same air around the card as in Board. */
    private static void picker(String[] a) throws Exception {
        String[] names = {"wide", "small", "slim"};
        int[][] sizes = {{652, 348}, {256, 348}, {652, 170}};
        for (int i = 0; i < 3; i++) {
            int w = sizes[i][0], h = sizes[i][1], y = h < 240 ? 12 : 24;
            Bitmap one = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888);
            new Painter(new Look(a[2], null), sample()).draw(new Canvas(one), new RectF(13, y, w - 13, h - y), null, Painter.STILL | Painter.LIVE);
            try (FileOutputStream f = new FileOutputStream(a[1] + "/" + names[i] + ".webp")) {
                one.compress(Bitmap.CompressFormat.WEBP, 90, f);
            }
        }
    }

    private static void home(String[] a) throws Exception {
        Bitmap all = Bitmap.createBitmap(1440, 1612, Bitmap.Config.ARGB_8888), wall = BitmapFactory.decodeFile(a[3]);
        Canvas g = new Canvas(all);
        Paint p = new Paint(Paint.ANTI_ALIAS_FLAG | Paint.FILTER_BITMAP_FLAG);
        float scale = Math.max(720f / wall.getWidth(), 1612f / wall.getHeight()), w = wall.getWidth() * scale, h = wall.getHeight() * scale;
        for (int i = 0; i < 2; i++) {
            g.save();
            g.clipRect(i * 720, 0, i * 720 + 720, 1612);
            g.drawBitmap(wall, null, new RectF(i * 720 + 360 - w / 2, 806 - h / 2, i * 720 + 360 + w / 2, 806 + h / 2), p);
            g.restore();
        }
        byte[] data = Base64.decode(new String(Files.readAllBytes(new File(a[4]).toPath())).trim(), 0);
        Look look = new Look(a[2], BitmapFactory.decodeByteArray(data, 0, data.length));
        Now now = sample();
        one(g, look, now, 47, 170, 626, 300);
        one(g, look, now, 47, 526, 230, 276);
        one(g, look, now, 311, 526, 362, 276);
        one(g, look, now, 47, 882, 626, 146);
        one(g, look, now, 47, 1238, 626, 300);
        one(g, new Look("a5adff-ee9aff-10131f", look.glass), now, 767, 170, 626, 300);
        one(g, new Look("a5adff-ee9aff-10131f", look.glass), now, 767, 526, 230, 276);
        one(g, new Look("a5adff-ee9aff-10131f", look.glass), now, 1031, 526, 362, 276);
        one(g, new Look("ffb199-ffc27a-1a100c", look.glass), now, 767, 882, 626, 146);
        one(g, new Look("7fd0ff-6fe6d6-0c141c", look.glass), now, 767, 1238, 626, 300);
        try (FileOutputStream f = new FileOutputStream(a[1])) {
            all.compress(Bitmap.CompressFormat.PNG, 100, f);
        }
    }

    private static void one(Canvas g, Look look, Now now, float x, float y, float w, float h) {
        float sx = x % 720 / 16, sy = y / 16;
        new Painter(look, now).draw(g, new RectF(x, y, x + w, y + h), new RectF(sx, sy, Math.min(45, sx + w / 16), sy + h / 16), Painter.STILL | Painter.LIVE);
    }
}
