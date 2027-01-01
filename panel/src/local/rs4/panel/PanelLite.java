package local.rs4.panel;

import android.app.AndroidAppHelper;
import android.app.Application;
import android.content.Context;
import android.content.pm.PackageManager;
import de.robv.android.xposed.XC_MethodHook;
import de.robv.android.xposed.XposedBridge;
import java.lang.reflect.Method;
import java.lang.reflect.Modifier;

/** Local feature decisions in the audited SmartPanel build. Never hook Android services. */
final class PanelLite extends XC_MethodHook {
    private static final String HUB = "com.transsion.smartpanel.framework.thub.THubImpl";
    private static final String ELLA = "com.transsion.aivoiceassistant";
    private static final String CAPTION = "com.zaz.translate";
    private static final String VIDEO = "com.transsion.smartpanel.videomode";
    private static final String ENTRY = "com.transsion.videomode.shell.VideoModeApplication";
    private int reported;
    private Unhook startup;

    void install(ClassLoader host) {
        try {
            Method config = method(host, HUB, "getTranSdkFwkConfigInt", int.class, String.class, int.class);
            Method prop = method(host, HUB, "getSystemProperties", String.class, String.class);
            hook(config, this);
            startup = hook(prop, this);
            PanelGuard.log("Lite: filter XArena siap");
        } catch (ReflectiveOperationException | RuntimeException | LinkageError e) {
            PanelGuard.log("Lite: filter XArena tidak lengkap: " + e.getClass().getSimpleName());
        }
        try {
            new Video().install(host);
        } catch (ReflectiveOperationException | RuntimeException | LinkageError e) {
            PanelGuard.log("Lite: filter Video dilewati: " + e.getClass().getSimpleName());
        }
    }

    private static Method method(ClassLoader loader, String owner, String name, Class<?> result,
                                 Class<?>... params) throws ReflectiveOperationException {
        Class<?> type = Class.forName(owner, false, loader);
        Method m = type.getDeclaredMethod(name, params);
        if (type.getClassLoader() != loader || m.getReturnType() != result
                || Modifier.isStatic(m.getModifiers()) || Modifier.isAbstract(m.getModifiers())) {
            throw new NoSuchMethodException(name);
        }
        return m;
    }

    private static Unhook hook(Method m, XC_MethodHook callback) {
        Unhook handle = XposedBridge.hookMethod(m, callback);
        if (handle == null) throw new IllegalStateException("Vector");
        return handle;
    }

    private static boolean absent(String name) {
        try {
            Application app = AndroidAppHelper.currentApplication();
            if (app != null) app.getPackageManager().getApplicationInfo(name, 0);
        } catch (PackageManager.NameNotFoundException missing) {
            return true;
        } catch (RuntimeException | LinkageError unknown) {
            // No context or package visibility information: keep the original decision.
        }
        return false;
    }

    @Override public void beforeHookedMethod(MethodHookParam call) {
        // FeatureOptions checks the manager and per-model LED map separately.
        // The Note variant is the only one advertised by this port.
        Object key = call.args[0];
        int bit;
        if (call.args.length == 1) {
            if ("persist.tr_lighting.note.feature.support".equals(key)) bit = 1;
            else if ("ro.odm.tr_factory.smartkey".equals(key)) bit = 2;
            else return;
            call.setResult("0");
        } else {
            if ("persist.tr_lighting.feature.support".equals(key)) bit = 4;
            else if ("ro.odm.tr_game.shoulder_key.feature".equals(key)) bit = 8;
            else if ("persist.tr_thermal.pump.support".equals(key)) bit = 16;
            else if ("ro.tr_game.magnetic_fan.support".equals(key)) bit = 32;
            else if ("ro.tr_game.ella.support".equals(key) && absent(ELLA)) bit = 64;
            else return;
            call.setResult(0);
        }
        if ((reported & bit) == 0) {
            reported |= bit;
            PanelGuard.log("Lite: XArena lewati " + key + (call.args.length == 1 ? " (teks)" : " (angka)"));
        }
        // Both string flags are read once in the host's FeatureOptions.<clinit>.
        // Avoid intercepting unrelated UI checks such as isXos() after startup.
        if (call.args.length == 1 && (reported & 3) == 3 && startup != null) {
            startup.unhook();
            startup = null;
        }
    }

    /** The video plugin has its own loader and may be unloaded while the host stays up. */
    static final class Video extends XC_MethodHook {
        private final Skip music = new Skip(null, "sambungan Ella");
        private final Skip subtitle = new Skip(Boolean.FALSE, "pemeriksaan Subtitle AI");
        private Unhook musicHook, subtitleHook;
        private int lastReport = -1;

        void install(ClassLoader host) throws ReflectiveOperationException {
            String manager = "com.transsion.plugin.host.manager.LifecycleManager";
            Class<?> loaded = Class.forName("com.transsion.plugin.host.core.LoadedPlugin", false, host);
            String api = "com.transsion.plugin.shared.";
            Method init = method(host, manager, "initPlugin", Class.forName(api + "IPlugin", false, host),
                    loaded, Class.forName(api + "HostServices", false, host));
            Method destroy = method(host, manager, "destroyPlugin",
                    Class.forName(api + "UnloadMetrics", false, host), String.class);
            Method rollback = method(host, manager, "rollbackPlugin", void.class, String.class);
            // Only observe a load if both paths for releasing its hooks are available.
            hook(destroy, this);
            hook(rollback, this);
            hook(init, this);
            PanelGuard.log("Lite: menunggu plugin Video");
        }

        @Override public void beforeHookedMethod(MethodHookParam call) {
            if (call.args.length == 1 && VIDEO.equals(call.args[0])) release();
        }

        @Override public void afterHookedMethod(MethodHookParam call) {
            if (call.args.length != 2 || call.hasThrowable() || call.getResult() == null) return;
            Class<?> entry = call.getResult().getClass();
            if (!ENTRY.equals(entry.getName())) return;
            try {
                // Use the parsed APK metadata and the loader XOS just initialized.
                Object loaded = call.args[0];
                Object info = loaded.getClass().getMethod("getInfo").invoke(loaded);
                Class<?> type = info.getClass();
                if (!VIDEO.equals(type.getMethod("getPackageName").invoke(info))) return;
                long code = (Long) type.getMethod("getVersionCode").invoke(info);
                long bytes = (Long) type.getMethod("getFileSizeBytes").invoke(info);
                bind(entry.getClassLoader(), code, bytes, absent(ELLA), absent(CAPTION));
            } catch (ReflectiveOperationException | RuntimeException | LinkageError e) {
                release();
                PanelGuard.log("Lite: filter Video dilewati: " + e.getClass().getSimpleName());
            }
        }

        synchronized void bind(ClassLoader loader, long code, long bytes, boolean noElla, boolean noCaption)
                throws ReflectiveOperationException {
            release();
            if (code != 170000244L || bytes != 1777660L) {
                PanelGuard.log("Lite: versi Video berbeda, dilewati");
                return;
            }
            // Skip before doBindMusicService sets its pending flag. Let XOS run
            // the entire panel callback, including tool visibility and cleanup.
            Method connect = noElla ? method(loader, "com.transsion.videomode.g", "c", void.class) : null;
            Method support = noCaption ? method(loader, "com.transsion.videomode.command.b",
                    "isSupportAiCaption", boolean.class, Context.class) : null;
            if (connect != null) musicHook = hook(connect, music);
            if (support != null) subtitleHook = hook(support, subtitle);
            int filters = (noElla ? 1 : 0) | (noCaption ? 2 : 0);
            if (lastReport != filters) {
                lastReport = filters;
                PanelGuard.log("Lite: Video siap, filter Ella=" + noElla + ", Subtitle AI=" + noCaption);
            }
        }

        private synchronized void release() {
            if (musicHook != null) musicHook.unhook();
            if (subtitleHook != null) subtitleHook.unhook();
            musicHook = subtitleHook = null;
        }
    }

    private static final class Skip extends XC_MethodHook {
        private final Object result;
        private final String feature;
        private boolean reported;

        Skip(Object result, String feature) {
            this.result = result;
            this.feature = feature;
        }

        @Override public void beforeHookedMethod(MethodHookParam call) {
            call.setResult(result);
            if (!reported) {
                reported = true;
                PanelGuard.log("Lite: Video lewati " + feature);
            }
        }
    }
}
