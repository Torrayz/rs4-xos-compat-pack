package android.graphics;
import java.io.OutputStream;
/** Only what the widget and its gallery use. asShared() is newer than the SDK it is built with. */
public final class Bitmap {
    public enum Config { ARGB_8888, RGBA_F16 }
    public enum CompressFormat { PNG, WEBP }
    private Bitmap() {}
    public static Bitmap createBitmap(int width, int height, Config config) { return null; }
    public static Bitmap createScaledBitmap(Bitmap from, int width, int height, boolean smooth) { return null; }
    public boolean compress(CompressFormat format, int quality, OutputStream to) { return false; }
    public Bitmap asShared() { return this; }
    public int getWidth() { return 0; }
    public int getHeight() { return 0; }
    public void recycle() {}
}
