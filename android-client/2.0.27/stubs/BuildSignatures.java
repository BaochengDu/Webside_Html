package com.dubaocheng.toolkit;

import android.app.Activity;
import android.content.Context;
import android.widget.TextView;
import org.json.JSONObject;
/** Signatures for compiling the patch. Never package these stubs. */
class MainActivity extends Activity {
 Api api;
 boolean loggedIn(){return false;}
 int dp(int value){return value;}
 TextView label(String value,int size,int ink,boolean strong){return null;}
 JSONObject v205CachedProfile(){return null;}
}
class Api {
 interface Reply { void done(JSONObject data,String error); }
 String username(){return "";}
 final long subtitleCloudSession(){return 0;}
 void put(String endpoint,JSONObject data,Reply reply){}
}
class Appearance {
 static int color(Context ctx,int value){return value;}
}
