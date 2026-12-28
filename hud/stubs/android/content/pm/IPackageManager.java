package android.content.pm;
public interface IPackageManager {
    ApplicationInfo getApplicationInfo(String name, long flags, int user) throws android.os.RemoteException;
    abstract class Stub { public static IPackageManager asInterface(android.os.IBinder b) { return null; } }
}
