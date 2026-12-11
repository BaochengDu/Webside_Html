package com.dubaocheng.toolkit;
import android.app.Activity;
import android.graphics.Bitmap;
final class ChatPhotoLocal {
    interface Guard{boolean active();}
    interface ThumbListener{void onThumb(Bitmap b);}
    static byte[] v3LocalBytes(Activity a,String o,String t,String id,boolean mine)throws Exception{return null;}
    static void thumbnail(Activity a,String o,String t,String id,boolean m,Guard g,ThumbListener cb){}
}
