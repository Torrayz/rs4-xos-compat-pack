package local.rs4.hud;

import android.graphics.Bitmap;
import android.graphics.Canvas;
import java.io.File;
import java.io.FileWriter;
import java.io.IOException;

/** Everything of the overlay that needs no screen: Checks FOLDER. */
public final class Checks {
    private static File root;

    private static void write(String path, String text) throws IOException {
        File file = new File(root, path);
        file.getParentFile().mkdirs();
        try (FileWriter out = new FileWriter(file)) {
            out.write(text);
        }
    }

    private static void is(Object real, Object want, String what) {
        if (!String.valueOf(real).equals(String.valueOf(want))) throw new AssertionError(what + ": " + real + ", harusnya " + want);
    }

    public static void main(String[] args) throws Exception {
        root = new File(args[0]);
        System.setProperty("rs4.grip", root + "/tp_rotate");
        try {
            if (args.length > 1 && "panel".equals(args[1])) {
                // XOS requires the overlay's own privileges to load system fonts.
                android.os.Looper.prepareMainLooper();
                is(Hud.fonts(), true, "font sistem");
                write("/tp_rotate", "");
                panel();
                System.out.println("Tombol panel OK");
                System.exit(0);
            }
            sensors();
            stats();
            config();
            names();
            swipes();
            power();
            alerts();
            ping();
            grip();
            System.out.println("Overlay OK");
        } catch (AssertionError error) {
            System.out.println("GAGAL " + error.getMessage() + " (" + error.getStackTrace()[1] + ")");
            System.exit(1);
        }
        System.exit(0);
    }

    private static final String HEAD = "tid\tbufID\t\tname\t\tcurrentFPS\ttargetFPS\tFPS_margin\tFPS_margin_GPU\tFPS_margin_thrs\tsbe_state\tHWUI\tt_gpu\tVIDEO\n";

    private static String row(int tid, String name, int fps, int goal, int view) {
        return tid + "\t0xe5000000002\t" + name + "\t" + fps + "\t\t" + goal + "\t\t0\t\t0\t\t0\t\t-1\t\t" + view + "\t-1\t0\n";
    }

    private static void sensors() throws IOException {
        String cpu = "/sys/devices/system/cpu/cpufreq/policy", bat = "/sys/class/power_supply/battery/", zone = "/sys/class/thermal/thermal_zone";
        for (int tid : new int[]{77, 78, 79}) new File(root, "proc/80/task/" + tid).mkdirs();
        // A faster app, a view of the game itself, a name with a blank, then a still surface.
        write("/sys/kernel/fpsgo/fstb/fpsgo_status", HEAD + row(500, "code.mobilecode", 120, 120, 1) + row(77, "MLBB view", 119, 120, 1)
                + row(78, "Thread 9 (x)", 97, 120, 0) + row(79, "Thread-10", -1, 60, 0) + "fstb_self_ctrl_fps_enable:1\nfstb_is_cam_active:0\n");
        StringBuilder stat = new StringBuilder("cpu  100 0 100 800 0 0 0 0 0 0\n");
        for (int i = 0; i < 8; i++) stat.append("cpu").append(i).append(" 10 0 10 80 0 0 0 0 0 0\n");
        write("/proc/stat", stat + "intr 1 2 3\n");
        write(cpu + "0/scaling_cur_freq", "1450000\n");
        write(cpu + "6/scaling_cur_freq", "2200000\n");
        write("/sys/kernel/ged/hal/gpu_utilization", "71 0 29\n");
        write("/sys/kernel/ged/hal/current_freqency", "20 756000\n");
        write(zone + "0/type", "soc_max\n");
        write(zone + "0/temp", "62499\n");
        write(zone + "14/type", "ap_ntc\n");
        write(zone + "14/temp", "44600\n");
        write(bat + "temp", "381\n");
        write(bat + "capacity", "56\n");
        write(bat + "current_now", "-550000\n");
        write(bat + "voltage_now", "3870000\n");
        write("/proc/meminfo", "MemTotal:        7877584 kB\nMemFree:          200000 kB\nMemAvailable:    3358720 kB\n");
        Sensors now = new Sensors(root.getPath(), 80);
        now.sample(true);
        is(now.fps + "/" + now.goal, "97/120", "FPS");
        is(now.load[0], Sensors.NONE, "beban pertama");
        is(now.gpu + " " + now.gpuMhz, "71 756", "GPU");
        is(now.chip + " " + now.board + " " + now.battery, "62 45 38", "suhu");
        is(now.level + " " + now.littleMhz + " " + now.bigMhz, "56 1450 2200", "baterai dan CPU");
        is(now.ramFree + " " + now.ramTotal, "3280 7692", "RAM");
        is(Math.round(now.watts * 100), -213, "daya");
        // 300 more ticks, 75 of them idle; core 7 busy all the time, core 0 asleep.
        stat = new StringBuilder("cpu  250 0 175 875 0 0 0 0 0 0\n");
        for (int i = 0; i < 8; i++) stat.append("cpu").append(i).append(i == 0 ? " 10 0 10 120 0 0 0 0 0 0\n" : i == 7 ? " 50 0 10 80 0 0 0 0 0 0\n" : " 20 0 10 80 10 0 0 0 0 0\n");
        write("/proc/stat", stat.toString());
        now.sample(false);
        is(now.load[0] + " " + now.load[1] + " " + now.load[2] + " " + now.load[8], "75 0 50 100", "beban");
        // What nobody looks at is not read: the small view shows only the chip here.
        now.shown = " chip ";
        write("/sys/kernel/ged/hal/gpu_utilization", "13 0 87\n");
        write(zone + "0/temp", "70000\n");
        now.sample(false);
        is(now.gpu + " " + now.chip + " " + now.load[0], "71 70 75", "hanya yang tampil");
        now.shown = " cpu gpu chip board ram ";
        // Only the view is left, then nothing at all, then an absent sensor.
        write("/sys/kernel/fpsgo/fstb/fpsgo_status", HEAD + row(500, "x", 120, 120, 0) + row(77, "MLBB", 60, 60, 1));
        now.sample(false);
        is(now.fps + "/" + now.goal, "60/60", "FPS tampilan");
        write("/sys/kernel/fpsgo/fstb/fpsgo_status", HEAD);
        write(zone + "14/temp", "-274000\n");
        now.sample(false);
        is(now.fps + " " + now.board, Sensors.NONE + " " + Sensors.NONE, "tidak terbaca");
        is(Style.show(now.fps) + Chip.heat(now.board) + Chip.part(Sensors.NONE), "–––", "tanda kosong");
        Sensors all = new Sensors(root.getPath(), 0);
        write("/sys/kernel/fpsgo/fstb/fpsgo_status", HEAD + row(500, "x", 90, 120, 1) + row(77, "y", 60, 60, 1));
        all.sample(false);
        is(all.fps, 90, "uji coba memakai yang tercepat");
        Sensors none = new Sensors(root.getPath() + "/kosong", 80);
        none.sample(true);
        is(none.fps + " " + none.gpu + " " + none.chip + " " + Float.isNaN(none.watts), Sensors.NONE + " " + Sensors.NONE + " " + Sensors.NONE + " true", "tanpa sensor");
    }

    private static void stats() throws IOException {
        Stats stats = new Stats();
        is(stats.average() + " " + stats.lowest() + " " + stats.steady(), Sensors.NONE + " " + Sensors.NONE + " " + Sensors.NONE, "kosong");
        for (int i = 0; i < 90; i++) stats.add(i < 45 ? 60 : 120, 120, 1);
        stats.add(0, 120, 1);
        stats.add(Sensors.NONE, 0, 1);
        is(stats.average() + " " + stats.lowest() + " " + stats.steady() + " " + stats.filled, "90 60 50 60", "sesi");
        is(stats.point(0) + " " + stats.point(59), "60 120", "urutan grafik");
        write("/trace", "1 38 120 39 35 0 0 0 o 390\n16 120 120 41 35 97 40 0 - 868\nrusak\n21 118 120 41 35 100 40 0 - 1003\n");
        Stats back = new Stats();
        is(back.resume(new File(root, "trace")) + " " + back.filled + " " + back.average(), "21 15 92", "lanjutan sesi");
        is(new Stats().resume(new File(root, "tidak-ada")), 0, "tanpa jejak");
        is(Style.pace(118, 120) == Style.GOOD && Style.pace(90, 120) == Style.WARM && Style.pace(60, 120) == Style.HOT && Style.pace(0, 120) == Style.TEXT, true, "warna FPS");
    }

    private static void config() throws IOException {
        Config config = new Config(root.getPath());
        is(config.refresh(), true, "bacaan pertama");
        is(config.size + " " + config.alpha + " " + config.rate + " " + config.capture + " " + config.items, "100 80 1000 true [cpu, gpu, chip]", "bawaan");
        is(config.on + " " + config.lock + " " + config.warn + " " + config.swipes + " " + config.grip, "true true true 3 false", "bawaan kunci");
        is(config.refresh(), false, "tidak berubah");
        is(config.toggled("ping"), "cpu,gpu,chip,ping", "tambah isi mini");
        is(config.toggled("gpu"), "cpu,chip", "hapus tanpa mengubah urutan");
        is(config.toggled("abc"), null, "sensor asing");
        // The lock is no reason to draw everything again.
        write("/hud", "on=0\nlock=0\nwarn=0\nswipes=9\ngrip=1\n");
        is(config.refresh() + " " + config.on + " " + config.lock + " " + config.warn + " " + config.swipes + " " + config.grip, "false false false false 4 true", "kunci");
        write("/hud", "on=1\nsize=125\nalpha=999\nrate=abc\ncapture=0\nitems=ram,jahat,power,ram,ping,batt,cpu\ncolor=ff8a7a-ffc46b-1a0d10\nrusak\n");
        is(config.refresh(), true, "berubah");
        is(config.size + " " + config.alpha + " " + config.rate + " " + config.capture + " " + config.items, "125 100 1000 false [ram, power, ping, batt]", "setelan");
        is(Integer.toHexString(config.accent) + Integer.toHexString(config.base), "ffff8a7aff1a0d10", "warna");
        write("/hud", "items=none\ncolor=zz-1-2\n");
        config.refresh();
        is(config.items + " " + Integer.toHexString(config.accent), "[] ffa5adff", "setelan rusak");
        config.view = Config.EDGE;
        config.side = Config.RIGHT;
        config.wide = 777;
        config.savePlace();
        Config again = new Config(root.getPath());
        is(again.view + " " + again.side + " " + again.upright + " " + again.wide, "0 1 180 777", "posisi");
        write("/hud.pos", "9 9 9999 -5\n");
        again = new Config(root.getPath());
        is(again.view + " " + again.side + " " + again.upright + " " + again.wide, "1 1 1000 0", "posisi dibatasi");
        config.items.clear();
        config.items.add("cpu");
        is(config.toggled("cpu"), "none", "FPS saja");
    }

    /** What the driver of the touch chip is told, and what the worker finds if this process dies. */
    private static void grip() throws IOException {
        File node = new File(root, "tp_rotate"), mark = new File(root, "grip");
        is(Grip.able(), false, "layar lain");
        write("/tp_rotate", "");
        is(Grip.able(), true, "chip dikenal");
        Grip grip = new Grip(root.getPath());
        String said = "";
        int[][] all = {{0, 1}, {1, 0}, {1, 1}, {1, 1}, {1, 3}, {1, 2}, {1, 3}, {0, 3}, {0, 0}};
        for (int[] one : all) {
            write("/tp_rotate", "-");
            grip.follow(one[0] == 1, one[1]);
            said += Config.lines(node).get(0) + (mark.exists() ? "* " : " ");
        }
        is(said, "- - 1* -* 3* 0 3* 0 - ", "arah layar");
    }

    /** Paint to memory, with no display or real touch injection. Check both rails. */
    private static void panel() throws IOException {
        write("/hud", "items=cpu,gpu,chip\nswipes=3\n");
        Config config = new Config(root.getPath());
        config.refresh();
        Controls buttons = new Controls("", null, null, 42);
        buttons.net = "data"; buttons.data = "off"; buttons.touch = "auto";
        for (int side = 0; side < 2; side++) {
            Style style = new Style(config, side == Config.LEFT ? 1.7f : 2f);
            Bitmap bitmap = Bitmap.createBitmap((int) style.px(Panel.WIDE), (int) style.px(Panel.HIGH), Bitmap.Config.ARGB_8888);
            Canvas canvas = new Canvas(bitmap);
            Panel p = new Panel(style, new Sensors("/nothing", 0), new Stats(), buttons, "MLBB", side);
            float left = side == Config.LEFT ? 62 : 14;
            p.page = Panel.TOOLS;
            p.mode = "Performa";
            p.paint(canvas);
            is(p.hit(style.px(left + 24), style.px(57)), "lock off", "kunci");
            is(p.hit(style.px(left + 104), style.px(57)), "swipes 2", "usapan");
            is(p.hit(style.px(left + 136), style.px(57)), null, "angka terpilih tidak membuka kunci");
            is(p.hit(style.px(left + 30), style.px(94)), "data on", "data");
            is(p.hit(style.px(left + 162), style.px(168)), "touch quick", "sentuhan");
            p.mode = "Hemat Daya";
            buttons.data = "system";
            p.paint(canvas);
            is(p.hit(style.px(left + 162), style.px(168)), null, "mode hemat");
            is(p.hit(style.px(left + 30), style.px(94)), null, "penghemat milik pengguna");
            buttons.data = "off";
            p.page = Panel.DISPLAY;
            p.paint(canvas);
            is(p.hit(style.px(left + 200), style.px(57)), "size 120", "ukuran");
            is(p.hit(style.px(left + 85), style.px(94)), "alpha 40", "kepekatan");
            is(p.hit(style.px(left + 146), style.px(131)), "rate 2000", "interval");
            is(p.hit(style.px(left + 50), style.px(168)), "warn 0", "peringatan");
            is(p.hit(style.px(left + 190), style.px(168)), "capture 0", "rekaman");
            p.page = Panel.MINI;
            p.paint(canvas);
            is(p.hit(style.px(left + 190), style.px(54)), "mini", "lihat mini");
            is(p.hit(style.px(left + 190), style.px(166)), "metric ping", "pilih ping");
            config.items.add("ping");
            p.paint(canvas);
            is(config.toggled("ram"), null, "batas empat info");
            is(p.hit(style.px(left + 190), style.px(128)), null, "info kelima tertutup");
            is(p.hit(style.px(left + 190), style.px(166)), "metric ping", "bisa lepas saat penuh");
            config.items.remove("ping");
            bitmap.recycle();
        }
    }

    private static void names() {
        is(Names.guess("MLBB"), "MLBB", "nama");
        is(Names.guess("com.dts.freefiremax"), "Free Fire MAX", "nama");
        is(Names.guess("com.dts.freefireth"), "Free Fire", "nama");
        is(Names.guess("com.supercell.clashroyale"), "Clashroyale", "nama");
        is(Names.guess("com.studio.racer.android.game"), "Racer", "nama");
        // Any installed app has a label of its own. An unknown one has none.
        is(Names.read("com.termux"), "Termux", "nama asli");
        is(Names.read("com.tidak.ada") + " " + Names.read("com.mobile.legends"), "null null", "nama asli tidak ada");
        is(Chip.tenths(-2.13f) + Chip.tenths(0.96f), "2,11,0", "desimal");
    }

    /** One finger down at x, 5 and up again further down, after so many ms. */
    private static int swipe(Swipes all, float x, float toX, float toY, long at, long took) {
        all.touch(0, x, 5, at);
        int seen = Math.max(0, all.touch(2, (x + toX) / 2, toY / 2, at + took / 2));
        seen = Math.max(seen, all.touch(2, toX, toY, at + took));
        return Math.max(seen, all.touch(1, toX, toY, at + took));
    }

    private static void swipes() {
        Swipes all = new Swipes(88);
        is(swipe(all, 100, 100, 400, 1000, 200) + " " + swipe(all, 110, 100, 300, 2000, 150) + " " + swipe(all, 90, 100, 500, 3000, 300), "1 2 3", "tiga usapan");
        is(all.x, 90f, "sisi usapan");
        // A pause starts over. A tap, a slow drag and a sideways one do not count.
        is(swipe(all, 100, 100, 400, 9000, 200), 1, "jeda");
        is(swipe(all, 100, 102, 30, 9400, 60) + " " + swipe(all, 100, 100, 400, 9500, 2000) + " " + swipe(all, 100, 600, 120, 9700, 100), "0 0 0", "bukan usapan");
        is(swipe(all, 100, 100, 400, 10000, 200), 2, "lanjutan");
        // One movement counts once, however long it goes on. Two fingers never do.
        all.reset();
        all.touch(0, 10, 0, 20000);
        is(all.touch(2, 10, 200, 20100) + " " + all.touch(2, 10, 400, 20200) + " " + all.touch(1, 10, 500, 20300), "1 0 0", "satu gerakan");
        all.reset();
        all.touch(0, 10, 0, 30000);
        all.touch(5, 10, 0, 30010);
        is(all.touch(2, 10, 400, 30100), 0, "dua jari");
    }

    private static void power() {
        Power power = new Power();
        for (int i = 0; i < 44; i++) power.add(-600000, 1);
        is(power.minutes(2450000, 50), Sensors.NONE, "terlalu dini");
        power.add(-600000, 1);
        // 2450 mAh is half of it; 48 of those 50 percent at 600 mA.
        is(power.minutes(2450000, 50), 235, "sisa waktu");
        is(power.minutes(2450000, 0) + " " + power.minutes(0, 50), Sensors.NONE + " " + Sensors.NONE, "tanpa data");
        power.add(20000, 1);
        is(power.minutes(2450000, 50), Sensors.NONE, "sedang dicas");
        for (int i = 0; i < 30; i++) power.add(i % 2 == 0 ? -400000 : -800000, 3);
        is(Math.abs(power.minutes(2450000, 50) - 235) < 12, true, "rata-rata");
        is(Power.say(235) + "|" + Power.say(120) + "|" + Power.say(47) + "|" + Power.say(3) + "|" + Power.say(900) + "|" + Power.say(Sensors.NONE), "3 j 50 m|2 j|45 m|<5 m|15 j|", "ucapan");
    }

    private static void alerts() {
        Sensors now = new Sensors(root.getPath() + "/kosong", 0);
        Alerts all = new Alerts();
        now.level = 40;
        now.battery = 38;
        now.watts = -2;
        is(all.next(now, 60), null, "tenang");
        now.level = 15;
        is(all.next(now, 47) + " " + all.serious, "Baterai 15% · cukup sekitar 45 m false", "baterai 15%");
        is(all.next(now, 47), null, "sekali saja");
        now.level = 9;
        is(all.next(now, Sensors.NONE) + " " + all.serious, "Baterai 9% true", "baterai 10%");
        now.level = 14;
        all.next(now, 60);
        now.level = 10;
        is(all.next(now, Sensors.NONE), "Baterai 10%", "setelah diisi");
        now.level = 60;
        all.next(now, 60);
        now.battery = 44;
        is(all.next(now, 60) + " " + all.heat, "Baterai 44° · mulai panas, turunkan kecerahan true", "panas");
        now.battery = 42;
        is(all.next(now, 60), null, "masih hangat");
        now.battery = 48;
        is(all.next(now, 60) + " " + all.serious, "Baterai 48° · terlalu panas, istirahat dulu true", "sangat panas");
        now.battery = 38;
        all.next(now, 60);
        now.battery = 44;
        is(all.next(now, 60) != null, true, "panas lagi");
        now.battery = 42;
        now.watts = 9;
        is(all.next(now, 60), "Dicas sambil main · nyalakan Bypass supaya adem", "dicas");
        is(all.next(now, 60), null, "dicas sekali");
        now.level = 12;
        is(all.next(now, 60), null, "tidak mengeluh saat dicas");
    }

    /** One connection the way the kernel describes it. */
    private static void connection(java.nio.ByteBuffer out, int uid, int port, int address, int silent, int rtt) {
        int at = out.position(), info = 104;
        out.putInt(at, 16 + 72 + 8 + 4 + info).putShort(at + 4, (short) 20);
        out.put(at + 16, (byte) 2).put(at + 17, (byte) 1).put(at + 22, (byte) (port >> 8)).put(at + 23, (byte) port).put(at + 40, (byte) address).putInt(at + 80, uid);
        // Some other attribute first, then tcp_info.
        out.putShort(at + 88, (short) 5).putShort(at + 90, (short) 8);
        out.putShort(at + 96, (short) (4 + info)).putShort(at + 98, (short) 2).putInt(at + 100 + 56, silent).putInt(at + 100 + 68, rtt);
        out.position(at + 16 + 72 + 8 + 4 + info);
    }

    private static int nearest(int uid, int[]... all) {
        java.nio.ByteBuffer data = java.nio.ByteBuffer.allocate(8192).order(java.nio.ByteOrder.nativeOrder());
        for (int[] one : all) connection(data, one[0], one[1], one[2], one[3], one[4]);
        data.putInt(data.position(), 20).putShort(data.position() + 4, (short) 3);
        data.limit(data.position() + 20).position(0);
        Ping ping = new Ping(root.getPath(), uid);
        ping.start();
        is(ping.take(data), false, "akhir jawaban");
        return ping.end();
    }

    private static void ping() throws IOException {
        int[] shop = {10301, 443, 8, 10, 12000}, server = {10301, 5229, 8, 3000, 41600}, older = {10301, 5230, 8, 9000, 90000};
        int[] other = {10500, 5229, 8, 1, 5000}, self = {10301, 9000, 127, 1, 90}, silent = {10301, 5229, 8, 45001, 30000};
        is(nearest(10301, shop, other, older, self, server), 42, "server game");
        is(nearest(10301, shop, silent), 12, "tinggal web");
        is(nearest(10301, other, self, silent), Sensors.NONE, "tidak ada");
        // A damaged answer ends the search instead of running past it.
        java.nio.ByteBuffer cut = java.nio.ByteBuffer.allocate(40).order(java.nio.ByteOrder.nativeOrder());
        cut.putInt(0, 400).putShort(4, (short) 20);
        is(new Ping(root.getPath(), 1).take(cut), false, "jawaban rusak");
        write("/sys/class/net/wlan0/operstate", "up\n");
        Ping live = new Ping(root.getPath(), 1);
        live.sample();
        is(live.now + " " + live.mobile + " " + live.summary(), Sensors.NONE + " false 0 0 0", "tanpa koneksi");
        for (int i = 0; i < 90; i++) live.count(38);
        for (int i = 0; i < 10; i++) live.count(i < 5 ? 210 : 4000);
        is(live.summary(), "35 35 100", "ringkasan");
        live.count(215);
        is(live.summary(), "35 215 101", "ringkasan tinggi");
    }
}
