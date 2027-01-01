package local.rs4.hud;

import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.LinearGradient;
import android.graphics.Paint;
import android.graphics.Shader;
import android.os.Handler;
import android.os.Looper;
import java.io.File;
import java.io.FileOutputStream;

/** Draws every view into one PNG, without a layer: Preview OUT SETTINGS [note]. */
public final class Preview {
    public static void main(String[] args) throws Exception {
        Looper.prepareMainLooper();
        if (!Hud.fonts()) throw new IllegalStateException("Font sistem");
        Config config = new Config(args[1]);
        config.refresh();
        Style style = new Style(config, args.length > 3 ? Float.parseFloat(args[3]) : 2);
        Sensors now = new Sensors("/nothing", 0);
        now.fps = 118; now.goal = 120; now.gpu = 71; now.gpuMhz = 754; now.chip = 62; now.board = 45; now.battery = 38;
        int[] load = {42, 31, 28, 44, 22, 35, 18, 76, 64};
        System.arraycopy(load, 0, now.load, 0, 9);
        now.level = 56; now.watts = -2.13f; now.ramFree = 3280; now.ramTotal = 7692; now.bigMhz = 2200; now.littleMhz = 2000;
        Stats stats = new Stats();
        for (int i = 0; i < 60; i++) stats.add(i > 38 && i < 44 ? 84 + i - 38 : 114 + (i * 7) % 7, 120, 1);
        Controls controls = new Controls("", new Handler(Looper.myLooper()), null, 42);
        controls.wifi = true; controls.net = "wifi"; controls.touch = "auto";
        now.ping = 38; now.minutes = 214;
        if (args.length > 2) { controls.last = "wifi"; controls.note = args[2]; }
        int across = (int) style.px(Panel.WIDE), down = (int) style.px(Panel.HIGH);
        Bitmap all = Bitmap.createBitmap(20 + Panel.PAGES * (across + 30), 450 + 2 * down, Bitmap.Config.ARGB_8888);
        Canvas canvas = new Canvas(all);
        Paint sky = new Paint();
        sky.setShader(new LinearGradient(0, 0, all.getWidth(), all.getHeight(), 0xff2c6e58, 0xff7a4b2a, Shader.TileMode.CLAMP));
        canvas.drawRect(0, 0, all.getWidth(), all.getHeight(), sky);
        int y = 20;
        for (int side = 0; side < 2; side++) for (int view = 0; view < 2; view++) {
            Chip chip = new Chip(style, now, view, side);
            put(canvas, side == 0 ? 0 : all.getWidth() - chip.width(), y + view * 90, chip.width(), chip.height(), chip, null);
        }
        now.fps = 92; put(canvas, 20, 220, 0, 0, new Chip(style, now, 1, 0), null);
        now.fps = 61; put(canvas, 20, 310, 0, 0, new Chip(style, now, 1, 0), null);
        now.fps = 118;
        Controls away = new Controls("", new Handler(Looper.myLooper()), null, 43);
        away.net = "data"; away.data = "on"; away.touch = "quick";
        for (int page = 0; page < Panel.PAGES; page++) for (int side = 0; side < 2; side++) {
            Panel panel = new Panel(style, now, stats, side == 0 ? controls : away, side == 0 ? "MLBB" : "PUBG Mobile Lite Indonesia", side);
            panel.page = page; panel.seconds = side == 0 ? 761 : 4210; panel.refresh = 120; panel.pinned = side == 1; panel.mode = side == 0 ? "Performa" : "Hemat Daya";
            put(canvas, 20 + page * (across + 30), 410 + side * (down + 20), across, down, null, panel);
        }
        String[][] notes = {{Note.LOCK, "Panel terkunci · usap 2x lagi untuk membuka"}, {Note.BATTERY, "Baterai 15% · cukup sekitar 45 m"}, {Note.HEAT, "Baterai 47° · terlalu panas, istirahat dulu"}};
        int[] colors = {config.accent, Style.WARM, Style.HOT};
        for (int i = 0; i < notes.length; i++) {
            Note note = new Note(new Handler(Looper.myLooper()));
            int width = note.set(style, 1500, notes[i][0], notes[i][1], colors[i]);
            Bitmap one = Bitmap.createBitmap(width, Math.round(style.px(Note.HIGH)), Bitmap.Config.ARGB_8888);
            note.paint(new Canvas(one));
            canvas.drawBitmap(one, all.getWidth() / 2f - width / 2f, 20 + i * 90, null);
        }
        try (FileOutputStream out = new FileOutputStream(new File(args[0]))) {
            all.compress(Bitmap.CompressFormat.PNG, 100, out);
        }
        System.out.println("drawn");
        System.exit(0);
    }

    private static void put(Canvas canvas, int x, int y, int width, int height, Chip chip, Panel panel) {
        if (width == 0) { width = chip.width(); height = chip.height(); }
        Bitmap one = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888);
        Canvas own = new Canvas(one);
        if (chip != null) chip.paint(own); else panel.paint(own);
        canvas.drawBitmap(one, x, y, null);
    }
}
