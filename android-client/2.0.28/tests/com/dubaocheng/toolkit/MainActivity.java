package com.dubaocheng.toolkit;
import android.content.Context;import android.widget.TextView;import org.json.JSONObject;
public class MainActivity extends Context {
 Api api=new Api();
 JSONObject profile;
 public boolean loggedIn(){return api!=null&&!api.username().isEmpty();}
 public boolean isFinishing(){return false;}
 public boolean isDestroyed(){return false;}
 int dp(int v){return v;}
 TextView label(String v,int s,int c,boolean b){TextView t=new TextView();t.setText(v);return t;}
 JSONObject v205CachedProfile(){return profile;}
}
