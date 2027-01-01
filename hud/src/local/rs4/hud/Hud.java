package local.rs4.hud;

import android.graphics.Canvas;
import android.graphics.Typeface;
import android.hardware.display.DisplayManagerGlobal;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.util.Log;
import android.view.DisplayInfo;
import android.view.MotionEvent;
import dalvik.system.VMRuntime;
import java.io.File;
import java.util.List;

/**
 * Overlay of RS4 XOS Compatibility Pack. Started by the game worker when a
 * game is on screen and gone when it leaves:
 *   Hud game PID MODULE SETTINGS TITLE
 *   Hud demo SECONDS MODULE SETTINGS TITLE
 */
public final class Hud implements Runnable, Controls.Listener, Shade.Listener {
    private static final String TAG = "RS4Hud";
    /** Published by the worker. The tests use a folder of their own. */
    private static final String RUN = System.getProperty("rs4.run", "/dev/rs4-ml-focus");
    private static final int ON = 2;
    /** Longest time without a finger on the panel before it closes again. */
    private static final int IDLE = 25000;
    /** The network is asked every five seconds, its summary is saved every half minute. */
    private static final int ASK = 5000, SAVE = 30000;

    private final Handler handler = new Handler(Looper.myLooper());
    private final DisplayManagerGlobal displays = DisplayManagerGlobal.getInstance();
    private final boolean demo;
    private final int pid;
    private final long end;
    private String title;
    private final Config config;
    private final Sensors sensors;
    private final Stats stats = new Stats();
    private final Controls controls;
    private final Power power = new Power();
    private final Alerts alerts = new Alerts();
    private final Note note;
    private final Shade shade;
    private final Grip grip = new Grip(RUN);
    private Ping ping;
    private long askNext, saveNext;
    private final long born = SystemClock.elapsedRealtime();
    private final int age;

    private Style style;
    private int wide, high, density, refresh, stack, rotation;
    private Chip chip;
    private Layer small, large;
    private Motion smallMove, largeMove;
    private Panel panel;
    private boolean pinned, leaving, dirty;
    private int builtSize;
    private boolean builtCapture, miniDirty;
    private long used;
    /** The page that was open last comes back with the panel. */
    private int page = Panel.SPEED;

    private Hud(String[] args) {
        demo = "demo".equals(args[0]);
        int number = Integer.parseInt(args[1]);
        pid = demo ? 0 : number;
        end = demo ? born + number * 1000L : Long.MAX_VALUE;
        title = Names.guess(args[4]);
        config = new Config(args[3]);
        sensors = new Sensors("", pid);
        age = demo ? 0 : stats.resume(new File(RUN, "trace"));
        controls = new Controls(args[2] + "/control.sh", handler, this, pid);
        note = new Note(handler);
        shade = new Shade(controls, config, handler, this);
        if (args[4].indexOf('.') > 0) readName(args[4]);
    }

    /** A new game shows its real name as soon as the app itself has been asked. */
    private void readName(final String id) {
        Thread reader = new Thread("name") {
            @Override public void run() {
                final String real = Names.read(id);
                if (real != null) handler.post(new Runnable() {
                    @Override public void run() {
                        title = real;
                    }
                });
            }
        };
        reader.setDaemon(true);
        reader.start();
    }

    public static void main(String[] args) {
        Thread.setDefaultUncaughtExceptionHandler(new Thread.UncaughtExceptionHandler() {
            @Override public void uncaughtException(Thread thread, Throwable error) {
                // Not an app: there is nobody to show a crash dialog for.
                Log.w(TAG, "Overlay stopped", error);
                System.exit(1);
            }
        });
        android.os.Process.setThreadPriority(android.os.Process.THREAD_PRIORITY_DISPLAY);
        Looper.prepareMainLooper();
        if (!fonts()) return;
        Hud hud = new Hud(args);
        hud.run();
        // Starting up leaves garbage behind. Hand it back once, then stay small.
        hud.handler.postDelayed(new Runnable() {
            @Override public void run() {
                System.gc();
                VMRuntime.getRuntime().trimHeap();
            }
        }, 3000);
        Looper.loop();
    }

    /** The zygote does this for apps. Without it any text aborts the process. */
    static boolean fonts() {
        try {
            Typeface.class.getDeclaredMethod("loadPreinstalledSystemFontMap").invoke(null);
            return true;
        } catch (ReflectiveOperationException error) {
            Log.w(TAG, "System fonts", error);
            return false;
        }
    }

    /** One tick: read, and draw only what changed. */
    @Override public void run() {
        if (leaving) return;
        long now = SystemClock.elapsedRealtime();
        if (now >= end || !demo && !playing()) {
            leave();
            return;
        }
        handler.postDelayed(this, config.rate);
        DisplayInfo info = displays.getDisplayInfo(Layer.DISPLAY);
        // Off, dozing or already gone: nothing to show and nothing to read.
        if (info == null || info.state != ON) return;
        refresh = Math.round(info.renderFrameRate);
        boolean turned = info.logicalWidth != wide || info.logicalHeight != high || info.logicalDensityDpi != density;
        wide = info.logicalWidth;
        high = info.logicalHeight;
        density = info.logicalDensityDpi;
        stack = info.layerStack;
        int revision = config.revision;
        boolean changed = settings();
        int weight = Math.max(1, config.rate / 1000);
        sensors.sample(large != null && page == Panel.DEVICE);
        stats.add(sensors.fps, sensors.goal, weight);
        power.add(sensors.amps, weight);
        sensors.minutes = power.minutes(sensors.charge, sensors.level);
        network(now);
        if (turned) note.close();
        if (!demo) {
            shade.follow(stack, wide, density / 160f, turned);
            rotation = info.rotation;
            grip.follow(config.grip, rotation);
        }
        if (!config.on && !demo) hide();
        else if (turned || changed || small == null || large == null && !chip.fits()) rebuild(turned);
        else if (large == null && chip.stale()) small.draw();
        if (large != null) {
            if (!pinned && SystemClock.uptimeMillis() - used > IDLE) shut();
            else if (page < Panel.TOOLS || revision != config.revision) paintPanel();
            else if (page == Panel.TOOLS) {
                String current = mode();
                if (!current.equals(panel.mode)) {
                    panel.mode = current;
                    large.draw();
                }
            }
        }
        String warning = config.warn && config.on && !demo ? alerts.next(sensors, sensors.minutes) : null;
        if (warning != null) say(alerts.heat ? Note.HEAT : Note.BATTERY, warning, alerts.serious ? Style.HOT : Style.WARM, 5000);
    }

    /** Whether the picture has to be drawn differently since the last look. */
    private boolean settings() {
        boolean changed = config.refresh() | dirty;
        dirty = false;
        if (changed) {
            sensors.shown = " " + String.join(" ", config.items) + " ";
            if (builtCapture != config.capture) note.close();
        }
        return changed;
    }

    /** "uid package pid name", published by the worker while it is in front. */
    private boolean playing() {
        List<String> lines = Config.lines(new File(RUN, "game"));
        if (lines.isEmpty()) return false;
        String[] part = lines.get(0).split(" ");
        if (part.length < 3 || !part[2].equals(Integer.toString(pid))) return false;
        if (ping == null) ping = new Ping("", Config.number(part[0], 0, Integer.MAX_VALUE, -1));
        return true;
    }

    private void network(long now) {
        if (ping == null || now < askNext) return;
        askNext = now + ASK;
        ping.sample();
        sensors.ping = ping.now;
        if (now < saveNext) return;
        // Read by the worker when the game ends, for the history of the match.
        if (saveNext > 0) Config.save(new File(RUN, "ping"), ping.summary() + "\n");
        saveNext = now + SAVE;
    }

    private void say(String icon, String text, int color, int millis) {
        note.show(new Style(config, density / 160f), stack, wide, high, icon, text, color, millis);
    }

    @Override public void again(int left) {
        say(Note.LOCK, "Panel terkunci · usap " + left + "x lagi untuk membuka", config.accent, 2300);
    }

    /** Switched off in the settings, while the panel lock still needs this process. */
    private void hide() {
        if (large != null) {
            largeMove.stop();
            large.close();
            large = null;
            pinned = false;
        }
        if (small == null) return;
        smallMove.stop();
        small.close();
        small = null;
    }

    private void leave() {
        leaving = true;
        handler.removeCallbacks(this);
        System.exit(0);
    }

    @Override public void changed() {
        // The buttons only save a setting: follow it now, not in a second.
        if (config.refresh()) dirty = true;
        if (dirty && small != null && (config.on || demo) && !leaving && settings()) rebuild(false);
        if (!demo && !leaving && wide > 0) {
            shade.follow(stack, wide, density / 160f, false);
            grip.follow(config.grip, rotation);
        }
        if (large != null) paintPanel();
    }

    // ---- small view

    private void rebuild(boolean turned) {
        // Editing several metrics should not recreate two surfaces per tap.
        // The small one is invisible until shut(); the panel can reuse its canvas.
        if (large != null && !turned && builtSize == config.size && builtCapture == config.capture) {
            miniDirty = true;
            return;
        }
        style = new Style(config, density / 160f);
        Layer before = small, panelBefore = large;
        if (before != null) smallMove.stop();
        if (panelBefore != null) largeMove.stop();
        large = null;
        makeSmall();
        small.place(restX(), restY(), panelBefore == null ? 1 : 0);
        if (panelBefore != null) open(true);
        // The old pictures go last, so nothing blinks.
        if (before != null) before.close();
        if (panelBefore != null) panelBefore.close();
    }

    private void makeSmall() {
        builtSize = config.size;
        builtCapture = config.capture;
        miniDirty = false;
        chip = new Chip(style, sensors, config.view, config.side);
        small = new Layer("RS4 HUD", stack, chip.width(), chip.height(), config.capture, Layer.TAKE, new Layer.Client() {
            private float downX, downY, fromX, fromY, lastX, speed;
            private long lastTime;
            private boolean drags, held;

            @Override public void paint(Canvas canvas) {
                chip.paint(canvas);
            }

            @Override public void touch(int action, float x, float y, float rawX, float rawY, long now) {
                if (action == MotionEvent.ACTION_DOWN) {
                    smallMove.stop();
                    held = true;
                    drags = false;
                    downX = lastX = rawX;
                    downY = rawY;
                    fromX = small.x;
                    fromY = small.y;
                    speed = 0;
                    lastTime = now;
                } else if (!held) {
                    return;
                } else if (action == MotionEvent.ACTION_MOVE) {
                    float slop = 8 * density / 160f;
                    if (!drags && Math.abs(rawX - downX) < slop && Math.abs(rawY - downY) < slop) return;
                    drags = true;
                    if (now > lastTime) {
                        speed = speed * .4f + (rawX - lastX) * 1000 / (now - lastTime) * .6f;
                        lastX = rawX;
                        lastTime = now;
                    }
                    small.place(fromX + rawX - downX, Math.max(0, Math.min(high - small.height, fromY + rawY - downY)), 1);
                } else if (action == MotionEvent.ACTION_UP || action == MotionEvent.ACTION_CANCEL) {
                    held = false;
                    if (drags) settle(now - lastTime > 80 ? 0 : speed);
                    else if (action == MotionEvent.ACTION_UP) open(false);
                }
            }
        });
        smallMove = new Motion(small);
        chip.stale();
        small.draw();
    }

    private float gap() {
        return config.view == Config.EDGE ? 0 : 8 * density / 160f;
    }

    private float restX() {
        return config.side == Config.LEFT ? gap() : wide - small.width - gap();
    }

    private float restY() {
        return (high - small.height) * (wide > high ? config.wide : config.upright) / 1000f;
    }

    /**
     * Let go. A pill pushed or flung at its edge folds into the tab, a tab that
     * is pulled inwards unfolds. A pill flung away flies to the other side.
     */
    private void settle(float speed) {
        float dp = density / 160f;
        boolean fast = Math.abs(speed) > 700 * dp;
        int view = config.view, side = small.x + small.width / 2f < wide / 2f ? Config.LEFT : Config.RIGHT;
        boolean outward = (speed < 0) == (side == Config.LEFT);
        float gap = side == Config.LEFT ? small.x : wide - small.x - small.width;
        if (view == Config.EDGE) {
            if (gap > 22 * dp || fast && !outward) view = Config.MINI;
        } else if (gap < -12 * dp || fast && outward && side == config.side) {
            view = Config.EDGE;
        } else if (fast && !outward) {
            side = side == Config.LEFT ? Config.RIGHT : Config.LEFT;
        }
        int place = Math.round(1000 * small.y / Math.max(1, high - small.height));
        if (wide > high) config.wide = place; else config.upright = place;
        reshape(view, side);
        config.savePlace();
    }

    /** Swap the picture if needed, then glide to the resting place. */
    private void reshape(int view, int side) {
        if (view != config.view || side != config.side) {
            final Layer old = small;
            final Motion oldMove = smallMove;
            float edge = old.x, top = old.y, middle = old.y + old.height / 2f;
            config.view = view;
            config.side = side;
            makeSmall();
            small.place(side == Config.LEFT ? edge : edge + old.width - small.width, middle - small.height / 2f, 0);
            oldMove.go(edge, top, 0, 120, new Runnable() {
                @Override public void run() {
                    old.close();
                }
            });
        }
        smallMove.go(restX(), restY(), 1, 260, null);
    }

    // ---- full view

    /** again: only the picture is new, so it takes the place of the old one at once. */
    private void open(boolean again) {
        if (large != null || leaving) return;
        float dp = density / 160f, room = 10 * dp;
        final Style fitted = new Style(config, dp);
        float most = Math.min((wide - 2 * room) / Panel.WIDE, (high - 2 * room) / Panel.HIGH);
        final Style used = fitted.unit <= most ? fitted : new Style(config, dp * most / fitted.unit);
        if (page == Panel.DEVICE) sensors.sample(true);
        if (!again) {
            controls.note = "";
            controls.failed = false;
            if (page == Panel.TOOLS) controls.read();
        }
        panel = new Panel(used, sensors, stats, controls, title, config.side);
        final int across = (int) used.px(Panel.WIDE), down = (int) used.px(Panel.HIGH);
        large = new Layer("RS4 HUD panel", stack, across, down, config.capture, Layer.WATCH, new Layer.Client() {
            private String held;
            private float downX, downY;

            @Override public void paint(Canvas canvas) {
                panel.paint(canvas);
            }

            @Override public void touch(int action, float x, float y, float rawX, float rawY, long time) {
                Hud.this.used = SystemClock.uptimeMillis();
                if (action == MotionEvent.ACTION_OUTSIDE) {
                    if (!pinned) shut();
                } else if (action == MotionEvent.ACTION_DOWN) {
                    held = panel.hit(x, y);
                    downX = x;
                    downY = y;
                } else if (action == MotionEvent.ACTION_UP) {
                    String over = panel.hit(x, y);
                    // A swipe across the card turns the page, wherever it began.
                    if (Math.abs(x - downX) > across * .16f && Math.abs(x - downX) > 2 * Math.abs(y - downY)) turn(page + (x < downX ? 1 : -1));
                    else if (over != null && over.equals(held)) act(over);
                    held = null;
                }
            }
        });
        largeMove = new Motion(large);
        Hud.this.used = SystemClock.uptimeMillis();
        paintPanel();
        float x = config.side == Config.LEFT ? room : wide - across - room;
        float y = Math.max(room, Math.min(high - down - room, small.y + small.height / 2f - down / 2f));
        if (again) {
            large.place(x, y, 1);
            small.place(small.x, small.y, 0);
            return;
        }
        large.place(x + (config.side == Config.LEFT ? -26 : 26) * dp, y, 0);
        largeMove.go(x, y, 1, 220, null);
        smallMove.go(small.x, small.y, 0, 120, null);
    }

    private void turn(int next) {
        if (next < 0 || next >= Panel.PAGES || next == page) return;
        page = next;
        controls.note = "";
        controls.failed = false;
        if (page == Panel.DEVICE) sensors.sample(true);
        else if (page == Panel.TOOLS) controls.read();
        paintPanel();
    }

    /** The worker writes down what XArena is set to as soon as it changes. */
    private String mode() {
        if (demo) return "Performa";
        List<String> lines = Config.lines(new File(RUN, "last_mode"));
        String mode = lines.isEmpty() ? "" : lines.get(0);
        return mode.startsWith("tidak") ? "XArena mati" : mode;
    }

    private void paintPanel() {
        panel.page = page;
        panel.pinned = pinned;
        if (page == Panel.SPEED || page == Panel.TOOLS) panel.mode = mode();
        panel.refresh = refresh;
        panel.seconds = age + (int) ((SystemClock.elapsedRealtime() - born) / 1000);
        large.draw();
    }

    private void shut() {
        if (large == null) return;
        final Layer old = large;
        large = null;
        pinned = false;
        float dp = density / 160f;
        largeMove.go(old.x + (config.side == Config.LEFT ? -26 : 26) * dp, old.y, 0, 150, new Runnable() {
            @Override public void run() {
                old.close();
            }
        });
        if (miniDirty || !chip.fits()) {
            smallMove.stop();
            small.close();
            makeSmall();
            small.place(restX(), restY(), 0);
        } else {
            chip.stale();
            small.draw();
        }
        smallMove.go(restX(), restY(), 1, 200, null);
    }

    private void act(String action) {
        if ("close".equals(action)) {
            shut();
        } else if ("edge".equals(action) || "mini".equals(action)) {
            int view = "edge".equals(action) ? Config.EDGE : Config.MINI;
            if (config.view != view) {
                config.view = view;
                miniDirty = true;
                config.savePlace();
            }
            shut();
        } else if ("pin".equals(action)) {
            pinned = !pinned;
            paintPanel();
        } else {
            int cut = action.indexOf(' ');
            String name = action.substring(0, cut), value = action.substring(cut + 1);
            if ("page".equals(name)) turn(Integer.parseInt(value));
            else if ("metric".equals(name)) {
                String next = config.toggled(value);
                if (next != null) controls.press("items", next);
            } else controls.press(name, value);
        }
    }
}
