package com.dubaocheng.toolkit;
import android.content.*;import android.view.View;import android.widget.*;import java.util.*;import java.lang.reflect.Proxy;
public class MainActivity extends Context {
 final Map<String,Object> prefs=new HashMap<>();
 Api api=new Api();View frame;Runnable back;int about,me;
 public boolean loggedIn(){return !api.username().isEmpty();}
 public boolean isFinishing(){return false;}
 public boolean isDestroyed(){return false;}
 int dp(int i){return i;}
 LinearLayout column(){return new LinearLayout();}
 TextView label(String s,int n,int c,boolean b){return new TextView(s);}
 void add(LinearLayout l,View v,int s){l.addView(v);}
 void v205Detail(View v,Runnable r){frame=v;back=r;}
 void v205ShowMe(){me++;}
 void nextAbout(){about++;}
 public SharedPreferences getSharedPreferences(String k,int m){
  Class<?> ed=SharedPreferences.Editor.class,t=SharedPreferences.class;
  Object editor=Proxy.newProxyInstance(ed.getClassLoader(),new Class<?>[]{ed},(o,method,x)->{
   switch(method.getName()){
    case "putLong": prefs.put((String)x[0],x[1]);return o;
    case "apply":return null;
    default:throw new UnsupportedOperationException(method.getName());
   }
  });
  return (SharedPreferences)Proxy.newProxyInstance(t.getClassLoader(),new Class<?>[]{t},(o,method,x)->{
   switch(method.getName()){
    case "edit":return editor;
    case "getLong":return prefs.getOrDefault(x[0],x[1]);
    default:throw new UnsupportedOperationException(method.getName());
   }
  });
 }
}
