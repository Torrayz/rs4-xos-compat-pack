package local.rs4.widget;

import android.graphics.Canvas;
import android.graphics.Paint;
import android.graphics.Path;
import java.util.HashMap;
import java.util.Map;

/** 24 x 24 outlines, the drawings of the WebUI with their arcs turned into curves. */
final class Icons {
    static final String OVERLAY = "M5.5 5L18.5 5C20.43 5 22 6.57 22 8.5L22 15.5C22 17.43 20.43 19 18.5 19L5.5 19C3.57 19 2 17.43 2 15.5L2 8.5C2 6.57 3.57 5 5.5 5ZM6 9.5L11 9.5L11 13L6 13ZM15 9.5L18 9.5";
    static final String LOCK = "M8 10.5L16 10.5C17.66 10.5 19 11.84 19 13.5L19 17.5C19 19.16 17.66 20.5 16 20.5L8 20.5C6.34 20.5 5 19.16 5 17.5L5 13.5C5 11.84 6.34 10.5 8 10.5ZM8 10.5L8 7.5C8 5.29 9.79 3.5 12 3.5C14.21 3.5 16 5.29 16 7.5L16 10.5M12 14.5L12 17";
    static final String BOLT = "M14 2L4 14L11 14L10 22L20 10L13 10Z";
    static final String BROOM = "M14 4L20 10M11 7L17 13L12 20L4 20L3 17L11 7ZM8 20L11 15";
    static final String HEAT = "M9 13L9 5C9 3.34 10.34 2 12 2C13.66 2 15 3.34 15 5L15 13C16.72 14.29 17.42 16.54 16.74 18.58C16.06 20.62 14.15 22 12 22C9.85 22 7.94 20.62 7.26 18.58C6.58 16.54 7.28 14.29 9 13ZM12 9L12 17M18 8L20 8M18 4L20 4";
    static final String CHIP = "M8 5L16 5C17.66 5 19 6.34 19 8L19 16C19 17.66 17.66 19 16 19L8 19C6.34 19 5 17.66 5 16L5 8C5 6.34 6.34 5 8 5ZM9 9L15 9L15 15L9 15ZM9 2L9 5M15 2L15 5M9 19L9 22M15 19L15 22M2 9L5 9M2 15L5 15M19 9L22 9M19 15L22 15";
    static final String RAM = "M4.5 6.5L19.5 6.5C20.6 6.5 21.5 7.4 21.5 8.5L21.5 13.5C21.5 14.6 20.6 15.5 19.5 15.5L4.5 15.5C3.4 15.5 2.5 14.6 2.5 13.5L2.5 8.5C2.5 7.4 3.4 6.5 4.5 6.5ZM7 15.5L7 18.5M12 15.5L12 18.5M17 15.5L17 18.5M7 10L7 12M12 10L12 12M17 10L17 12";
    static final String GAME = "M8 5L16 5C19 5 20 6.7 20.5 9L22 16C22.5 19.2 19.6 20.5 17.6 18.4L15 15.5L9 15.5L6.4 18.4C4.4 20.5 1.5 19.2 2 16L3.5 9C4 6.7 5 5 8 5ZM6 10.3L10 10.3M8 8.3L8 12.3M15 11.3L15.1 11.3M17.2 9.2L17.3 9.2";
    static final String NOTE = "M12 3C16.97 3 21 7.03 21 12C21 16.97 16.97 21 12 21C7.03 21 3 16.97 3 12C3 7.03 7.03 3 12 3ZM12 7.5L12 12.7M12 16.2L12.05 16.2";
    static final String CHECK = "M5 12.5L9.5 17L19 7.5";

    private static final Map<String, Path> READY = new HashMap<>();

    private Icons() {
    }

    /** x, y: the middle. The paint brings colour, strokes and round ends. */
    static void draw(Canvas canvas, String data, float x, float y, float size, Paint line) {
        Path path = READY.get(data);
        if (path == null) READY.put(data, path = read(data));
        float scale = size / 24, width = line.getStrokeWidth();
        line.setStrokeWidth(width / scale);
        canvas.save();
        canvas.translate(x - size / 2, y - size / 2);
        canvas.scale(scale, scale);
        canvas.drawPath(path, line);
        canvas.restore();
        line.setStrokeWidth(width);
    }

    /** Only M, L, C and Z with absolute numbers. */
    static Path read(String data) {
        Path path = new Path();
        int at = 0;
        while (at < data.length()) {
            char what = data.charAt(at++);
            int end = at;
            while (end < data.length() && "MLCZ".indexOf(data.charAt(end)) < 0) end++;
            if (what == 'Z') {
                path.close();
                continue;
            }
            String[] n = data.substring(at, end).split(" ");
            if (what == 'M') path.moveTo(Float.parseFloat(n[0]), Float.parseFloat(n[1]));
            else if (what == 'L') path.lineTo(Float.parseFloat(n[0]), Float.parseFloat(n[1]));
            else path.cubicTo(Float.parseFloat(n[0]), Float.parseFloat(n[1]), Float.parseFloat(n[2]), Float.parseFloat(n[3]), Float.parseFloat(n[4]), Float.parseFloat(n[5]));
            at = end;
        }
        return path;
    }
}
