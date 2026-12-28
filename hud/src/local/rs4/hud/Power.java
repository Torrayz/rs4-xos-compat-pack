package local.rs4.hud;

/** How long the battery lasts when the game goes on like this. */
final class Power {
    /** Seconds before the first answer, and how far back the average reaches. */
    private static final int FIRST = 45, REACH = 180;
    /** Current that counts as use, in microampere: with bypass it is about zero. */
    private static final int LEAST = 50000;
    private float drain;
    private int seconds;

    /** amps: microampere at the battery, negative while it is being used up. */
    void add(long amps, int weight) {
        if (amps == Sensors.Node.MISSING || amps > -LEAST) {
            seconds = 0;
            return;
        }
        seconds += weight;
        if (seconds == weight) drain = -amps;
        else drain += (-amps - drain) * Math.min(1, weight / (float) Math.min(seconds, REACH));
    }

    /** charge: what is left in microampere-hours. The last two percent are not for playing. */
    int minutes(long charge, int level) {
        if (seconds < FIRST || charge <= 0 || level <= 0) return Sensors.NONE;
        return (int) (charge * (double) Math.max(0, level - 2) / level / drain * 60);
    }

    /** Rounded the way a person would say it. */
    static String say(int minutes) {
        if (minutes == Sensors.NONE) return "";
        if (minutes < 5) return "<5 m";
        if (minutes < 60) return minutes / 5 * 5 + " m";
        int all = minutes / 10 * 10;
        return all / 60 + " j" + (all % 60 == 0 || all >= 600 ? "" : " " + all % 60 + " m");
    }
}
