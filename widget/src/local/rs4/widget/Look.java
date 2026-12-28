package local.rs4.widget;

import android.graphics.Bitmap;
import android.graphics.Color;

/** The colours of the dashboard, worked out from the three that the module sends. */
final class Look {
    static final int TEXT = 0xffffffff, SOFT = 0xccffffff, GOOD = 0xff6be3a4, WARM = 0xffffc65c, HOT = 0xffff8178;

    /** Light tones for lines and icons, deep ones for areas under white text. */
    final int one, two, deep1, deep2, night1, night2, base;
    /** A few blurred pixels of the wallpaper, or null for a plain card. */
    final Bitmap glass;

    /** colors: accent, second accent and background as rrggbb-rrggbb-rrggbb. */
    Look(String colors, Bitmap glass) {
        int[] c = {0xffa5adff, 0xffee9aff, 0xff10131f};
        String[] parts = colors == null ? new String[0] : colors.split("-");
        if (parts.length == 3) try {
            for (int i = 0; i < 3; i++) c[i] = 0xff000000 | Integer.parseInt(parts[i], 16);
        } catch (NumberFormatException ignored) {
        }
        one = c[0];
        two = c[1];
        base = c[2];
        deep1 = tone(one, .60f, 1.32f);
        deep2 = tone(two, .54f, 1.35f);
        night1 = tone(one, .34f, .95f);
        night2 = tone(one, .24f, .7f);
        this.glass = glass;
    }

    static int fade(int color, float alpha) {
        return Color.argb(Math.round(Color.alpha(color) * alpha), Color.red(color), Color.green(color), Color.blue(color));
    }

    static int level(float value, int warm, int hot) {
        return value >= hot ? HOT : value >= warm ? WARM : GOOD;
    }

    /** The same hue at another lightness, in OKLCH like the page of the module. */
    static int tone(int color, float light, float strength) {
        double r = linear(Color.red(color)), g = linear(Color.green(color)), b = linear(Color.blue(color));
        double l = Math.cbrt(.4122214708 * r + .5363325363 * g + .0514459929 * b);
        double m = Math.cbrt(.2119034982 * r + .6806995451 * g + .1073969566 * b);
        double s = Math.cbrt(.0883024619 * r + .2817188376 * g + .6299787005 * b);
        double a = (1.9779984951 * l - 2.4285922050 * m + .4505937099 * s) * strength;
        double q = (.0259040371 * l + .7827717662 * m - .8086757660 * s) * strength;
        l = cube(light + .3963377774 * a + .2158037573 * q);
        m = cube(light - .1055613458 * a - .0638541728 * q);
        s = cube(light - .0894841775 * a - 1.291485548 * q);
        return Color.rgb(plain(4.0767416621 * l - 3.3077115913 * m + .2309699292 * s),
                plain(-1.2684380046 * l + 2.6097574011 * m - .3413193965 * s), plain(-.0041960863 * l - .7034186147 * m + 1.707614701 * s));
    }

    private static double cube(double v) {
        return v * v * v;
    }

    private static double linear(int part) {
        double v = part / 255.0;
        return v <= .04045 ? v / 12.92 : Math.pow((v + .055) / 1.055, 2.4);
    }

    private static int plain(double v) {
        v = Math.max(0, Math.min(1, v));
        return (int) Math.round(255 * (v <= .0031308 ? 12.92 * v : 1.055 * Math.pow(v, 1 / 2.4) - .055));
    }
}
