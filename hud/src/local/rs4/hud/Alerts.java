package local.rs4.hud;

/** The few things worth interrupting a game for, each said once. */
final class Alerts {
    private static final int[] LOW = {15, 10, 5};
    private static final int[] WARM = {44, 47};
    private static final String[] ADVICE = {"mulai panas, turunkan kecerahan", "terlalu panas, istirahat dulu"};
    private int low, warm;
    private boolean plugged;
    /** What the last message was about, for its icon and colour. */
    boolean heat, serious;

    /** A sentence, or null when there is nothing new. */
    String next(Sensors now, int minutes) {
        boolean charging = now.watts > 0;
        if (now.level != Sensors.NONE) {
            // Ready to warn again only after a real recharge.
            while (low > 0 && now.level > LOW[low - 1] + 3) low--;
            int deep = low;
            while (deep < LOW.length && now.level <= LOW[deep]) deep++;
            if (deep > low) {
                low = deep;
                if (!charging) {
                    heat = false;
                    serious = deep > 1;
                    String left = Power.say(minutes);
                    return "Baterai " + now.level + "%" + (left.isEmpty() ? "" : " · cukup sekitar " + left);
                }
            }
        }
        if (now.battery != Sensors.NONE) {
            while (warm > 0 && now.battery < WARM[warm - 1] - 3) warm--;
            int deep = warm;
            while (deep < WARM.length && now.battery >= WARM[deep]) deep++;
            if (deep > warm) {
                warm = deep;
                heat = true;
                serious = deep > 1;
                return "Baterai " + now.battery + "° · " + ADVICE[deep - 1];
            }
            // Charging at full speed in a game is what heats a battery most.
            if (!charging) plugged = false;
            else if (!plugged && now.watts >= 3 && now.battery >= 41) {
                plugged = true;
                heat = true;
                serious = false;
                return "Dicas sambil main · nyalakan Bypass supaya adem";
            }
        }
        return null;
    }
}
