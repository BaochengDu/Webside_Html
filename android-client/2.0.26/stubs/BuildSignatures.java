package com.dubaocheng.toolkit;
import android.app.Activity;
import android.content.Context;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.TextView;
import org.json.JSONObject;
/** Compile-time signatures only, never package any of these stubs. */
class MainActivity extends Activity {
    Api api;
    boolean loggedIn(){return false;}
    int dp(int v){return v;}
    LinearLayout column(){return null;}
    TextView label(String text,int size,int color,boolean bold){return null;}
    void add(LinearLayout list,View row,int gap){}
    void v205Detail(View frame,Runnable back){}
    void v205ShowMe(){}
    void nextAbout(){}
}
class Api {
    interface Reply { void done(JSONObject object,String error); }
    String username(){return "";}
    final long subtitleCloudSession(){return 0;}
    void get(String route,Reply callback){}
    void put(String route,JSONObject body,Reply callback){}
}
class Appearance {
    static Context wrap(Context ctx){return ctx;}
    static int color(Context ctx,int color){return color;}
    static View header(MainActivity a,String title,boolean back,String action,Runnable callback){return null;}
}
