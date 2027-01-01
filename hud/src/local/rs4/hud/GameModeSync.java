package local.rs4.hud;

import android.content.IContentService;
import android.net.Uri;
import android.os.Build;
import android.os.ServiceManager;
import android.provider.Settings;
import java.io.BufferedReader;
import java.io.FileReader;
import java.io.IOException;

/** One headless notification. Observers read the current choice, never a value from the worker. */
public final class GameModeSync {
    private GameModeSync() { }

    private static String line(String path) throws IOException {
        try (BufferedReader reader = new BufferedReader(new FileReader(path))) {
            return reader.readLine();
        }
    }

    public static void main(String[] args) throws android.os.RemoteException {
        if (args.length != 1 || !args[0].matches("[1-9][0-9]*")) return;
        IContentService service = IContentService.Stub.asInterface(ServiceManager.getService("content"));
        Uri uri = Settings.Secure.getUriFor("transsion_game_function_mode");
        // The game can leave while app_process starts. The worker removes
        // its session record on exit; never replay a choice for another game.
        try {
            String game = line("/dev/rs4-ml-focus/game");
            if (game == null || !game.contains(" com.mobile.legends " + args[0] + " ")
                    || !"/top-app".equals(line("/proc/" + args[0] + "/cpuset"))) return;
        } catch (IOException gone) {
            return;
        }
        // User 0, no network sync. A successful call does not prove TranUSF handled it.
        service.notifyChange(new Uri[] { uri }, null, false, 0, 0, Build.VERSION.SDK_INT, null);
    }
}
