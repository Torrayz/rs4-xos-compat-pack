package local.rs4.hud;

import android.system.Os;
import android.system.OsConstants;
import android.util.SparseBooleanArray;
import java.io.File;
import java.io.FileDescriptor;

/**
 * Counters the kernel already keeps. Files stay open and are read again from
 * the start, into the same buffers, so a sample costs a few system calls and
 * no garbage. Nothing here touches the game process.
 */
final class Sensors {
    static final int CORES = 8;
    /** Shown while a value cannot be read. */
    static final int NONE = Integer.MIN_VALUE;

    int fps = NONE, goal;
    final int[] load = new int[CORES + 1];
    int littleMhz, bigMhz;
    int gpu = NONE, gpuMhz;
    int chip = NONE, board = NONE, battery = NONE;
    int level = NONE;
    float watts = Float.NaN;
    int ramFree, ramTotal;
    /** At the battery in microampere and microampere-hours. */
    long amps = Node.MISSING, charge;
    /** Filled in by Hud: milliseconds to the server, minutes until the battery is empty. */
    int ping = NONE, minutes = NONE;
    /** What the small view shows. Anything else is read only for the page about the device. */
    String shown = " cpu gpu chip board ram ";

    private final String root;
    private final int pid;
    private final long[] lastTotal = new long[CORES + 1], lastIdle = new long[CORES + 1];
    private final SparseBooleanArray threads = new SparseBooleanArray();
    private final Node status, stat, little, big, busy, clock, soc, skin, temp, capacity, current, voltage, counter, memory;

    /** root is empty on the phone and a fixture folder in the tests. */
    Sensors(String root, int pid) {
        this.root = root;
        this.pid = pid;
        String bat = root + "/sys/class/power_supply/battery/";
        String cpu = root + "/sys/devices/system/cpu/cpufreq/policy";
        status = new Node(root + "/sys/kernel/fpsgo/fstb/fpsgo_status", 4096);
        stat = new Node(root + "/proc/stat", 2048);
        little = new Node(cpu + "0/scaling_cur_freq", 32);
        big = new Node(cpu + "6/scaling_cur_freq", 32);
        busy = new Node(root + "/sys/kernel/ged/hal/gpu_utilization", 64);
        clock = new Node(root + "/sys/kernel/ged/hal/current_freqency", 64);
        soc = new Node(zone("soc_max"), 32);
        skin = new Node(zone("ap_ntc"), 32);
        temp = new Node(bat + "temp", 32);
        capacity = new Node(bat + "capacity", 32);
        current = new Node(bat + "current_now", 32);
        voltage = new Node(bat + "voltage_now", 32);
        counter = new Node(bat + "charge_counter", 32);
        memory = new Node(root + "/proc/meminfo", 256);
        load[0] = NONE;
    }

    private String zone(String type) {
        File[] all = new File(root + "/sys/class/thermal").listFiles();
        if (all != null) for (File zone : all) {
            if (!zone.getName().startsWith("thermal_zone")) continue;
            Node name = new Node(zone + "/type", 64);
            boolean found = name.read() && type.equals(name.word());
            name.close();
            if (found) return zone + "/temp";
        }
        return root + "/none";
    }

    /** all: also what only the full panel shows. */
    void sample(boolean all) {
        readFps();
        if (all || needs("cpu")) readCpu();
        if (all || needs("gpu")) gpu = busy.read() ? percent(busy.number()) : NONE;
        if (all || needs("chip")) chip = degrees(soc, 1000);
        if (all || needs("board")) board = degrees(skin, 1000);
        if (all || needs("ram")) readMemory();
        // These also feed the warnings and the time that is left.
        battery = degrees(temp, 10);
        level = capacity.read() ? percent(capacity.number()) : NONE;
        amps = current.read() ? current.number() : Node.MISSING;
        charge = counter.read() ? Math.max(0, counter.number()) : 0;
        long volts = voltage.read() ? voltage.number() : Node.MISSING;
        // Microampere and microvolt at the battery, positive while charging.
        watts = amps == Node.MISSING || volts <= 0 ? Float.NaN : (float) (amps * (double) volts / 1e12);
        if (!all) return;
        gpuMhz = 0;
        if (clock.read()) {
            clock.number();
            gpuMhz = whole(clock.number(), 1000);
        }
        littleMhz = little.read() ? whole(little.number(), 1000) : 0;
        bigMhz = big.read() ? whole(big.number(), 1000) : 0;
    }

    private boolean needs(String item) {
        return shown.contains(" " + item + " ");
    }

    private static int percent(long value) {
        return value == Node.MISSING ? NONE : (int) Math.max(0, Math.min(100, value));
    }

    private static int whole(long value, int unit) {
        return value == Node.MISSING ? 0 : (int) (value / unit);
    }

    /** Absent sensors report values far below zero on this phone. */
    private static int degrees(Node node, int unit) {
        long value = node.read() ? node.number() : Node.MISSING;
        return value == Node.MISSING || value < -40L * unit || value > 200L * unit ? NONE : Math.round((float) value / unit);
    }

    /**
     * FPSGO's own table: tid, buffer, name, current and target FPS, three
     * margins, SBE state, HWUI... One row per surface being drawn. Take the
     * fastest surface of the game that is not an Android view.
     */
    private void readFps() {
        fps = NONE;
        goal = 0;
        if (!status.read()) return;
        long best = -1;
        while (status.line()) {
            long tid = status.number();
            if (tid <= 0) continue;
            status.column();
            status.column();
            long now = status.number(), want = status.number();
            if (now < 0 || want == Node.MISSING) continue;
            for (int skip = 0; skip < 4; skip++) status.column();
            boolean view = status.number() == 1;
            if (pid > 0 && !owns((int) tid)) continue;
            long score = now + (view ? 0 : 1000);
            if (score <= best) continue;
            best = score;
            fps = (int) Math.min(now, 999);
            goal = (int) Math.max(0, Math.min(want, 999));
        }
    }

    private boolean owns(int tid) {
        int known = threads.indexOfKey(tid);
        if (known >= 0) return threads.valueAt(known);
        if (threads.size() > 200) threads.clear();
        boolean mine = new File(root + "/proc/" + pid + "/task/" + tid).exists();
        threads.put(tid, mine);
        return mine;
    }

    private void readCpu() {
        if (!stat.read()) return;
        for (int i = 0; i <= CORES; i++) {
            if (i > 0 && !stat.line()) return;
            stat.column();
            long total = 0, idle = 0;
            for (int field = 0; field < 8; field++) {
                long value = stat.number();
                if (value == Node.MISSING) return;
                total += value;
                if (field == 3 || field == 4) idle += value;
            }
            long span = total - lastTotal[i];
            if (lastTotal[i] > 0 && span > 0) load[i] = percent(100 - 100 * (idle - lastIdle[i]) / span);
            lastTotal[i] = total;
            lastIdle[i] = idle;
        }
    }

    private void readMemory() {
        if (!memory.read()) return;
        do {
            String name = memory.word();
            if ("MemTotal:".equals(name)) ramTotal = whole(memory.number(), 1024);
            else if ("MemAvailable:".equals(name)) {
                ramFree = whole(memory.number(), 1024);
                return;
            }
        } while (memory.line());
    }

    /** One small file and a cursor. Columns are separated by blanks or tabs. */
    static final class Node {
        static final long MISSING = Long.MIN_VALUE;
        private static final int CLOEXEC = 0x80000;
        private final String path;
        private final byte[] data;
        private FileDescriptor file;
        private int size, at;

        Node(String path, int room) {
            this.path = path;
            data = new byte[room];
        }

        boolean read() {
            at = size = 0;
            // Reopen once: a node can be replaced when its driver restarts.
            for (int attempt = 0; attempt < 2; attempt++) {
                try {
                    if (file == null) file = Os.open(path, OsConstants.O_RDONLY | CLOEXEC, 0);
                    size = Math.max(0, Os.pread(file, data, 0, data.length, 0));
                    return size > 0;
                } catch (Exception error) {
                    close();
                }
            }
            return false;
        }

        void close() {
            if (file != null) try {
                Os.close(file);
            } catch (Exception ignored) {
            }
            file = null;
        }

        /** Go to the next line. False at the end of the data. */
        boolean line() {
            while (at < size && data[at] != '\n') at++;
            at++;
            return at < size;
        }

        private boolean seek() {
            while (at < size && (data[at] == ' ' || data[at] == '\t')) at++;
            return at < size && data[at] != '\n';
        }

        /** Skip one tab-separated column, which may contain blanks. */
        void column() {
            if (!seek()) return;
            boolean tabs = false;
            for (int i = at; i < size && data[i] != '\n'; i++) if (data[i] == '\t') {
                tabs = true;
                break;
            }
            while (at < size && data[at] != '\n' && data[at] != '\t' && (tabs || data[at] != ' ')) at++;
        }

        String word() {
            if (!seek()) return "";
            int from = at;
            while (at < size && data[at] > ' ') at++;
            return new String(data, from, at - from);
        }

        long number() {
            if (!seek()) return MISSING;
            boolean minus = data[at] == '-';
            if (minus) at++;
            long value = 0;
            int from = at;
            while (at < size && data[at] >= '0' && data[at] <= '9') value = value * 10 + data[at++] - '0';
            if (at == from) {
                column();
                return MISSING;
            }
            return minus ? -value : value;
        }
    }
}
