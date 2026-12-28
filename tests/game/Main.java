package id.uji.gamebaru;

import android.app.Activity;
import android.opengl.*;
import android.os.Bundle;
import android.util.Log;
import android.view.*;

/** Throwaway: an engine of its own with thread names nobody knows. */
public class Main extends Activity implements SurfaceHolder.Callback, Runnable {
    static volatile boolean alive;
    volatile Surface surface;
    volatile int wide, high;
    int downs, moves, ups, cancels;

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        SurfaceView view = new SurfaceView(this);
        view.getHolder().addCallback(this);
        setContentView(view);
    }

    @Override public void onWindowFocusChanged(boolean focus) {
        Log.i("GameUji", "fokus " + focus);
        if (focus) getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY | View.SYSTEM_UI_FLAG_FULLSCREEN
                | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION | View.SYSTEM_UI_FLAG_LAYOUT_STABLE | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION);
    }

    @Override public boolean onTouchEvent(MotionEvent e) {
        int a = e.getActionMasked();
        if (a == 0) downs++; else if (a == 1) ups++; else if (a == 2) moves++; else if (a == 3) cancels++;
        if (a != 2) Log.i("GameUji", "sentuh aksi=" + a + " y=" + (int) e.getY() + " tekan=" + downs + " gerak=" + moves + " lepas=" + ups + " batal=" + cancels);
        return true;
    }

    @Override public void surfaceCreated(SurfaceHolder h) {}
    @Override public void surfaceChanged(SurfaceHolder h, int f, int w, int t) {
        wide = w; high = t;
        Log.i("GameUji", "permukaan " + w + "x" + t);
        if (surface != null) return;
        surface = h.getSurface();
        alive = true;
        new Thread(this, "zz.gambar").start();
        load("zz.logika", 6);
        load("zz.fisika", 4);
        load("zz.santai", 0);
    }
    @Override public void surfaceDestroyed(SurfaceHolder h) { alive = false; surface = null; }

    /** Busy for so many ms out of every 14. */
    static void load(String name, final int busy) {
        new Thread(new Runnable() { public void run() {
            double x = 1;
            while (alive) {
                long until = System.nanoTime() + busy * 1000000L;
                while (System.nanoTime() < until) x = Math.sqrt(x + 1);
                try { Thread.sleep(14 - busy); } catch (InterruptedException e) { return; }
            }
        } }, name).start();
    }

    @Override public void run() {
        EGLDisplay d = EGL14.eglGetDisplay(0);
        EGL14.eglInitialize(d, new int[1], 0, new int[1], 0);
        EGLConfig[] c = new EGLConfig[1];
        EGL14.eglChooseConfig(d, new int[]{EGL14.EGL_RENDERABLE_TYPE, 4, EGL14.EGL_RED_SIZE, 8, EGL14.EGL_GREEN_SIZE, 8, EGL14.EGL_BLUE_SIZE, 8, EGL14.EGL_NONE}, 0, c, 0, 1, new int[1], 0);
        EGLContext x = EGL14.eglCreateContext(d, c[0], EGL14.EGL_NO_CONTEXT, new int[]{EGL14.EGL_CONTEXT_CLIENT_VERSION, 2, EGL14.EGL_NONE}, 0);
        EGLSurface s = EGL14.eglCreateWindowSurface(d, c[0], surface, new int[]{EGL14.EGL_NONE}, 0);
        EGL14.eglMakeCurrent(d, s, s, x);
        long n = 0;
        while (alive) {
            float p = (n % 240) / 240f;
            GLES20.glDisable(GLES20.GL_SCISSOR_TEST);
            GLES20.glClearColor(.05f, .12f + .1f * p, .2f, 1);
            GLES20.glClear(GLES20.GL_COLOR_BUFFER_BIT);
            GLES20.glEnable(GLES20.GL_SCISSOR_TEST);
            for (int i = 0; i < 9; i++) {
                GLES20.glScissor((int) (((p + i / 9f) % 1) * wide), high * i / 9, wide / 12, high / 14);
                GLES20.glClearColor(.3f + i * .07f, .75f - i * .05f, .9f, 1);
                GLES20.glClear(GLES20.GL_COLOR_BUFFER_BIT);
            }
            if (!EGL14.eglSwapBuffers(d, s)) break;
            n++;
        }
        EGL14.eglMakeCurrent(d, EGL14.EGL_NO_SURFACE, EGL14.EGL_NO_SURFACE, EGL14.EGL_NO_CONTEXT);
        EGL14.eglDestroySurface(d, s);
        EGL14.eglDestroyContext(d, x);
    }
}
