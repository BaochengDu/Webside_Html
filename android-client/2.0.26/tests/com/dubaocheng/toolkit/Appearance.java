package com.dubaocheng.toolkit;
import android.content.Context;import android.view.View;import android.widget.TextView;
class Appearance {
 static int color(Context c,int i){return i;}
 static View header(MainActivity a,String s,boolean back,String action,Runnable cb){TextView v=new TextView(s);v.setOnClickListener(x->cb.run());return v;}
}
