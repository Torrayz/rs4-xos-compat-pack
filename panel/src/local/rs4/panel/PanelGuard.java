package local.rs4.panel;

import android.os.Build;
import android.system.ErrnoException;
import android.system.Os;
import android.system.OsConstants;
import de.robv.android.xposed.IXposedHookLoadPackage;
import de.robv.android.xposed.XC_MethodHook;
import de.robv.android.xposed.XposedBridge;
import de.robv.android.xposed.callbacks.XC_LoadPackage.LoadPackageParam;
import java.io.File;
import java.lang.reflect.Method;
import java.lang.reflect.Modifier;

/** Optional Vector add-on, scoped to SmartPanel 17.0.0.244 on this ROM. */
public final class PanelGuard extends XC_MethodHook implements IXposedHookLoadPackage {
    private static final String PANEL = "com.transsion.smartpanel";
    private static final String APK = "/tr_system/app/SmartPanel/SmartPanel.apk";
    private static final String LEGACY = "/sys/class/power_supply/tran-auto-test";
    private static final String MANAGER = "com.transsion.common.temperature.TemperatureManger";
    private boolean reported;

    static void log(String message) {
        XposedBridge.log("RS4Panel 1.2: " + message);
    }

    @Override public void handleLoadPackage(LoadPackageParam app) {
        if (!PANEL.equals(app.packageName) || !PANEL.equals(app.processName)
                || app.appInfo == null || app.appInfo.uid != 1000 || !APK.equals(app.appInfo.sourceDir)
                || !"itel-S666LN".equals(Build.DEVICE) || !"000470054".equals(Build.VERSION.INCREMENTAL)
                || new File(APK).length() != 48578490L) return;

        try {
            installSensor(app.classLoader);
        } catch (ReflectiveOperationException | RuntimeException | LinkageError e) {
            log("sensor dilewati: " + e.getClass().getSimpleName());
        }
        // Optional filters must never prevent installation of the sensor guard.
        new PanelLite().install(app.classLoader);
    }

    private void installSensor(ClassLoader loader) throws ReflectiveOperationException {
        Class<?> manager = Class.forName(MANAGER, false, loader);
        Class<?> listener = Class.forName(MANAGER + "$TemperatureListener", false, loader);
        Method start = manager.getDeclaredMethod("startListenerTemperature");
        Method add = manager.getDeclaredMethod("addListener", listener);
        if (start.getReturnType() != void.class || !Modifier.isPrivate(start.getModifiers())
                || Modifier.isStatic(start.getModifiers()) || add.getReturnType() != void.class) {
            log("sensor dilewati: metode SmartPanel berbeda");
            return;
        }
        if (XposedBridge.hookMethod(start, this) != null) {
            // Only this caller can have inlined the private coroutine launcher.
            XposedBridge.deoptimizeMethod(add);
            log("siap, menunggu permintaan sensor");
        } else {
            log("sensor dilewati: Vector menolak metode");
        }
    }

    static boolean missing(String path) {
        try {
            Os.lstat(path);
            return false;
        } catch (ErrnoException e) {
            // A permission error or a temporary I/O failure is not missing hardware.
            return e.errno == OsConstants.ENOENT;
        }
    }

    @Override public void beforeHookedMethod(MethodHookParam call) {
        // This job reads only tran-auto-test/pcb_temp. Keep the original listener
        // set, remove/exit paths, charger decisions and all other reads intact.
        if (!missing(LEGACY)) return;
        call.setResult(null);
        if (!reported) {
            reported = true;
            log("tran-auto-test tidak ada, pembaca pcb_temp tidak dimulai");
        }
    }
}
