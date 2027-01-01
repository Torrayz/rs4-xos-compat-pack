package de.robv.android.xposed;

import java.lang.reflect.Member;
import java.util.HashMap;
import java.util.Map;

/** Build/test only. The APK uses the bridge provided by Vector. */
public final class XposedBridge {
    public static final Map<Member, XC_MethodHook> hooks = new HashMap<>();
    public static Member caller;
    public static int messages;
    public static void deoptimizeMethod(Member method) { caller = method; }
    public static void log(String message) { messages++; System.out.println("fixture: " + message); }
    public static XC_MethodHook.Unhook hookMethod(Member method, XC_MethodHook hook) {
        if (hooks.put(method, hook) != null) throw new AssertionError("Duplicate hook: " + method);
        return hook.new Unhook(method);
    }
}
