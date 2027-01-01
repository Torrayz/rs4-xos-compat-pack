package de.robv.android.xposed;

import java.lang.reflect.Member;

public abstract class XC_MethodHook {
    public final class Unhook {
        private final Member method;
        public Unhook(Member method) { this.method = method; }
        public void unhook() { XposedBridge.hooks.remove(method); }
    }
    public static final class MethodHookParam {
        public Object[] args = new Object[0];
        public boolean skipped;
        public Object result;
        public Throwable error;
        public boolean hasThrowable() { return error != null; }
        public Object getResult() { return result; }
        public void setResult(Object value) { result = value; skipped = true; }
    }
    public void beforeHookedMethod(MethodHookParam call) throws Throwable {}
    public void afterHookedMethod(MethodHookParam call) throws Throwable {}
}
