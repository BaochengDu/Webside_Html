package com.dubaocheng.toolkit;
import android.app.Activity;
import android.widget.TextView;
import org.json.JSONObject;
class MainActivity extends Activity {
 Api api;
 boolean loggedIn(){return false;}
 int dp(int value){return value;}
 TextView label(String value,int size,int ink,boolean strong){return null;}
}
class Api {
 interface Reply { void done(JSONObject data,String error); }
 String username(){return "";}
 final long subtitleCloudSession(){return 0;}
 void get(String endpoint,Reply reply){}
}
