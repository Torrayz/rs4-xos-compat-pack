package local.rs4.hud;

import android.os.SystemClock;
import android.view.Choreographer;

/** Moves a layer in step with the display, then stops asking for frames. */
final class Motion implements Choreographer.FrameCallback {
    private final Layer layer;
    private float fromX, fromY, fromAlpha, toX, toY, toAlpha;
    private long began;
    private int time;
    private boolean running;
    private Runnable then;

    Motion(Layer layer) {
        this.layer = layer;
    }

    void go(float x, float y, float alpha, int millis, Runnable then) {
        fromX = layer.x;
        fromY = layer.y;
        fromAlpha = layer.alpha;
        toX = x;
        toY = y;
        toAlpha = alpha;
        time = millis;
        this.then = then;
        began = SystemClock.uptimeMillis();
        if (!running) {
            running = true;
            Choreographer.getInstance().postFrameCallback(this);
        }
    }

    void stop() {
        if (running) Choreographer.getInstance().removeFrameCallback(this);
        running = false;
        then = null;
    }

    boolean running() {
        return running;
    }

    @Override public void doFrame(long nanos) {
        if (!running) return;
        float part = Math.min(1, (SystemClock.uptimeMillis() - began) / (float) time);
        // Fast start, soft landing.
        float left = 1 - part, eased = 1 - left * left * left;
        layer.place(fromX + (toX - fromX) * eased, fromY + (toY - fromY) * eased, fromAlpha + (toAlpha - fromAlpha) * eased);
        if (part < 1) {
            Choreographer.getInstance().postFrameCallback(this);
            return;
        }
        running = false;
        Runnable next = then;
        then = null;
        if (next != null) next.run();
    }
}
