package de.robv.android.xposed.callbacks;

import android.content.pm.ApplicationInfo;

public abstract class XC_LoadPackage {
    public static final class LoadPackageParam {
        public String packageName, processName;
        public ApplicationInfo appInfo;
        public ClassLoader classLoader;
    }
}
