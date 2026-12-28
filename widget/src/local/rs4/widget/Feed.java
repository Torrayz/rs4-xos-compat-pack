package local.rs4.widget;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

/**
 * News from the module. Not exported: besides this app only root and Android can
 * reach it. The answer is one more than the number of widgets on the home screen,
 * so the module can stop when there is none.
 */
public final class Feed extends BroadcastReceiver {
    @Override public void onReceive(Context context, Intent news) {
        Board board = Board.of(context);
        board.accept(news);
        int count = board.paint(false);
        if (isOrderedBroadcast()) setResultCode(count + 1);
    }
}
