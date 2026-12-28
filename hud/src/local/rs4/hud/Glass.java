package local.rs4.hud;

import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.graphics.RectF;
import android.util.Base64;
import java.io.ByteArrayOutputStream;

/**
 * The wallpaper as frosted glass for the widget: Glass FILE WIDTH HEIGHT prints a
 * picture a sixteenth of the screen wide, already blurred. The widget itself never
 * gets to see the wallpaper, it has no permission for that.
 */
public final class Glass {
    static final int STEP = 16;

    private Glass() {
    }

    public static void main(String[] args) {
        int code = 1;
        try {
            Bitmap small = shrink(args[0], Integer.parseInt(args[1]) / STEP, Integer.parseInt(args[2]) / STEP);
            if (small != null) {
                blur(small);
                ByteArrayOutputStream out = new ByteArrayOutputStream();
                // By name: newer than the SDK this is built with.
                small.compress(Bitmap.CompressFormat.valueOf("WEBP_LOSSLESS"), 100, out);
                System.out.println(Base64.encodeToString(out.toByteArray(), Base64.NO_WRAP));
                code = 0;
            }
        } catch (Exception | OutOfMemoryError error) {
            System.out.println("Glass: " + error);
        }
        System.exit(code);
    }

    /** Fills the screen from the middle, the way Android shows a wallpaper. */
    static Bitmap shrink(String file, int w, int h) {
        BitmapFactory.Options how = new BitmapFactory.Options();
        how.inJustDecodeBounds = true;
        BitmapFactory.decodeFile(file, how);
        if (how.outWidth <= 0 || how.outHeight <= 0 || w < 8 || h < 8) return null;
        how.inSampleSize = Math.max(1, Integer.highestOneBit(Math.min(how.outWidth / w, how.outHeight / h) / 2));
        how.inJustDecodeBounds = false;
        Bitmap full = BitmapFactory.decodeFile(file, how);
        if (full == null) return null;
        // Halve it until the last step is a small one, so that no pixel is skipped.
        while (full.getWidth() > w * 2 && full.getHeight() > h * 2) full = Bitmap.createScaledBitmap(full, full.getWidth() / 2, full.getHeight() / 2, true);
        Bitmap small = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888);
        float scale = Math.max(w / (float) full.getWidth(), h / (float) full.getHeight());
        float x = (w - full.getWidth() * scale) / 2, y = (h - full.getHeight() * scale) / 2;
        new Canvas(small).drawBitmap(full, null, new RectF(x, y, x + full.getWidth() * scale, y + full.getHeight() * scale), new Paint(Paint.FILTER_BITMAP_FLAG));
        return small;
    }

    /** Three passes of a plain average come close to a Gaussian blur. */
    static void blur(Bitmap map) {
        int w = map.getWidth(), h = map.getHeight();
        int[] from = new int[w * h], to = new int[w * h];
        map.getPixels(from, 0, w, 0, 0, w, h);
        for (int pass = 0; pass < 6; pass++) {
            boolean across = pass % 2 == 0;
            int length = across ? w : h, rows = across ? h : w, step = across ? 1 : w, jump = across ? w : 1;
            for (int row = 0; row < rows; row++) for (int i = 0; i < length; i++) {
                int r = 0, g = 0, b = 0;
                for (int k = -2; k <= 2; k++) {
                    int c = from[row * jump + Math.max(0, Math.min(length - 1, i + k)) * step];
                    r += c >> 16 & 255;
                    g += c >> 8 & 255;
                    b += c & 255;
                }
                to[row * jump + i * step] = 0xff000000 | (r + 2) / 5 << 16 | (g + 2) / 5 << 8 | (b + 2) / 5;
            }
            int[] swap = from;
            from = to;
            to = swap;
        }
        map.setPixels(from, 0, w, 0, 0, w, h);
    }
}
