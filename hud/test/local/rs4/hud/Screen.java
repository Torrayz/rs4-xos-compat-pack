package local.rs4.hud;

import android.content.ContextWrapper;
import android.graphics.Bitmap;
import android.graphics.PixelFormat;
import android.hardware.display.DisplayManagerGlobal;
import android.hardware.display.VirtualDisplay;
import android.hardware.display.VirtualDisplayConfig;
import android.media.Image;
import android.media.ImageReader;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import java.io.File;
import java.io.FileOutputStream;
import java.io.FileWriter;
import java.io.IOException;
import java.util.List;

/**
 * A private display for tests, so nothing appears on the real one:
 * Screen WIDTH HEIGHT DPI FOLDER. Writes its number to FOLDER/id, saves a PNG
 * to the path found in FOLDER/shot and ends with FOLDER/quit or after 15 minutes.
 */
public final class Screen implements Runnable, ImageReader.OnImageAvailableListener {
    /** Public, own content, touch, trusted, always unlocked, own focus; never rotated. */
    private static final int FLAGS = 1 | 2 | 8 | 64 | 256 | 1024 | 2048 | 4096 | 8192 | 16384;
    private final Handler handler = new Handler(Looper.myLooper());
    private final long end = SystemClock.elapsedRealtime() + 900000;
    private final int width, height;
    private final File folder;
    private Bitmap last;

    private Screen(int width, int height, File folder) {
        this.width = width;
        this.height = height;
        this.folder = folder;
    }

    public static void main(String[] args) throws IOException {
        Looper.prepareMainLooper();
        Screen screen = new Screen(Integer.parseInt(args[0]), Integer.parseInt(args[1]), new File(args[3]));
        ImageReader reader = ImageReader.newInstance(screen.width, screen.height, PixelFormat.RGBA_8888, 3);
        reader.setOnImageAvailableListener(screen, screen.handler);
        ContextWrapper context = new ContextWrapper(null) {
            @Override public String getPackageName() {
                return "com.android.shell";
            }
        };
        VirtualDisplay display = DisplayManagerGlobal.getInstance().createVirtualDisplay(context, null, new VirtualDisplayConfig.Builder("rs4-test",
                screen.width, screen.height, Integer.parseInt(args[2])).setFlags(FLAGS).setSurface(reader.getSurface()).build(), null, null);
        try (FileWriter out = new FileWriter(new File(screen.folder, "id"))) {
            out.write(display.getDisplay().getDisplayId() + "\n");
        }
        screen.run();
        Looper.loop();
    }

    @Override public void onImageAvailable(ImageReader reader) {
        Image image = reader.acquireLatestImage();
        if (image == null) return;
        Image.Plane plane = image.getPlanes()[0];
        Bitmap all = Bitmap.createBitmap(plane.getRowStride() / 4, height, Bitmap.Config.ARGB_8888);
        all.copyPixelsFromBuffer(plane.getBuffer());
        image.close();
        last = all;
    }

    @Override public void run() {
        if (new File(folder, "quit").exists() || SystemClock.elapsedRealtime() > end) System.exit(0);
        File shot = new File(folder, "shot");
        List<String> path = Config.lines(shot);
        if (!path.isEmpty() && last != null) {
            try (FileOutputStream out = new FileOutputStream(path.get(0))) {
                Bitmap.createBitmap(last, 0, 0, width, height).compress(Bitmap.CompressFormat.PNG, 100, out);
            } catch (IOException error) {
                System.out.println(error);
            }
            shot.delete();
        }
        handler.postDelayed(this, 80);
    }
}
