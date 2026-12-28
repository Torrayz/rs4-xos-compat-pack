package local.rs4.widget;

import android.content.Context;
import android.content.pm.PackageManager;

/** The module only knows package names. Players know games by other ones. */
final class Names {
    /** Short names that fit better than the official ones. */
    private static final String[] SHORT = {
        "com.mobile.legends", "MLBB", "com.dts.freefiremax", "Free Fire MAX", "com.dts.freefireth", "Free Fire", "com.tencent.ig", "PUBG Mobile",
        "com.miHoYo.GenshinImpact", "Genshin Impact", "com.garena.game.codm", "COD Mobile", "com.activision.callofduty", "COD Mobile",
        "com.riotgames.league.wildrift", "Wild Rift", "com.levelinfinite.sgameGlobal", "Honor of Kings",
    };

    private Names() {
    }

    static String of(Context context, String id) {
        if (id.indexOf('.') < 0) return id;
        for (int i = 0; i < SHORT.length; i += 2) if (id.startsWith(SHORT[i])) return SHORT[i + 1];
        try {
            PackageManager packages = context.getPackageManager();
            return packages.getApplicationLabel(packages.getApplicationInfo(id, 0)).toString().trim();
        } catch (PackageManager.NameNotFoundException removed) {
            String last = id.substring(id.lastIndexOf('.') + 1);
            return Character.toUpperCase(last.charAt(0)) + last.substring(1);
        }
    }
}
