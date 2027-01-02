package local.rs4.driverprobe;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.pm.ApplicationInfo;
import android.content.pm.PackageManager;
import android.os.Bundle;
import android.os.Looper;
import android.opengl.GLES20;
import java.lang.reflect.Method;
import java.nio.ByteBuffer;
import javax.microedition.khronos.egl.*;

// Same offscreen GPU check with two entry points. app_process uses a synthetic
// settings Bundle. In the test APK, only Android itself selects the driver.
// Neither the APK nor this class is included in the module.
public final class DriverCheck extends BroadcastReceiver {
    @Override public void onReceive(Context context, Intent intent) {
        String info = draw();
        setResult(1, (info.contains("ANGLE") ? "angle" : "native") + " pid=" +
                android.os.Process.myPid() + " " + info, null);
    }

    public static void main(String[] argv) throws Exception {
        if (Looper.myLooper() == null) Looper.prepareMainLooper();
        Class<?> at = Class.forName("android.app.ActivityThread");
        Object thread = at.getMethod("systemMain").invoke(null);
        Context context = (Context) at.getMethod("getSystemContext").invoke(thread);
        Class<?> graphics = Class.forName("android.os.GraphicsEnvironment");
        Object env = graphics.getMethod("getInstance").invoke(null);
        Method setup = graphics.getDeclaredMethod("setupAngle", Context.class, Bundle.class,
                PackageManager.class, String.class, ApplicationInfo.class);
        setup.setAccessible(true);
        Bundle core = new Bundle();
        core.putString("angle_gl_driver_selection_pkgs", "local.rs4.first,local.rs4.probe,local.rs4.last");
        core.putString("angle_gl_driver_selection_values", "angle," + argv[0] + ",native");
        boolean angle = (Boolean) setup.invoke(env, context, core, context.getPackageManager(),
                "local.rs4.probe", new ApplicationInfo());
        System.out.println("Requested: " + argv[0] + " Android ANGLE: " + angle);
        String info = draw();
        System.out.println(info);
        if (angle != info.contains("ANGLE") || (!argv[0].equals("default") && angle != argv[0].equals("angle")))
            throw new AssertionError("renderer");
        System.exit(0);
    }

    private static String draw() {
        EGL10 egl = (EGL10) EGLContext.getEGL();
        EGLDisplay d = egl.eglGetDisplay(EGL10.EGL_DEFAULT_DISPLAY);
        if (!egl.eglInitialize(d, new int[2])) throw new AssertionError("initialize " + egl.eglGetError());
        int[] config = { EGL10.EGL_SURFACE_TYPE, EGL10.EGL_PBUFFER_BIT, 0x3040, 4,
            EGL10.EGL_RED_SIZE, 8, EGL10.EGL_GREEN_SIZE, 8, EGL10.EGL_BLUE_SIZE, 8, EGL10.EGL_NONE };
        EGLConfig[] cs = new EGLConfig[1];
        int[] count = new int[1];
        if (!egl.eglChooseConfig(d, config, cs, 1, count) || count[0] < 1) throw new AssertionError("config");
        EGLContext c = egl.eglCreateContext(d, cs[0], EGL10.EGL_NO_CONTEXT, new int[]{0x3098,2,EGL10.EGL_NONE});
        EGLSurface s = egl.eglCreatePbufferSurface(d, cs[0], new int[]{EGL10.EGL_WIDTH,4,EGL10.EGL_HEIGHT,4,EGL10.EGL_NONE});
        if (!egl.eglMakeCurrent(d,s,s,c)) throw new AssertionError("context " + egl.eglGetError());
        String renderer = GLES20.glGetString(GLES20.GL_RENDERER);
        String info = renderer + " / " + GLES20.glGetString(GLES20.GL_VERSION);
        GLES20.glClearColor(1,0,1,1);
        GLES20.glClear(GLES20.GL_COLOR_BUFFER_BIT);
        ByteBuffer pixel = ByteBuffer.allocateDirect(4);
        GLES20.glReadPixels(1,1,1,1,GLES20.GL_RGBA,GLES20.GL_UNSIGNED_BYTE,pixel);
        int rgba = pixel.getInt(0);
        int error = GLES20.glGetError();
        egl.eglMakeCurrent(d,EGL10.EGL_NO_SURFACE,EGL10.EGL_NO_SURFACE,EGL10.EGL_NO_CONTEXT);
        egl.eglDestroySurface(d,s);
        egl.eglDestroyContext(d,c);
        egl.eglTerminate(d);
        info += " pixel=" + Integer.toHexString(rgba) + " error=" + error;
        if (error != GLES20.GL_NO_ERROR || rgba != 0xff00ffff || !renderer.contains("Mali") ||
                (renderer.contains("ANGLE") && !renderer.contains("Vulkan"))) throw new AssertionError(info);
        return info;
    }
}
