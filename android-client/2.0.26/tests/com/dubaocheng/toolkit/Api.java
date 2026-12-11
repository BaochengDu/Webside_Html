package com.dubaocheng.toolkit;
import org.json.JSONObject;
class Api {
 interface Reply{void done(JSONObject j,String e);}
 String viewer="viewer1",route,verb;long generation=1;JSONObject request;Reply callback;
 String username(){return viewer;}
 final long subtitleCloudSession(){return generation;}
 void get(String url,Reply cb){route=url;verb="GET";callback=cb;}
 void put(String url,JSONObject j,Reply cb){route=url;verb="PUT";request=j;callback=cb;}
}
