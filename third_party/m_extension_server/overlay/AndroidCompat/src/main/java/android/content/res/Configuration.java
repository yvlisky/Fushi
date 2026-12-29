package android.content.res;

public class Configuration {
    public int orientation;
    public int screenWidthDp;
    public int screenHeightDp;
    public float fontScale = 1f;

    public Configuration() {
    }

    public Configuration(Configuration other) {
        if (other != null) {
            orientation = other.orientation;
            screenWidthDp = other.screenWidthDp;
            screenHeightDp = other.screenHeightDp;
            fontScale = other.fontScale;
        }
    }
}
