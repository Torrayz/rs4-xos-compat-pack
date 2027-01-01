package android.content;
public interface IContentService {
    void notifyChange(android.net.Uri[] uris, android.database.IContentObserver observer,
            boolean self, int flags, int user, int targetSdk, String pkg) throws android.os.RemoteException;
    abstract class Stub { public static IContentService asInterface(android.os.IBinder b) { return null; } }
}
