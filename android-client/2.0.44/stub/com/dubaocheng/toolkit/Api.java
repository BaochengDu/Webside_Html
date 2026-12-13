package com.dubaocheng.toolkit;
import android.widget.ImageView;
import org.json.JSONObject;
class Api {
 interface Reply{void done(JSONObject out,String error);}
 String username(){throw new AssertionError();}
 void get(String path,Reply reply){throw new AssertionError();}
 void post(String path,JSONObject args,Reply reply){throw new AssertionError();}
 void photo(ImageView view,String id){throw new AssertionError();}
 void photo(ImageView view,String id,boolean thumb){throw new AssertionError();}
}
