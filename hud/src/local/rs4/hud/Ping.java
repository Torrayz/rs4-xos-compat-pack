package local.rs4.hud;

import android.system.Os;
import java.io.File;
import java.io.FileDescriptor;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;

/**
 * The distance to the game's server, as the kernel already measures it for the
 * TCP connections the game keeps open. Nothing is sent over the network. Games
 * use UDP for the fight itself, usually to the same place, so this is a close
 * estimate and not the number that the game shows.
 */
final class Ping {
    private static final int NETLINK = 16, DGRAM = 2, SOCK_DIAG = 4;
    private static final int INET = 2, INET6 = 10, TCP = 6, ESTABLISHED = 1;
    private static final int BY_FAMILY = 20, REQUEST_DUMP = 0x301, ERROR = 2, DONE = 3;
    private static final int NONBLOCK = 0x800, CLOEXEC = 0x80000;
    /** Header, inet_diag_msg, and the places in tcp_info that matter here. */
    private static final int HEAD = 16, MESSAGE = 72, INFO = 2, LAST_ACK = 56, RTT = 68;
    /** A connection that was silent for longer says nothing about now, in ms. */
    private static final int STALE = 45000;

    /** The last answer in milliseconds, or NONE. */
    int now = Sensors.NONE;
    /** The phone is on mobile data and not on Wi-Fi. */
    boolean mobile;

    private final int uid;
    private final String root;
    private final byte[] data = new byte[32768];
    private final int[] seen = new int[101];
    private int count;
    private long bestScore;
    private int best;

    Ping(String root, int uid) {
        this.root = root;
        this.uid = uid;
    }

    void sample() {
        mobile = !"up".equals(word(root + "/sys/class/net/wlan0/operstate"));
        start();
        FileDescriptor socket = null;
        try {
            socket = Os.socket(NETLINK, DGRAM | NONBLOCK | CLOEXEC, SOCK_DIAG);
            ask(socket, INET);
            ask(socket, INET6);
        } catch (Exception ignored) {
        } finally {
            if (socket != null) try {
                Os.close(socket);
            } catch (Exception ignored) {
            }
        }
        now = end();
        if (now != Sensors.NONE) count(now);
    }

    void start() {
        bestScore = Long.MAX_VALUE;
        best = Sensors.NONE;
    }

    int end() {
        return best;
    }

    /** Steps of 10 ms are plenty for a summary of the whole session. */
    void count(int millis) {
        seen[Math.min(100, millis / 10)]++;
        count++;
    }

    private static String word(String path) {
        java.util.List<String> lines = Config.lines(new File(path));
        return lines.isEmpty() ? "" : lines.get(0).trim();
    }

    private void ask(FileDescriptor socket, int family) throws Exception {
        ByteBuffer out = ByteBuffer.allocate(HEAD + 56).order(ByteOrder.nativeOrder());
        out.putInt(HEAD + 56).putShort((short) BY_FAMILY).putShort((short) REQUEST_DUMP).putInt(family).putInt(0);
        out.put((byte) family).put((byte) TCP).put((byte) (1 << INFO - 1)).put((byte) 0).putInt(1 << ESTABLISHED);
        Os.write(socket, out.array(), 0, out.capacity());
        // The kernel answers at once. A socket that does not block cannot hang us.
        for (int part = 0; part < 64; part++) {
            int size = Os.read(socket, data, 0, data.length);
            if (size <= 0 || !take(ByteBuffer.wrap(data, 0, size).order(ByteOrder.nativeOrder()))) return;
        }
    }

    /** Looks through one answer. False when it was the last one. */
    boolean take(ByteBuffer in) {
        int at = 0, end = in.limit();
        while (at + HEAD <= end) {
            int size = in.getInt(at), type = in.getShort(at + 4) & 0xffff;
            if (type == DONE || type == ERROR || size < HEAD || at + size > end) return false;
            if (type == BY_FAMILY && size >= HEAD + MESSAGE && in.getInt(at + HEAD + 64) == uid) weigh(in, at + HEAD, at + size);
            at += size + 3 & ~3;
        }
        return true;
    }

    private void weigh(ByteBuffer in, int message, int end) {
        // Ports and addresses are in network order. 127.x is the phone itself.
        int port = (in.get(message + 6) & 0xff) << 8 | in.get(message + 7) & 0xff;
        if (in.get(message) == INET && in.get(message + 24) == 127) return;
        for (int at = message + MESSAGE; at + 4 <= end; ) {
            int size = in.getShort(at) & 0xffff, type = in.getShort(at + 2) & 0xffff;
            if (size < 4 || at + size > end) return;
            if (type == INFO && size >= 4 + RTT + 4) {
                int silent = in.getInt(at + 4 + LAST_ACK), rtt = in.getInt(at + 4 + RTT);
                if (rtt <= 0 || silent < 0 || silent > STALE) return;
                // Web ports lead to shops and pictures nearby. Take them only
                // when the game has no connection of its own kind.
                long score = silent + (port == 443 || port == 80 ? 1000000L : 0);
                if (score < bestScore) {
                    bestScore = score;
                    best = Math.max(1, Math.round(rtt / 1000f));
                }
                return;
            }
            at += size + 3 & ~3;
        }
    }

    /** "typical high count" for the history: the middle, and what one in ten exceeds. */
    String summary() {
        return level(50) + " " + level(90) + " " + count;
    }

    private int level(int share) {
        int left = (count * share + 99) / 100;
        for (int i = 0; i < seen.length; i++) {
            left -= seen[i];
            if (left <= 0) return count == 0 ? 0 : i * 10 + 5;
        }
        return 0;
    }
}
