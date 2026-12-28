package local.rs4.hud;

import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;

/**
 * The touch chip ignores a palm along two of the four edges. It has to be told
 * how the screen is turned, and this XOS never does: in landscape it keeps
 * guarding the pair for upright use. The driver takes the rotation of Android.
 */
final class Grip {
    private static final File NODE = new File(System.getProperty("rs4.grip", "/proc/tp_rotate"));
    /** Tells the worker that there is something to undo if this process is killed. */
    private final File mark;
    /** Upright, or lying on either side, as in Surface.ROTATION_*. */
    private static final int UP = 0, LEFT = 1, RIGHT = 3;
    private int told = UP;

    Grip(String run) {
        mark = new File(run, "grip");
    }

    /** Only one of the two panels of this phone has such a chip. */
    static boolean able() {
        return NODE.canWrite();
    }

    void follow(boolean on, int rotation) {
        int want = on && (rotation == LEFT || rotation == RIGHT) ? rotation : UP;
        if (want == told) return;
        if (want != UP) Config.save(mark, "1\n");
        try (FileOutputStream out = new FileOutputStream(NODE)) {
            out.write(new byte[]{(byte) ('0' + want), '\n'});
        } catch (IOException error) {
            // Asleep or gone. Tried again at the next tick.
            return;
        }
        told = want;
        if (want == UP) mark.delete();
    }
}
