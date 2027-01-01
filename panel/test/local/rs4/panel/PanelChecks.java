package local.rs4.panel;

import android.content.pm.ApplicationInfo;
import dalvik.system.PathClassLoader;
import de.robv.android.xposed.XC_MethodHook;
import de.robv.android.xposed.XC_MethodHook.MethodHookParam;
import de.robv.android.xposed.XposedBridge;
import de.robv.android.xposed.callbacks.XC_LoadPackage.LoadPackageParam;
import java.lang.reflect.Member;

/** Resolve real ROM signatures without initializing the vendor class or launching a job. */
public final class PanelChecks {
    private static XC_MethodHook find(String name, ClassLoader loader) {
        for (Member m : XposedBridge.hooks.keySet()) {
            if (name.equals(m.getName()) && m.getDeclaringClass().getClassLoader() == loader) {
                return XposedBridge.hooks.get(m);
            }
        }
        throw new AssertionError("Missing ROM method: " + name);
    }

    private static MethodHookParam before(XC_MethodHook hook, Object... args) throws Throwable {
        MethodHookParam call = new MethodHookParam();
        call.args = args;
        hook.beforeHookedMethod(call);
        return call;
    }

    private static void checkConfig(ClassLoader loader) throws Throwable {
        XC_MethodHook prop = find("getSystemProperties", loader);
        XC_MethodHook config = find("getTranSdkFwkConfigInt", loader);
        int active = XposedBridge.hooks.size();
        for (String key : new String[]{"ro.odm.tr_factory.smartkey", "persist.tr_lighting.note.feature.support"}) {
            if (!"0".equals(before(prop, key).result)) throw new AssertionError("String flag: " + key);
        }
        if (XposedBridge.hooks.size() != active - 1) throw new AssertionError("String filter still attached");
        for (String key : new String[]{"persist.tr_lighting.feature.support", "ro.odm.tr_game.shoulder_key.feature",
                "persist.tr_thermal.pump.support", "ro.tr_game.magnetic_fan.support"}) {
            if (!Integer.valueOf(0).equals(before(config, key, -1).result)) throw new AssertionError(key);
        }
        // No host Application in the test VM: unknown Ella availability must pass through.
        for (String key : new String[]{"ro.tr_game.ella.support", "ro.tr_game.bypass_charging.support",
                "ro.tr_charge.bypass_def_on.support", "ro.tr_game.magic_voice.support", "ro.tr_game.gamepad.feature.support",
                "ro.odm.tr_display.pixelworks.feature.support", "persist.tr_lighting.feature.support.extra", "ro.tr_chip.calc_rank"}) {
            if (before(config, key, 1).skipped || before(prop, key).skipped) throw new AssertionError(key);
        }
        int logs = XposedBridge.messages;
        before(config, "persist.tr_lighting.feature.support", 1);
        if (XposedBridge.messages != logs) throw new AssertionError("Repeated flag log");
    }

    private static void checkVideo(ClassLoader host) throws Throwable {
        PanelLite.Video video = (PanelLite.Video) find("initPlugin", host);
        XC_MethodHook unload = find("destroyPlugin", host), rollback = find("rollbackPlugin", host);
        String id = "com.transsion.smartpanel.videomode";
        String path = "/tr_product/etc/asset/com.transsion.smartpanel/plugin/videomode-plugin.apk";
        long size = new java.io.File(path).length();
        ClassLoader loader = new PathClassLoader(path, host);
        Class<?> info = Class.forName("com.transsion.plugin.shared.PluginInfo", false, host);
        Class<?> loaded = Class.forName("com.transsion.plugin.host.core.LoadedPlugin", false, host);
        if (loaded.getMethod("getInfo").getReturnType() != info
                || info.getMethod("getVersionCode").getReturnType() != long.class
                || info.getMethod("getFileSizeBytes").getReturnType() != long.class
                || info.getMethod("getPackageName").getReturnType() != String.class
                || Class.forName("com.transsion.videomode.shell.VideoModeApplication", false, loader).getClassLoader() != loader) {
            throw new AssertionError("Unexpected Video metadata");
        }
        int base = XposedBridge.hooks.size();
        video.bind(loader, 170000245, size, true, true);
        video.bind(loader, 170000244, size - 1, true, true);
        video.bind(loader, 170000244, size, false, false);
        if (XposedBridge.hooks.size() != base) throw new AssertionError("Changed plugin or present apps");
        video.bind(loader, 170000244, size, true, true);
        MethodHookParam song = before(find("c", loader));
        MethodHookParam sub = before(find("isSupportAiCaption", loader), new Object[]{null});
        if (!song.skipped || song.result != null || !sub.skipped || !Boolean.FALSE.equals(sub.result)) {
            throw new AssertionError("Missing services");
        }
        int logs = XposedBridge.messages;
        before(find("c", loader));
        before(unload, "com.transsion.smartpanel.gamemode");
        if (XposedBridge.messages != logs || XposedBridge.hooks.size() != base + 2) throw new AssertionError("Wrong unload");
        before(unload, id);
        if (XposedBridge.hooks.size() != base) throw new AssertionError("Leaked video hook");
        ClassLoader reloaded = new PathClassLoader(path, host);
        video.bind(reloaded, 170000244, size, false, true);
        find("isSupportAiCaption", reloaded);
        if (XposedBridge.hooks.size() != base + 1) throw new AssertionError("Ella installed");
        video.bind(reloaded, 170000244, size, true, false);
        find("c", reloaded);
        if (XposedBridge.hooks.size() != base + 1) throw new AssertionError("Subtitle installed");
        before(rollback, id);
        if (XposedBridge.hooks.size() != base) throw new AssertionError("Rollback");
    }

    public static void main(String[] args) throws Throwable {
        PanelGuard guard = new PanelGuard();
        LoadPackageParam app = new LoadPackageParam();
        app.appInfo = new ApplicationInfo();
        app.appInfo.sourceDir = "/tr_system/app/SmartPanel/SmartPanel.apk";
        app.appInfo.uid = 1000;
        app.packageName = "com.transsion.smartpanel";
        app.processName = app.packageName + ":other";
        guard.handleLoadPackage(app);
        app.processName = app.packageName;
        app.appInfo.uid = 10001;
        guard.handleLoadPackage(app);
        if (!XposedBridge.hooks.isEmpty()) throw new AssertionError("other process or UID");

        app.appInfo.uid = 1000;
        app.classLoader = new PathClassLoader(app.appInfo.sourceDir, PanelChecks.class.getClassLoader());
        guard.handleLoadPackage(app);
        if (find("startListenerTemperature", app.classLoader) != guard || XposedBridge.caller == null
                || !"addListener".equals(XposedBridge.caller.getName())) {
            throw new AssertionError("unexpected SmartPanel API");
        }
        int logs = XposedBridge.messages;
        if (PanelGuard.missing("/sys/class/power_supply/battery")
                || PanelGuard.missing("/dev/null/child")) {
            throw new AssertionError("present hardware or ENOTDIR mistaken for ENOENT");
        }
        for (int i = 0; i < 3; i++) {
            MethodHookParam call = new MethodHookParam();
            guard.beforeHookedMethod(call);
            if (!call.skipped || call.result != null) throw new AssertionError("legacy job not skipped");
        }
        if (XposedBridge.messages != logs + 1) throw new AssertionError("repeated log");
        checkConfig(app.classLoader);
        checkVideo(app.classLoader);
        System.out.println("SmartPanel Lite: ROM signatures, scope, sensor, settings, Video load/unload and rollback OK");
    }
}
