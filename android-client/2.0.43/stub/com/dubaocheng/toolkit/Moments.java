package com.dubaocheng.toolkit;
import android.widget.*;
import org.json.JSONArray;
class Moments {
    static final class Screen {
        LinearLayout list,rows;
        TextView older;
        String parent;
        JSONArray items;
        MomentCache.Cursor next;
        boolean busy;
    }
    boolean progressActive(Screen s){throw new AssertionError("compile-only");}
    void progressPaint(Screen s){throw new AssertionError("compile-only");}
    void progressOlder(Screen s){throw new AssertionError("compile-only");}
    void progressStore(Screen s){throw new AssertionError("compile-only");}
}
