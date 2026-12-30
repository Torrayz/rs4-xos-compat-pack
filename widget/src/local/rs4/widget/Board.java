package local.rs4.widget;

import android.app.ActivityManager;
import android.app.PendingIntent;
import android.appwidget.AppWidgetManager;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.SharedPreferences;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Canvas;
import android.graphics.RectF;
import android.os.BatteryManager;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.provider.Settings;
import android.text.format.DateFormat;
import android.util.Base64;
import android.util.SizeF;
import android.view.View;
import android.widget.RemoteViews;
import java.io.File;
import java.io.IOException;
import java.util.Date;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;

/** Collects what the card shows, draws it, and hands the picture to the launcher. */
final class Board {
    private static final Class<?>[] KINDS = {Card.class, Card.Small.class, Card.Slim.class};
    /** What a finger on each place asks for. The first three are switches. */
    private static final String[] ASK = {"overlay", "lock", "bypass", "clean", "open.home", "open.monitor", "open.gaming"};
    private static final int[] SPOT = {R.id.spot0, R.id.spot1, R.id.spot2, R.id.spot3, R.id.spot4, R.id.spot5, R.id.spot6};
    /** Sent by the module and kept, because this process comes and goes. */
    private static final String[] KEPT = {"now", "match", "trace", "facts", "glass", "at"};
    /** Blurred pixels per pixel of the screen, as in Glass.java of the module. */
    private static final int STEP = 16;
    private static final int PATIENCE = 2500;

    private static final class Shown {
        /** Everything on it, and what its still layer was drawn from. */
        String all = "", still = "";
        Bitmap layer;
    }

    private static Board board;

    private final Context context;
    private final SharedPreferences keep;
    private final AppWidgetManager manager;
    private final Handler later = new Handler(Looper.getMainLooper());
    /** What each widget shows at the moment, to leave it alone when nothing has changed. */
    private final Map<Integer, Shown> shown = new HashMap<>();
    private final Now now = new Now();
    private final Juice juice = new Juice();
    private Look look;
    private String worn = "";
    private boolean read, touched;
    private final PendingIntent[] taps = new PendingIntent[SPOT.length];

    static synchronized Board of(Context any) {
        if (board == null) board = new Board(any.getApplicationContext());
        return board;
    }

    private Board(Context context) {
        this.context = context;
        keep = context.getSharedPreferences("board", Context.MODE_PRIVATE);
        manager = AppWidgetManager.getInstance(context);
        // The module waits for this folder, so make it now.
        context.getFilesDir();
        juice.usual = keep.getFloat("usual", 0);
        juice.recent = keep.getFloat("recent", 0);
        juice.when = keep.getLong("when", 0);
        juice.charge = keep.getFloat("charge", 0);
    }

    /** Asked every time: the owner can change the size of everything on the screen. */
    private float density() {
        return context.getResources().getDisplayMetrics().density;
    }

    /** Widgets that are gone. */
    void forget(int[] ids) {
        for (int id : ids) shown.remove(id);
    }

    // ---- news

    void accept(Intent news) {
        SharedPreferences.Editor edit = null;
        for (String key : KEPT) {
            String text = news.getStringExtra(key);
            if (text == null || text.equals(keep.getString(key, null))) continue;
            if (edit == null) edit = keep.edit();
            edit.putString(key, text);
            read = false;
        }
        int boot = boot();
        if (keep.getInt("boot", -1) != boot) {
            if (edit == null) edit = keep.edit();
            edit.putInt("boot", boot);
        }
        if (edit != null) edit.apply();
        String say = news.getStringExtra("say");
        now.say = say == null ? "" : say;
        now.bad = news.hasExtra("bad");
        if (now.bad) Journal.add(context, "W", "Modul menolak permintaan widget");
        now.chip = news.getIntExtra("chip", Now.NONE);
        now.alive = true;
        // A switch that was turned here is as the module says, also when that is what it said before.
        if (touched) read = touched = false;
    }

    private int boot() {
        return Settings.Global.getInt(context.getContentResolver(), Settings.Global.BOOT_COUNT, 0);
    }

    private static int number(String[] parts, int at, int other) {
        try {
            return at < parts.length ? Integer.parseInt(parts[at]) : other;
        } catch (NumberFormatException error) {
            return other;
        }
    }

    /** "now": three switches, look of the card, colours, full battery in mAh. */
    private void read() {
        if (read) return;
        read = true;
        String[] part = keep.getString("now", "").split("\\|");
        for (int i = 0; i < 3; i++) now.on[i] = part.length > i && "on".equals(part[i]);
        now.on[Painter.CLEAN] = false;
        boolean solid = part.length > 3 && "solid".equals(part[3]);
        String wear = (part.length > 4 ? part[4] : "") + (solid ? "" : keep.getString("glass", ""));
        if (look == null || !wear.equals(worn)) {
            worn = wear;
            look = new Look(part.length > 4 ? part[4] : null, solid ? null : glass());
        }
        now.capacity = number(part, 5, 0);

        // The lines of the history as the module writes them, see docs/TEKNIS.md.
        String[] match = keep.getString("match", "").split("\\|"), facts = keep.getString("facts", "").split("\\|");
        now.fps = match.length > 6 ? number(match, 5, Now.NONE) : Now.NONE;
        now.goal = number(match, 6, 0);
        now.mins = number(match, 4, 0);
        now.game = match.length > 2 ? Names.of(context, match[2]) : "";
        now.drain = number(facts, 6, 0);
        String[] points = keep.getString("trace", "").replace("P|", "").trim().split(" ");
        // Two points of the minute-by-minute record become one, or three, or more.
        int each = Math.max(1, (points.length + 23) / 24), count = points.length < 2 ? 0 : (points.length + each - 1) / each;
        now.trace = new int[count];
        for (int i = 0; i < count; i++) {
            int sum = 0, n = 0;
            for (int k = i * each; k < Math.min(points.length, i * each + each); k++, n++) sum += number(points[k].split(","), 0, 0);
            now.trace[i] = sum / n;
        }
    }

    private Bitmap glass() {
        String text = keep.getString("glass", "");
        if (text.length() < 100) return null;
        try {
            byte[] data = Base64.decode(text, Base64.DEFAULT);
            return BitmapFactory.decodeByteArray(data, 0, data.length);
        } catch (IllegalArgumentException damaged) {
            Journal.add(context, "W", "Latar kaca tidak bisa dibaca");
            return null;
        }
    }

    /** What every app may read. No permission, no root. */
    private void measure() {
        Intent state = context.registerReceiver(null, new IntentFilter(Intent.ACTION_BATTERY_CHANGED));
        BatteryManager battery = context.getSystemService(BatteryManager.class);
        if (state != null) {
            int scale = Math.max(1, state.getIntExtra(BatteryManager.EXTRA_SCALE, 100));
            now.level = Math.round(100f * state.getIntExtra(BatteryManager.EXTRA_LEVEL, 0) / scale);
            now.heat = Math.round(state.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, 0) / 10f);
            now.plugged = state.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0) != 0;
            now.full = state.getIntExtra(BatteryManager.EXTRA_STATUS, 0) == BatteryManager.BATTERY_STATUS_FULL || now.level >= 100;
            // Microampere, positive while charging, and millivolt.
            int amps = battery.getIntProperty(BatteryManager.BATTERY_PROPERTY_CURRENT_NOW), volts = state.getIntExtra(BatteryManager.EXTRA_VOLTAGE, 0);
            now.watts = amps == Integer.MIN_VALUE || volts <= 0 ? Float.NaN : (float) (amps / 1e6 * volts / 1e3);
            // Less than this only keeps the level, for example at the limit that was set.
            // A little less is enough to go on calling it charging, or the word would flicker.
            now.charging = now.plugged && !now.full && now.watts > (now.charging ? .2f : .5f);
            float left = battery.getIntProperty(BatteryManager.BATTERY_PROPERTY_CHARGE_COUNTER) / 1000f, drain = -amps / 1000f;
            if (left <= 0) left = now.capacity * now.level / 100f;
            time(left, drain, battery.computeChargeTimeRemaining());
        }
        ActivityManager.MemoryInfo memory = new ActivityManager.MemoryInfo();
        context.getSystemService(ActivityManager.class).getMemoryInfo(memory);
        now.ramFree = (int) (memory.availMem >> 20);
    }

    private void time(float left, float drain, long charging) {
        long clock = System.currentTimeMillis();
        now.clock = DateFormat.format("HH.mm", new Date(clock)).toString();
        if (juice.add(clock, left, now.plugged, drain)) keep.edit().putFloat("usual", juice.usual).putFloat("recent", juice.recent)
                .putLong("when", juice.when).putFloat("charge", juice.charge).apply();
        now.until = "";
        now.play = now.drain > 100 ? Juice.minutes(left, now.level, now.drain) : Now.NONE;
        if (!now.plugged) {
            now.minutes = juice.minutes(left, now.level);
            return;
        }
        now.minutes = Now.NONE;
        if (!now.charging) return;
        if (charging > 0) now.minutes = (int) (charging / 60000);
        else if (now.capacity > left) now.minutes = (int) ((now.capacity - left) / -drain * 60);
        if (now.minutes > 0 && now.minutes < 1440) now.until = DateFormat.format("HH.mm", new Date(clock + now.minutes * 60000L)).toString();
    }

    // ---- the picture

    /** Returns how many widgets there are. always: also those that would look the same. */
    int paint(boolean always) {
        read();
        measure();
        if (!now.alive) now.alive = keep.getInt("boot", -1) == boot() && keep.contains("now");
        int count = 0;
        for (Class<?> kind : KINDS) for (int id : manager.getAppWidgetIds(new ComponentName(context, kind))) {
            count++;
            int[] size = size(id);
            if (size[0] < 40 || size[1] < 40) continue;
            Shown last = shown.get(id);
            boolean whole = always || last == null;
            if (last == null) shown.put(id, last = new Shown());
            String place = size[0] + "x" + size[1] + " " + worn.hashCode() + " " + keep.getString("at", ""), all = now + " " + place, still = Painter.still(now) + " " + place;
            if (!whole && all.equals(last.all)) continue;
            Bitmap picture = Bitmap.createBitmap(size[0], size[1], Bitmap.Config.ARGB_8888);
            Canvas canvas = new Canvas(picture);
            Painter painter = draw(canvas, last, still, size[0], size[1]);
            // The launcher gets it in shared memory. RemoteViews would make that copy by itself and,
            // like the canvas, hold on to a megabyte until the next garbage collection. A dozen of
            // them piled up while the home screen was open. Made here, both can go right away.
            canvas.setBitmap(null);
            Bitmap copy = picture.asShared();
            picture.recycle();
            // The places of the buttons only change with the size, and then the launcher asks for all of it.
            if (whole) manager.updateAppWidget(id, places(face(copy, painter), painter));
            else manager.partiallyUpdateAppWidget(id, face(copy, painter));
            last.all = all;
            copy.recycle();
        }
        return count;
    }

    /** Pixels, upright. The launcher tells the size in dp and rounds it, so take what the module has seen. */
    private int[] size(int id) {
        Bundle options = manager.getAppWidgetOptions(id);
        float w = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH), h = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT);
        // One size for each way the phone can be held. The tall one is upright.
        Object sizes = options.get("appWidgetSizes");
        float tall = 0;
        if (sizes instanceof List) for (Object one : (List<?>) sizes) if (one instanceof SizeF && ((SizeF) one).getHeight() > tall) {
            w = ((SizeF) one).getWidth();
            h = tall = ((SizeF) one).getHeight();
        }
        float density = density();
        int[] size = {Math.round(w * density), Math.round(h * density)}, place = place(size[0], size[1]);
        return place == null ? size : new int[]{place[2], place[3]};
    }

    private Painter draw(Canvas canvas, Shown last, String still, int w, int h) {
        // As much air around it as XOS leaves around its own cards and the icons.
        float density = density(), x = 6.5f * density, y = (h < 120 * density ? 6 : 12) * density;
        RectF card = new RectF(x, y, w - x, h - y);
        Painter painter = new Painter(look, now);
        if (last.layer == null || !still.equals(last.still)) {
            if (last.layer != null) last.layer.recycle();
            last.layer = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888);
            Canvas below = new Canvas(last.layer);
            painter.draw(below, card, behind(card, w, h), Painter.STILL);
            below.setBitmap(null);
            last.still = still;
        }
        canvas.drawBitmap(last.layer, 0, 0, null);
        painter.draw(canvas, card, null, Painter.LIVE);
        return painter;
    }

    private RemoteViews face(Bitmap picture, Painter painter) {
        RemoteViews views = new RemoteViews(context.getPackageName(), R.layout.card);
        views.setImageViewBitmap(R.id.rs4_card, picture);
        views.setContentDescription(R.id.rs4_card, painter.words());
        return views;
    }

    private RemoteViews places(RemoteViews views, Painter painter) {
        for (int i = 0; i < Painter.SPOTS; i++) {
            RectF spot = painter.spots[i];
            views.setViewVisibility(SPOT[i], spot.isEmpty() ? View.GONE : View.VISIBLE);
            if (spot.isEmpty()) continue;
            views.setViewLayoutMargin(SPOT[i], RemoteViews.MARGIN_LEFT, Math.max(0, spot.left), 0);
            views.setViewLayoutMargin(SPOT[i], RemoteViews.MARGIN_TOP, Math.max(0, spot.top), 0);
            views.setViewLayoutWidth(SPOT[i], spot.width(), 0);
            views.setViewLayoutHeight(SPOT[i], spot.height(), 0);
            views.setContentDescription(SPOT[i], Painter.NAMES[i]);
            if (taps[i] == null) taps[i] = PendingIntent.getBroadcast(context, i, new Intent(context, Tap.class).setAction(ASK[i]),
                    PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
            views.setOnClickPendingIntent(SPOT[i], taps[i]);
        }
        return views;
    }

    /** "at": where the module has seen our cards on the screen, "x,y,w,h" each. The nearest size is ours. */
    private int[] place(int w, int h) {
        int[] best = null;
        int least = 12;
        for (String place : keep.getString("at", "").split(";")) {
            String[] n = place.split(",");
            int off = Math.abs(number(n, 2, 9999) - w) + Math.abs(number(n, 3, 9999) - h);
            if (n.length != 4 || off >= least) continue;
            least = off;
            best = new int[]{number(n, 0, 0), number(n, 1, 0), number(n, 2, w), number(n, 3, h)};
        }
        return best;
    }

    /** The piece of the blurred wallpaper under the card. Until its place is known: in the middle, in the first row. */
    private RectF behind(RectF card, int w, int h) {
        if (look.glass == null) return null;
        int[] place = place(w, h);
        float x = place == null ? (context.getResources().getDisplayMetrics().widthPixels - w) / 2f : place[0], y = place == null ? 73 * density() : place[1];
        RectF part = new RectF((x + card.left) / STEP, (y + card.top) / STEP, (x + card.right) / STEP, (y + card.bottom) / STEP);
        part.intersect(0, 0, look.glass.getWidth(), look.glass.getHeight());
        return part.width() < 2 || part.height() < 2 ? null : part;
    }

    // ---- fingers

    /** Show it at once, then ask. When nobody takes the note away, take it back. */
    void tap(String name) {
        read();
        touched = true;
        for (int i = 0; i < 3; i++) if (ASK[i].equals(name)) {
            now.on[i] = !now.on[i];
            name += now.on[i] ? ".on" : ".off";
            break;
        }
        if ("clean".equals(name)) {
            now.on[Painter.CLEAN] = true;
            now.say = "Menutup aplikasi latar…";
            now.bad = false;
        }
        if (!name.startsWith("open")) paint(false);
        final File note = ask(name);
        if (note != null) later.postDelayed(new Runnable() {
            @Override public void run() {
                if (note.delete()) silence();
            }
        }, PATIENCE);
    }

    private void silence() {
        Journal.add(context, "E", "Modul tidak menjawab tombol widget dalam 2,5 detik");
        read = false;
        read();
        now.say = "Modul tidak menjawab • Periksa di ReSukiSU";
        now.bad = true;
        paint(false);
    }

    /**
     * An empty file with a telling name. The module watches the folder, see module/widget.sh.
     * The time comes first: it takes them in the order of their names.
     */
    File ask(String what) {
        File note = new File(context.getFilesDir(), String.format(Locale.ROOT, "do.%012d.%s", SystemClock.uptimeMillis(), what));
        try {
            note.createNewFile();
            Journal.add(context, "I", "Permintaan: " + what);
            return note;
        } catch (IOException full) {
            Journal.add(context, "E", "Permintaan tidak tersimpan: " + what);
            return null;
        }
    }
}
