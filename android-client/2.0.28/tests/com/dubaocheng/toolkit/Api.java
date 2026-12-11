package com.dubaocheng.toolkit;
import org.json.JSONObject;
class Api {
 interface Reply{void done(JSONObject json,String error);}
 String viewer="viewer1",route;long generation=1;JSONObject request;Reply callback;
 String username(){return viewer;}
 final long subtitleCloudSession(){return generation;}
 void get(String route,Reply callback){this.route=route;this.callback=callback;}
 void put(String route,JSONObject data,Reply callback){this.route=route;this.request=data;this.callback=callback;}
}
