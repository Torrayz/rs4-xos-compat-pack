package local.rs4.hud;

import java.io.File;
import java.util.List;

/** FPS of this session, and the last minute for the graph. */
final class Stats {
    static final int POINTS = 60;
    final int[] recent = new int[POINTS];
    int filled;
    private long sum, count, steady;
    private int next;

    void add(int fps, int goal, int weight) {
        // A still picture has no speed. It would only spoil the average.
        if (fps <= 0) return;
        for (int i = 0; i < weight; i++) {
            recent[next] = fps;
            next = (next + 1) % POINTS;
            filled = Math.min(POINTS, filled + 1);
        }
        sum += (long) fps * weight;
        count += weight;
        if (goal > 0 && fps * 10 >= goal * 9) steady += weight;
    }

    /** Oldest first. */
    int point(int index) {
        return recent[(next - filled + index + POINTS * 2) % POINTS];
    }

    int average() {
        return count == 0 ? Sensors.NONE : (int) ((sum + count / 2) / count);
    }

    int lowest() {
        int low = Sensors.NONE;
        for (int i = 0; i < filled; i++) if (low == Sensors.NONE || point(i) < low) low = point(i);
        return low;
    }

    int steady() {
        return count == 0 ? Sensors.NONE : (int) (100 * steady / count);
    }

    /**
     * The worker keeps one line per five seconds of the running session. After
     * a short break the overlay starts again and continues from there.
     * Returns the age of the session in seconds.
     */
    int resume(File trace) {
        List<String> lines = Config.lines(trace);
        int age = 0;
        for (String line : lines) {
            String[] part = line.split(" ");
            if (part.length < 4) continue;
            int fps = Config.number(part[1], 0, 999, -1), goal = Config.number(part[2], 0, 999, 0);
            if (fps < 0) continue;
            add(fps, goal, 5);
            age = Config.number(part[0], 0, 1000000, age);
        }
        return age;
    }
}
