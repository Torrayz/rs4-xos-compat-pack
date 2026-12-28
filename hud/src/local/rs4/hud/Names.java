package local.rs4.hud;

import android.content.pm.ApplicationInfo;
import android.content.pm.IPackageManager;
import android.content.res.AssetManager;
import android.content.res.Resources;
import android.os.ServiceManager;

/** The worker only knows package names. Players know games by other ones. */
final class Names {
    /** Short names that fit the panel better than the official ones. */
    private static final String[] SHORT = {
        "com.mobile.legends", "MLBB", "com.dts.freefiremax", "Free Fire MAX", "com.dts.freefireth", "Free Fire", "com.tencent.ig", "PUBG Mobile",
        "com.miHoYo.GenshinImpact", "Genshin Impact", "com.garena.game.codm", "COD Mobile", "com.activision.callofduty", "COD Mobile",
        "com.riotgames.league.wildrift", "Wild Rift", "com.levelinfinite.sgameGlobal", "Honor of Kings",
    };
    private static final String GENERIC = " android mobile game games global gp app apps com free google play id ";

    private Names() {
    }

    /** At once: a known short name, or the most telling part of the package. */
    static String guess(String id) {
        if (id.indexOf('.') < 0) return id;
        String known = known(id);
        if (known != null) return known;
        String best = id;
        for (String part : id.substring(id.indexOf('.') + 1).split("\\.")) if (!GENERIC.contains(" " + part.toLowerCase() + " ")) best = part;
        return Character.toUpperCase(best.charAt(0)) + best.substring(1);
    }

    private static String known(String id) {
        for (int i = 0; i < SHORT.length; i += 2) if (id.startsWith(SHORT[i])) return SHORT[i + 1];
        return null;
    }

    /** Slower: what is written under the icon, or null. Not for the main thread. */
    static String read(String id) {
        if (known(id) != null) return null;
        AssetManager assets = null;
        try {
            ApplicationInfo info = IPackageManager.Stub.asInterface(ServiceManager.getService("package")).getApplicationInfo(id, 0L, 0);
            if (info == null) return null;
            CharSequence label = info.nonLocalizedLabel;
            if (label == null && info.labelRes != 0) {
                assets = new AssetManager();
                assets.addAssetPath(info.sourceDir);
                Resources system = Resources.getSystem();
                label = new Resources(assets, system.getDisplayMetrics(), system.getConfiguration()).getText(info.labelRes);
            }
            String text = label == null ? "" : label.toString().trim();
            return text.isEmpty() ? null : text;
        } catch (Exception error) {
            return null;
        } finally {
            if (assets != null) assets.close();
        }
    }
}
