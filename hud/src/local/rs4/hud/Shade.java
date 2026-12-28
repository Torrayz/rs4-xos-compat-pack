package local.rs4.hud;

import android.os.SystemClock;

/**
 * The lock of the notification panel. Android itself keeps the panel shut; this
 * only watches a strip along the top edge and opens it after a few swipes. The
 * game receives every one of those touches as well.
 */
final class Shade implements Layer.Client {
    interface Listener {
        /** Swiped, but more are needed before the panel opens. */
        void again(int left);
    }

    /** Height of the strip and length of a swipe, in dp. */
    private static final int EDGE = 30, FAR = 44;
    private static final boolean ABLE = Layer.canSpy();
    private final Controls controls;
    private final Config config;
    private final Listener listener;
    private Swipes swipes;
    private Layer strip;
    private int wide;
    private boolean locked, asking, open;
    private long retry;

    Shade(Controls controls, Config config, Listener listener) {
        this.controls = controls;
        this.config = config;
        this.listener = listener;
    }

    /** Once per tick. fresh: the screen was turned or resized. */
    void follow(int stack, int wide, float dp, boolean fresh) {
        if (!config.lock || !ABLE) {
            if (strip != null) strip.close();
            strip = null;
            if (locked) controls.call(null, "shade", "off");
            locked = false;
            return;
        }
        if (strip == null || fresh) {
            if (strip != null) strip.close();
            this.wide = wide;
            swipes = new Swipes(FAR * dp);
            strip = new Layer("RS4 HUD edge", stack, wide, Math.round(EDGE * dp), true, Layer.SPY, this);
        }
        // Lock only while someone counts: without touches there is no way back in.
        if (locked || asking || !strip.listening() || SystemClock.elapsedRealtime() < retry) return;
        asking = true;
        controls.call(new Controls.Answer() {
            @Override public void come(String text, boolean good) {
                asking = false;
                locked = good;
                retry = SystemClock.elapsedRealtime() + 5000;
            }
        }, "shade", "on");
    }

    @Override public void paint(android.graphics.Canvas canvas) {
    }

    @Override public void touch(int action, float x, float y, float rawX, float rawY) {
        if (!locked || open) return;
        int count = swipes.touch(action, rawX, rawY, SystemClock.uptimeMillis());
        if (count == 0) return;
        if (count < config.swipes) {
            listener.again(config.swipes - count);
            return;
        }
        String side = swipes.x < wide / 2f ? "left" : "right";
        swipes.reset();
        open = true;
        // The script stays until the panel is closed again, then it has locked it.
        controls.call(new Controls.Answer() {
            @Override public void come(String text, boolean good) {
                open = false;
            }
        }, "shade", "open", side);
    }
}
