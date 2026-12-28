package local.rs4.hud;

import android.os.Handler;
import android.os.SystemClock;
import android.util.Log;
import android.view.MotionEvent;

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
    /** Between the finger leaving the screen and the panel opening, in ms. */
    private static final int SETTLE = 120;
    private static final boolean ABLE = Layer.canSpy();
    private final Controls controls;
    private final Config config;
    private final Handler handler;
    private final Listener listener;
    private Swipes swipes;
    private Layer strip;
    private int wide;
    private boolean locked, asking, open;
    private long retry;
    /** The side of the last swipe, while its finger is still down. */
    private String side;

    Shade(Controls controls, Config config, Handler handler, Listener listener) {
        this.controls = controls;
        this.config = config;
        this.handler = handler;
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

    @Override public void touch(int action, float x, float y, float rawX, float rawY, long time) {
        if (!locked || open) return;
        int count = swipes.touch(action, rawX, rawY, time);
        if (count >= config.swipes) side = swipes.x < wide / 2f ? "left" : "right";
        else if (count > 0) listener.again(config.swipes - count);
        // The system follows the same finger. A panel that opens underneath it is
        // taken for the end of that swipe and closed again: wait until it is gone.
        if (side == null || action != MotionEvent.ACTION_UP && action != MotionEvent.ACTION_CANCEL) return;
        final String where = side;
        side = null;
        swipes.reset();
        open = true;
        handler.postDelayed(new Runnable() {
            @Override public void run() {
                open(where);
            }
        }, SETTLE);
    }

    private void open(String where) {
        Log.i("RS4Hud", "Notification panel opened from the " + where);
        // The script stays until the panel is closed again, then it has locked it.
        controls.call(new Controls.Answer() {
            @Override public void come(String text, boolean good) {
                open = false;
            }
        }, "shade", "open", where);
    }
}
