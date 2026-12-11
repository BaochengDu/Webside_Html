package com.dubaocheng.toolkit;

import android.app.Activity;
import android.content.SharedPreferences;
import org.json.JSONArray;
import org.json.JSONObject;

class MainActivity extends Activity { Api api; }
class Api {
    interface Reply { void accept(JSONObject body, String error); }
    String username(){return null;}
    long chatGeneration(){return 0L;}
    JSONObject get(String path){return null;}
}
class ChatHistory {
    void ingest(String owner,String peer, JSONArray list,boolean server,boolean upload) {}
}
class ChatUi {
    MainActivity a;
    SharedPreferences local;
    ChatHistory disk;
    String activePeer,detailMode;
    boolean sending;
    void reloadHistory(boolean end){}
    void onSignedIn(){}
    static JSONObject localMessage(String body,boolean mine,long now){return null;}
    int ink(){return 0;}
    int muted(){return 0;}
    int card(){return 0;}
    int dp(int px){return 0;}
}

