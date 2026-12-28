package local.rs4.widget;

import java.util.Arrays;

/** Everything one picture shows. Numbers that are not known are NONE. */
final class Now {
    static final int NONE = Integer.MIN_VALUE;

    /** What the phone tells every app. */
    int level = NONE, heat = NONE, minutes = NONE, ramFree = NONE;
    float watts = Float.NaN;
    boolean plugged, full, charging;

    /** The time of this reading. */
    String clock = "";

    /** What only the module can read. drain: of the last match, in mA. capacity: of a full battery, in mAh. */
    int chip = NONE, play = NONE, drain, capacity;
    boolean alive;
    boolean[] on = new boolean[4];
    String game = "";
    int fps = NONE, goal, mins;
    int[] trace = {};

    /** The time of day when it will be full. */
    String until = "";

    /** An answer of the module, shown for a moment. bad: it is about something that failed. */
    String say = "";
    boolean bad;

    /** Everything that can be seen, to tell whether a new picture is needed. */
    @Override public String toString() {
        return (alive ? "" : clock) + " " + level + " " + heat + " " + Painter.say(minutes) + " " + ramFree * 10 / 1024 + " " + Math.round(watts * 10) + " " + plugged + full + charging + " " + chip
                + " " + Painter.say(play) + " " + alive + Arrays.toString(on) + " " + game + " " + fps + " " + mins + " " + Arrays.hashCode(trace) + " " + until + " " + say + bad;
    }
}
