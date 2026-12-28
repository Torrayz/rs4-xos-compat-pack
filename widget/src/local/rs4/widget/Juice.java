package local.rs4.widget;

/**
 * How long the battery lasts. Two averages of what the phone uses per hour, sleep
 * included: one over about a day and a half, one over the last hour and a half.
 * The truth is somewhere in between, so take the middle.
 */
final class Juice {
    private static final long LEAST = 3 * 60000L;
    private static final double DAYS = 36, RECENT = 1.5;

    /** mAh per hour. Zero until something is known. */
    float usual, recent;
    /** The last reading on battery: wall clock and mAh. Zero after charging. */
    long when;
    float charge;

    /** now: milliseconds. charge: what is left, in mAh. True when there is something new to remember. */
    boolean add(long now, float left, boolean plugged, float drain) {
        if (plugged) {
            boolean had = when != 0;
            when = 0;
            return had;
        }
        if (usual <= 0) usual = 230;
        // A first guess from the current of this moment, with the screen on.
        if (recent <= 0) recent = Math.max(80, Math.min(700, drain));
        if (when == 0 || now < when || left > charge + 1) {
            when = now;
            charge = left;
            return true;
        }
        if (now - when < LEAST) return false;
        double hours = (now - when) / 3600000.0, rate = Math.max(8, Math.min(2500, (charge - left) / hours));
        usual += (rate - usual) * (1 - Math.exp(-hours / DAYS));
        recent += (rate - recent) * (1 - Math.exp(-hours / RECENT));
        when = now;
        charge = left;
        return true;
    }

    /** The last two percent do not count: the phone goes off around there. */
    int minutes(float left, int level) {
        if (left <= 0 || level <= 0 || usual <= 0) return Now.NONE;
        return minutes(left, level, (usual + recent) / 2);
    }

    static int minutes(float left, int level, float rate) {
        return rate <= 0 || level <= 0 ? Now.NONE : (int) (left * Math.max(0, level - 2) / level / rate * 60);
    }
}
