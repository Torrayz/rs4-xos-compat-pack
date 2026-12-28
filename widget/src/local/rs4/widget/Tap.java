package local.rs4.widget;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

/** A finger on one of the places of the card. */
public final class Tap extends BroadcastReceiver {
    @Override public void onReceive(Context context, Intent tap) {
        String name = tap.getAction();
        if (name != null) Board.of(context).tap(name);
    }
}
