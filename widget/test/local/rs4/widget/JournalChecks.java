package local.rs4.widget;

/** Runs with app_process, without installing, launching or crashing the app. */
public final class JournalChecks {
    public static void main(String[] args) {
        String log = "";
        for (int i = 0; i < 60; i++) log = Journal.prepend(log, "I", "Tombol " + i);
        String[] rows = log.split(";");
        if (rows.length != 48 || !rows[0].endsWith("Tombol 59") || !rows[47].endsWith("Tombol 12")) throw new AssertionError("rotasi");
        log = Journal.prepend(log, "W", "Uji;baris\nkedua|test");
        if (log.split(";").length != 48 || !log.contains("|W|APK|Uji baris kedua test")) throw new AssertionError("pemisah");
        Throwable cause = new IllegalStateException("data pribadi");
        String site = Journal.site(new RuntimeException("wrapper", cause));
        if (!site.contains("IllegalStateException") || !site.contains("JournalChecks.java") || site.contains("pribadi")) throw new AssertionError(site);
        String shown = Journal.format("rusak;" + Journal.prepend(log, "E", "Crash: " + site));
        if (!shown.contains("Gagal") || !shown.contains("Peringatan") || !shown.contains("Tombol 59") || shown.contains("rusak")) throw new AssertionError("tampilan");
        if (!Journal.format(Journal.prepend("", "S", "ok")).contains("Berhasil")) throw new AssertionError("berhasil");
        System.out.println("Log APK RS4 OK");
    }
}
