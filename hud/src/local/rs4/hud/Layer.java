package local.rs4.hud;

import android.graphics.Canvas;
import android.graphics.PixelFormat;
import android.graphics.PorterDuff;
import android.os.Binder;
import android.os.IBinder;
import android.os.Looper;
import android.os.Parcel;
import android.os.RemoteException;
import android.os.ServiceManager;
import android.view.InputApplicationHandle;
import android.view.InputChannel;
import android.view.InputEvent;
import android.view.InputEventReceiver;
import android.view.InputWindowHandle;
import android.view.MotionEvent;
import android.view.Surface;
import android.view.SurfaceControl;

/**
 * One SurfaceFlinger layer above everything, drawn by the CPU. There is no
 * window, no activity and no GPU context: the display hardware puts the small
 * picture on top of the game. Moving and fading never redraws it.
 */
final class Layer {
    interface Client {
        void paint(Canvas canvas);
        /** x and y are relative to the layer, rawX and rawY to the screen. time: when it happened, as in uptimeMillis(). */
        void touch(int action, float x, float y, float rawX, float rawY, long time);
    }

    /** What a layer does with touches: let them pass, take them, take and hear about others, only look on. */
    static final int PASS = 0, TAKE = 1, WATCH = 2, SPY = 3;

    private static final int NOT_FOCUSABLE = 4, TRUSTED_OVERLAY = 256, WATCH_OUTSIDE = 512, SPYING = 16384;
    private static final int NO_VOTE = 101;
    private static final int TOP = 2000000000;
    /** The phone's own screen. The tests use a virtual one. */
    static final int DISPLAY = Integer.getInteger("rs4.display", 0);

    final int width, height;
    float x, y, alpha;
    private final Client client;
    private final SurfaceControl control;
    private final Surface surface;
    private InputEventReceiver receiver;

    Layer(String name, int stack, int width, int height, boolean capture, int touch, Client client) {
        this.width = width;
        this.height = height;
        this.client = client;
        SurfaceControl.Builder builder = new SurfaceControl.Builder().setName(name).setCallsite("rs4-hud").setHidden(true);
        // A layer that only looks on has no picture, so it needs no memory for one.
        control = (touch == SPY ? builder.setContainerLayer() : builder.setBLASTLayer().setBufferSize(width, height).setFormat(PixelFormat.TRANSLUCENT)).build();
        surface = touch == SPY ? null : new Surface(control);
        SurfaceControl.Transaction setup = new SurfaceControl.Transaction();
        // The picture is a child layer: without a crop this one has no size, and
        // InputDispatcher would never find it under a finger.
        setup.setLayerStack(control, stack).setLayer(control, TOP).setAlpha(control, 0).setWindowCrop(control, width, height)
                // Never ask for a refresh rate: that is the game's choice.
                .setFrameRate(control, 0, NO_VOTE)
                .setTrustedOverlay(control, true).setSkipScreenshot(control, !capture);
        InputWindowHandle handle = touch == PASS ? null : listen(name, touch);
        if (handle != null) setup.setInputWindowInfo(control, handle);
        setup.show(control).apply();
    }

    /**
     * A layer that looks on must also be marked as trusted, or InputDispatcher
     * takes the whole system down. Never rely on remembered numbers for that:
     * only where this Android has exactly these two is it used at all.
     */
    static boolean canSpy() {
        try {
            Class<?> flags = Class.forName("android.os.InputConfig");
            return flags.getField("SPY").getInt(null) == SPYING && flags.getField("TRUSTED_OVERLAY").getInt(null) == TRUSTED_OVERLAY;
        } catch (ReflectiveOperationException | RuntimeException error) {
            return false;
        }
    }

    /** Whether touches arrive. */
    boolean listening() {
        return receiver != null;
    }

    /** InputDispatcher hands out channels to root through its native service. */
    private InputWindowHandle listen(String name, int touch) {
        IBinder flinger = ServiceManager.getService("inputflinger");
        if (flinger == null) return null;
        Parcel data = Parcel.obtain(), reply = Parcel.obtain();
        InputChannel channel;
        try {
            data.writeInterfaceToken("android.os.IInputFlinger");
            data.writeString(name);
            if (!flinger.transact(1, data, reply, 0)) return null;
            reply.readException();
            channel = new InputChannel();
            channel.readFromParcel(reply);
        } catch (RemoteException error) {
            return null;
        } finally {
            data.recycle();
            reply.recycle();
        }
        // Read first: the receiver takes the channel over and leaves it empty.
        IBinder token = channel.getToken();
        if (token == null) return null;
        receiver = new InputEventReceiver(channel, Looper.myLooper()) {
            @Override public void onInputEvent(InputEvent event) {
                try {
                    if (event instanceof MotionEvent) {
                        MotionEvent motion = (MotionEvent) event;
                        client.touch(motion.getActionMasked(), motion.getX(), motion.getY(), motion.getRawX(), motion.getRawY(), motion.getEventTime());
                    }
                } finally {
                    finishInputEvent(event, true);
                }
            }
        };
        InputWindowHandle handle = new InputWindowHandle(new InputApplicationHandle(new Binder(), name, 5000), DISPLAY);
        handle.token = token;
        handle.name = name;
        handle.packageName = "local.rs4.hud";
        handle.ownerPid = android.os.Process.myPid();
        handle.ownerUid = android.os.Process.myUid();
        handle.layoutParamsType = 2015;
        handle.dispatchingTimeoutMillis = 5000;
        handle.scaleFactor = 1;
        handle.inputConfig = NOT_FOCUSABLE | TRUSTED_OVERLAY | (touch == WATCH ? WATCH_OUTSIDE : touch == SPY ? SPYING : 0);
        handle.touchableRegion.set(0, 0, width, height);
        return handle;
    }

    void draw() {
        Canvas canvas = surface.lockCanvas(null);
        if (canvas == null) return;
        try {
            canvas.drawColor(0, PorterDuff.Mode.CLEAR);
            client.paint(canvas);
        } finally {
            surface.unlockCanvasAndPost(canvas);
        }
    }

    void place(float x, float y, float alpha) {
        this.x = x;
        this.y = y;
        this.alpha = alpha;
        new SurfaceControl.Transaction().setPosition(control, Math.round(x), Math.round(y)).setAlpha(control, alpha).apply();
    }

    void close() {
        if (receiver != null) receiver.dispose();
        receiver = null;
        new SurfaceControl.Transaction().remove(control).apply();
        if (surface != null) surface.release();
    }
}
