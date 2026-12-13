#!/usr/bin/env python3
"""Compile the production Java helper with fake View/JSON/API seams, then exercise it."""
from pathlib import Path
import tempfile, subprocess
S=Path(__file__).resolve().parents[1]
ROOT=S.parents[1]
files={
'android/view/ViewParent.java':'package android.view; public interface ViewParent {}',
'android/view/View.java':'''package android.view;
public class View implements ViewParent {
 public static final int VISIBLE=0,GONE=8; public int top,bottom,visibility;
 public int getTop(){return top;}public int getBottom(){return bottom;}
 public int getHeight(){return bottom-top;}public void setVisibility(int v){visibility=v;}
}''',
'android/widget/LinearLayout.java':'''package android.widget;
import android.view.*;
import java.util.*;
public class LinearLayout extends View {
 public ViewParent parent;public ArrayList<View> children=new ArrayList<>();
 public ViewParent getParent(){return parent;}public int getChildCount(){return children.size();}
 public View getChildAt(int i){return children.get(i);}
}''',
'android/widget/TextView.java':'package android.widget; public class TextView extends android.view.View {}',
'android/widget/ScrollView.java':'''package android.widget;
import android.view.View;
import java.util.*;
public class ScrollView extends View {
 interface Listener{void change(View v,int x,int y,int ox,int oy);}
 public interface OnScrollChangeListener{void onScrollChange(View v,int x,int y,int ox,int oy);}
 public OnScrollChangeListener listener; public boolean attached=true;
 public ArrayDeque<Runnable> queue=new ArrayDeque<>();public int y;
 public void setOnScrollChangeListener(OnScrollChangeListener l){listener=l;}
 public boolean isAttachedToWindow(){return attached;}
 public void postOnAnimation(Runnable r){queue.add(r);}
 public void scrollTo(int x,int y0){int prev=y;y=y0;if(listener!=null)listener.onScrollChange(this,x,y,0,prev);}
}''',
'org/json/JSONException.java':'package org.json; public class JSONException extends Exception {}',
'org/json/JSONObject.java':'''package org.json;
import java.util.*;
public class JSONObject {
 final LinkedHashMap<String,Object> data=new LinkedHashMap<>();
 public JSONObject put(String k,Object v)throws JSONException{data.put(k,v);return this;}
 public Object get(String k)throws JSONException{return data.get(k);}
 public Iterator<String> keys(){return data.keySet().iterator();}
 public long optLong(String k){return optLong(k,0);}
 public long optLong(String k,long d){Object o=data.get(k);return o instanceof Number?((Number)o).longValue():d;}
 public String optString(String k){Object o=data.get(k);return o==null?"":o.toString();}
 public boolean has(String k){return data.containsKey(k);}
}''',
'org/json/JSONArray.java':'''package org.json;
import java.util.*;
public class JSONArray {
 ArrayList<Object> data=new ArrayList<>();
 public int length(){return data.size();}public JSONArray put(Object x){data.add(x);return this;}
 public JSONObject optJSONObject(int i){return i>=0&&i<data.size()&&data.get(i) instanceof JSONObject?(JSONObject)data.get(i):null;}
}''',
'com/dubaocheng/toolkit/MomentCache.java':'''package com.dubaocheng.toolkit;
import org.json.*;
final class MomentCache {
 static final class Cursor { final int rank;Cursor(int r){rank=r;}int compare(Cursor c){return Integer.compare(rank,c.rank);} }
 long legacy;long progressStamp(String scope){return legacy;}
 static String id(JSONObject row){return row.optString("id");}
}''',
'com/dubaocheng/toolkit/Moments.java':'''package com.dubaocheng.toolkit;
import android.widget.*;
import android.view.*;
import org.json.*;
class Moments {
 static final class Screen {
  LinearLayout list=new LinearLayout(),rows=new LinearLayout();
  TextView older=new TextView();String parent="";JSONArray items=new JSONArray();
  MomentCache.Cursor next;boolean busy;
 }
 boolean active=true;int calls=0,stores=0;JSONArray last=new JSONArray();
 boolean progressActive(Screen s){return active;}
 void progressPaint(Screen s){
  last=MomentsProgress.visible(this,s);s.rows.children.clear();
  for(int i=0;i<last.length();i++){View v=new View();v.top=i*100;v.bottom=(i+1)*100;s.rows.children.add(v);}
 }
 void progressOlder(Screen s){calls++;s.busy=true;}
 void progressStore(Screen s){stores++;}
}''',
'com/dubaocheng/toolkit/ContractTest.java':'''package com.dubaocheng.toolkit;
import android.widget.*;
import org.json.*;
import java.util.*;
public class ContractTest {
 static final String TAG="_tongchat_native_feed_seen_at";
 static void ok(boolean b,String m){if(!b)throw new AssertionError(m);}
 static JSONObject item(int i) throws Exception{return new JSONObject().put("id","post-"+i);}
 static JSONArray seq(int n)throws Exception {JSONArray a=new JSONArray();for(int i=0;i<n;i++)a.put(item(i));return a;}
 static void frames(ScrollView sv){int limit=128;while(!sv.queue.isEmpty()&&limit-->0)sv.queue.remove().run();ok(limit>0,"end frames");}
 static String id(JSONArray a,int n){return a.optJSONObject(n).optString("id");}
 public static void main(String[] args)throws Exception{
  Moments m=new Moments();Moments.Screen s=new Moments.Screen();ScrollView v=new ScrollView();s.list.parent=v;
  ok(MomentsProgress.query(s,"/api/friends").equals("/api/friends?limit=1"),"strict first request");
  ok(MomentsProgress.query(s,"/api/friends?before=1&prior=x").equals("/api/friends?before=1&prior=x&limit=1"),"preserves cursor and appends limit");
  s.parent="reply";ok(MomentsProgress.query(s,"/api/friends?parent=x").endsWith("parent=x"),"reply untouched");s.parent="";
  // Each successful network row is paintable at once, then requests at most
  // one following cursor. Exactly five by default; scroll leads to six.
  for(int i=0;i<5;i++){
    s.busy=false;MomentCache.Cursor requested=s.next;s.items.put(item(i));s.next=new MomentCache.Cursor(100-i);
    MomentsProgress.accepted(m,s,requested,new JSONArray().put(item(i)));m.progressPaint(s);
    ok(m.last.length()==i+1&&id(m.last,0).equals("post-0"),"paint success immediately, newest stays first");
    frames(v);ok(m.calls==Math.min(i+1,4),"initial one at a time and stops at five");
  }
  MomentsProgress.restore(v,0,102);ok(m.calls==4,"programmatic anchor restoration cannot fetch");
  v.scrollTo(0,0);v.scrollTo(0,60);frames(v);ok(m.calls==4,"less than a card cannot fetch");
  v.scrollTo(0,106);frames(v);ok(m.calls==5,"crossing one card requests exactly one");
  v.scrollTo(0,0);v.scrollTo(0,106);frames(v);ok(m.calls==5,"up/down across same card cannot duplicate");
  s.busy=false;MomentCache.Cursor c=s.next;s.items.put(item(5));s.next=new MomentCache.Cursor(95);
  MomentsProgress.accepted(m,s,c,new JSONArray().put(item(5)));m.progressPaint(s);frames(v);
  ok(m.last.length()==6&&m.calls==5,"one more painted without fetching seventh");
  // Legacy server bulk fallback: schedule frames and store only five new rows.
  Moments bulk=new Moments();Moments.Screen b=new Moments.Screen();ScrollView bv=new ScrollView();b.list.parent=bv;
  b.items=seq(12);b.next=null;
  MomentsProgress.accepted(bulk,b,null,b.items);bulk.progressPaint(b);
  ok(bulk.last.length()==1,"bulk fallback still renders first immediately");
  frames(bv);ok(bulk.last.length()==5&&bulk.calls==0,"bulk fallback renders five only");
  JSONArray disk=MomentsProgress.persisted(b,b.items);ok(disk.length()==5&&disk.optJSONObject(0).has(TAG),"no eager disk writes for unseen seven");
  bv.scrollTo(0,100);frames(bv);ok(bulk.last.length()==6&&MomentsProgress.persisted(b,b.items).length()==6,"next buffered row becomes visible/persistable");
  // Same- or reverse-cursor response cannot create request loop.
  Moments stale=new Moments();Moments.Screen ss=new Moments.Screen();ScrollView sv=new ScrollView();ss.list.parent=sv;
  ss.items=seq(1);ss.next=new MomentCache.Cursor(42);
  MomentsProgress.accepted(stale,ss,ss.next,ss.items);frames(sv);
  ok(stale.calls==0,"stalled cursor stops");
  // End of feed before five never waits, shows three, no more requests.
  Moments end=new Moments();Moments.Screen e=new Moments.Screen();ScrollView ev=new ScrollView();e.list.parent=ev;
  e.items=seq(3);MomentsProgress.accepted(end,e,null,e.items);end.progressPaint(e);
  frames(ev);ok(end.last.length()==3&&end.calls==0&&e.older.visibility==android.view.View.GONE,"short feed");
  long now=System.currentTimeMillis();MomentCache cache=new MomentCache();cache.legacy=now-1000;
  JSONArray lex=new JSONArray().put(item(1)).put(item(2).put(TAG,now-MomentsProgress.TTL-2000)).put(item(3).put(TAG,now-20000));
  JSONArray checked=MomentsProgress.validateCache(e,cache,lex);
  ok(checked.length()==2&&checked.optJSONObject(0).optLong(TAG)==cache.legacy,"legacy time migrated, expired rows pruned");
  Moments offline=new Moments();Moments.Screen off=new Moments.Screen();ScrollView ov=new ScrollView();off.list.parent=ov;
  off.items=MomentsProgress.cacheReady(offline,off,checked);offline.progressPaint(off);frames(ov);
  ok(!offline.last.optJSONObject(0).has(TAG),"metadata never reaches cards");
  JSONArray again=MomentsProgress.persisted(off,off.items);
  ok(again.length()==2&&again.optJSONObject(0).optLong(TAG)==cache.legacy,"offline/persist preserves existing deadlines");
  ok(MomentsProgress.carryStamp(again.optJSONObject(0),item(1)).optLong(TAG)==cache.legacy,"local edit won't refresh individual age");
  ok(!MomentsProgress.fresh(now,now-MomentsProgress.TTL),"48h exact expiry");
  stale.active=false;sv.scrollTo(0,110);frames(sv);ok(stale.calls==0,"inactive view has no callbacks");
  System.out.println("Android Moments contracts OK: initial progressive five, cursor limit and reply scope, step scroll, offline TTL, no extra cache rows, stale/inactive guard.");
 }
}'''
}
with tempfile.TemporaryDirectory() as tmp:
    work=Path(tmp)
    for name,contents in files.items():
        out=work/name;out.parent.mkdir(parents=True,exist_ok=True);out.write_text(contents)
    sources=[str(p) for p in work.rglob('*.java')]+[str(S/'src/com/dubaocheng/toolkit/MomentsProgress.java')]
    subprocess.run(['java','-jar',str(ROOT/'apk-build/tooling/ecj.jar'),'-8','-warn:none','-d',tmp,*sources],check=True)
    subprocess.run(['java','-cp',tmp,'com.dubaocheng.toolkit.ContractTest'],check=True)
