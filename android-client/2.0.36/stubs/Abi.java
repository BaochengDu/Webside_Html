package com.dubaocheng.toolkit;
import org.json.*;
import android.view.View;
import android.widget.EditText;
import android.database.sqlite.SQLiteDatabase;
class ChatUi {
  MainActivity a;
  volatile String activePeer,detailMode;
  boolean sending;
  ChatHistory disk;
  String actionsThread(){return "";}
  String actionsName(){return "";}
  EditText actionsInput(){return null;}
  JSONArray actionsHistory(){return null;}
  View actionsRoot(){return null;}
  android.widget.ScrollView actionsLog(){return null;}
  void actionsRefreshVisible(){}
  void actionsJumpHistory(JSONArray a,int i){}
  boolean actionsPaused(){return false;}
  void reloadHistory(boolean b){}
  int ink(){return 0;} int muted(){return 0;} int card(){return 0;} int dp(int x){return x;}
}
class MainActivity extends android.app.Activity {Api api;}
class Api {
 interface Reply {void done(JSONObject o,String s);}
 String username(){return "";}
 boolean signedIn(){return false;}
 void avatar(android.widget.ImageView view,String who){}
 void refreshAvatar(String who){}
 long chatGeneration(){return 0L;}
 void post(String u,JSONObject o,Reply r){}
 void get(String u,Reply r){}
}
class ChatHistory {
 static long millis(String s){return 0;}
 static boolean id(String s){return false;}
 SQLiteDatabase getWritableDatabase(){return null;}
 void ingest(String a,String b,JSONArray c,boolean d,boolean e){}
 JSONArray page(String owner,String channel,JSONObject before,int count){return null;}
}
class PeerProfileCache {
 static JSONObject read(MainActivity a,String who,String field){return null;}
}
