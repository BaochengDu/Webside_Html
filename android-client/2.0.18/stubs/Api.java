package com.dubaocheng.toolkit;
import org.json.JSONObject;
final class Api {
    String username(){return "";}
    long subtitleCloudSession(){return 0;}
    String subtitleCloudCookie(String handle,long epoch)throws Exception{return "";}
    void get(String path,Reply cb){}
    void post(String path,JSONObject data,Reply cb){}
    interface Reply{void done(JSONObject data,String error);}
}
