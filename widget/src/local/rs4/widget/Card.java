package local.rs4.widget;

import android.appwidget.AppWidgetManager;
import android.appwidget.AppWidgetProvider;
import android.content.Context;
import android.os.Bundle;

/** The widget as the launcher knows it. All sizes draw the same card, each kind only starts with another one. */
public class Card extends AppWidgetProvider {
    public static final class Small extends Card {
    }

    public static final class Slim extends Card {
    }

    /** Added, or the phone has just started: draw what is known and ask the module for the rest. */
    @Override public void onUpdate(Context context, AppWidgetManager manager, int[] ids) {
        Board board = Board.of(context);
        board.paint(true);
        board.ask("hello");
    }

    @Override public void onAppWidgetOptionsChanged(Context context, AppWidgetManager manager, int id, Bundle options) {
        onUpdate(context, manager, new int[]{id});
    }

    @Override public void onDeleted(Context context, int[] ids) {
        Board board = Board.of(context);
        board.forget(ids);
        board.ask("hello");
    }
}
