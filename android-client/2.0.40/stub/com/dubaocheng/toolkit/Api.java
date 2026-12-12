package com.dubaocheng.toolkit;
import org.json.JSONObject;
class Api {
 boolean signedIn(){return false;}
 String username(){return "";}
 long subtitleCloudSession(){return 0;}
 JSONObject travelNative(String owner,long epoch,JSONObject p)throws Exception{return null;}
 JSONObject get(String p)throws Exception{return null;}
 JSONObject put(String p,JSONObject o)throws Exception{return null;}
 static final class Failure extends java.io.IOException {int status;}
}
