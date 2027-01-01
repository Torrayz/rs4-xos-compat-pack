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
        String action = news.getAction();
        if ("local.rs4.widget.OPEN_FAILED".equals(action)) {
            String reason = news.getIntExtra("why", 1) == 2 ?
                    "Manager ReSukiSU atau KernelSU tidak ditemukan." : "Manager gagal membuka dashboard RS4.";
            Journal.add(context, "E", reason);
            Open.failed(news.getStringExtra("ticket"));
            return;
        }
        if (Journal.LOG.equals(action) || Journal.CLEAR.equals(action)) {
            // Explicit, ordered request from the module. Do not redraw the widget.
            if (!isOrderedBroadcast()) return;
            try {
                boolean clear = Journal.CLEAR.equals(action);
                if (clear && !Journal.clear(context)) return;
                setResult(1, "RS4:" + (clear ? "" : Journal.read(context)), null);
            } catch (RuntimeException unavailable) {
                setResultCode(0);
            }
            return;
        }
        Board board = Board.of(context);
        board.accept(news);
        int count = board.paint(false);
        if (isOrderedBroadcast()) setResultCode(count + 1);
    }
}
