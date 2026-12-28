package android.view;

/** Compile-only. Signatures as found in the framework of XOS 17 build 000470054. */
public final class SurfaceControl {
    public boolean isValid() { return false; }
    public void release() {}
    public static class Builder {
        public Builder setName(String name) { return this; }
        public Builder setBufferSize(int w, int h) { return this; }
        public Builder setFormat(int format) { return this; }
        public Builder setHidden(boolean hidden) { return this; }
        public Builder setBLASTLayer() { return this; }
        public Builder setContainerLayer() { return this; }
        public Builder setCallsite(String where) { return this; }
        public SurfaceControl build() { return null; }
    }
    public static class Transaction {
        public Transaction setLayer(SurfaceControl s, int z) { return this; }
        public Transaction setLayerStack(SurfaceControl s, int stack) { return this; }
        public Transaction setPosition(SurfaceControl s, float x, float y) { return this; }
        public Transaction setWindowCrop(SurfaceControl s, int w, int h) { return this; }
        public Transaction setAlpha(SurfaceControl s, float alpha) { return this; }
        public Transaction setFrameRate(SurfaceControl s, float rate, int compatibility) { return this; }
        public Transaction setTrustedOverlay(SurfaceControl s, boolean trusted) { return this; }
        public Transaction setSkipScreenshot(SurfaceControl s, boolean skip) { return this; }
        public Transaction setInputWindowInfo(SurfaceControl s, InputWindowHandle handle) { return this; }
        public Transaction show(SurfaceControl s) { return this; }
        public Transaction remove(SurfaceControl s) { return this; }
        public void apply() {}
    }
}
