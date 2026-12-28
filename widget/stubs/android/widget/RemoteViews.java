package android.widget;
import android.app.PendingIntent;
import android.graphics.Bitmap;
/** Only what the widget uses. Some of it is newer than the SDK it is built with. */
public class RemoteViews {
    public static final int MARGIN_LEFT = 0, MARGIN_TOP = 1;
    public RemoteViews(String packageName, int layoutId) {}
    public void setImageViewBitmap(int viewId, Bitmap bitmap) {}
    public void setOnClickPendingIntent(int viewId, PendingIntent intent) {}
    public void setViewVisibility(int viewId, int visibility) {}
    public void setContentDescription(int viewId, CharSequence text) {}
    public void setViewLayoutMargin(int viewId, int type, float value, int units) {}
    public void setViewLayoutWidth(int viewId, float width, int units) {}
    public void setViewLayoutHeight(int viewId, float height, int units) {}
}
