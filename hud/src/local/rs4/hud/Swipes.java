package local.rs4.hud;

import android.view.MotionEvent;

/**
 * Counts swipes down from the top edge that follow each other quickly. One is
 * an accident, a few in a row are meant. No screen needed, so it can be tested.
 */
final class Swipes {
    /** Longest swipe, and longest pause between two of them, in milliseconds. */
    static final int SLOW = 900, PAUSE = 2500;
    private final float far;
    private float downX, downY;
    private long downAt, lastAt = -PAUSE - 1;
    private boolean held;
    private int count;
    /** Where the last one began. */
    float x;

    /** far: how many pixels down make it a swipe. */
    Swipes(float far) {
        this.far = far;
    }

    /** How many in a row this movement completes, or 0 while it does not. */
    int touch(int action, float x, float y, long now) {
        if (action == MotionEvent.ACTION_DOWN) {
            downX = x;
            downY = y;
            downAt = now;
            held = true;
            return 0;
        }
        boolean last = action == MotionEvent.ACTION_UP;
        if (!held || !last && action != MotionEvent.ACTION_MOVE) {
            // A second finger or a gesture of the system: not a plain swipe.
            if (action == MotionEvent.ACTION_CANCEL || action == MotionEvent.ACTION_POINTER_DOWN) held = false;
            return 0;
        }
        if (last) held = false;
        if (now - downAt > SLOW || y - downY < far || y - downY < Math.abs(x - downX) * 1.2f) return 0;
        held = false;
        count = now - lastAt > PAUSE ? 1 : count + 1;
        lastAt = now;
        this.x = downX;
        return count;
    }

    void reset() {
        count = 0;
        held = false;
        lastAt = -PAUSE - 1;
    }
}
