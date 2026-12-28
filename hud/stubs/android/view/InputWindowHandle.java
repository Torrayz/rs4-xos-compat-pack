package android.view;
public final class InputWindowHandle {
    public InputWindowHandle(InputApplicationHandle app, int displayId) {}
    public android.os.IBinder token;
    public String name, packageName;
    public int layoutParamsType, ownerPid, ownerUid, inputConfig;
    public long dispatchingTimeoutMillis;
    public float scaleFactor;
    public final android.graphics.Region touchableRegion = null;
}
