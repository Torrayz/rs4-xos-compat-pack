package id.uji.host;

import android.app.Activity;
import android.appwidget.*;
import android.content.*;
import android.graphics.*;
import android.graphics.drawable.*;
import android.os.Bundle;
import android.util.Log;
import android.view.*;
import android.widget.FrameLayout;
import java.util.Arrays;

/**
 * Throwaway: a home screen with one page of 5 x 6 places, measured like the one of
 * XOS, that shows the widgets named in "cards": kind,column,row,wide,high;...
 */
public class Host extends Activity {
    /** The launcher is searched for by the names of its views, see wg_places. */
    public static class Workspace extends FrameLayout { Workspace(Context c) { super(c); } }
    public static class CellLayout extends FrameLayout { CellLayout(Context c) { super(c); } }

    private AppWidgetHost host;
    private AppWidgetManager manager;
    private CellLayout page;

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        manager = AppWidgetManager.getInstance(this);
        host = new AppWidgetHost(this, 7) {
            @Override protected AppWidgetHostView onCreateView(Context context, int id, AppWidgetProviderInfo info) {
                // Like XOS: the slot belongs to the widget up to its edge.
                return new AppWidgetHostView(context) {
                    @Override public void setPadding(int l, int t, int r, int b) { super.setPadding(0, 0, 0, 0); }
                };
            }
        };
        host.deleteHost();
        Workspace space = new Workspace(this);
        space.setBackground(new GradientDrawable(GradientDrawable.Orientation.TL_BR, new int[]{0xff20325e, 0xff6d4a8f, 0xffd98a7a, 0xff2d5b78}));
        page = new CellLayout(this);
        FrameLayout.LayoutParams at = new FrameLayout.LayoutParams(660, 1068);
        // The second page of a real launcher starts at 780. Shown, it is in the middle.
        at.leftMargin = 30;
        at.topMargin = 142;
        space.addView(page, at);
        setContentView(space);
        fill(getIntent());
    }

    @Override protected void onNewIntent(Intent intent) { fill(intent); }
    @Override protected void onStart() { super.onStart(); host.startListening(); }
    @Override protected void onStop() { host.stopListening(); super.onStop(); }
    @Override protected void onDestroy() { host.deleteHost(); super.onDestroy(); }

    private void fill(Intent intent) {
        String cards = intent.getStringExtra("cards");
        if (cards == null) return;
        page.removeAllViews();
        for (int id : host.getAppWidgetIds()) host.deleteAppWidgetId(id);
        if (cards.length() > 1) for (String card : cards.split(";")) {
            String[] n = card.split(",");
            int x = Integer.parseInt(n[1]) * 132 + 4, y = Integer.parseInt(n[2]) * 178 + 4, w = Integer.parseInt(n[3]) * 132 - 8, h = Integer.parseInt(n[4]) * 178 - 8;
            String kind = "wide".equals(n[0]) ? "Card" : "small".equals(n[0]) ? "Card$Small" : "Card$Slim";
            int id = host.allocateAppWidgetId();
            Bundle size = new Bundle();
            for (String key : Arrays.asList(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH)) size.putInt(key, w / 2);
            for (String key : Arrays.asList(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT)) size.putInt(key, h / 2);
            boolean bound = manager.bindAppWidgetIdIfAllowed(id, new ComponentName("local.rs4.widget", "local.rs4.widget." + kind), size);
            Log.i("HostUji", card + " id=" + id + " bound=" + bound);
            if (!bound) continue;
            AppWidgetProviderInfo info = manager.getAppWidgetInfo(id);
            Log.i("HostUji", info.provider.getClassName() + " min=" + info.minWidth + "x" + info.minHeight + " resize=" + info.minResizeWidth + "x" + info.minResizeHeight);
            AppWidgetHostView view = host.createView(this, id, info);
            FrameLayout.LayoutParams at = new FrameLayout.LayoutParams(w, h);
            at.leftMargin = x;
            at.topMargin = y;
            page.addView(view, at);
        }
    }
}
