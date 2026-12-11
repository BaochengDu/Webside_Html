package com.dubaocheng.toolkit;
import android.app.AlertDialog;import android.view.*;import android.widget.*;import org.json.*;
public class Smoke{
 static void req(boolean ok,String s){if(!ok)throw new AssertionError(s);System.out.println("OK "+s);}
 static String labels(View v){
  if(v instanceof TextView){return v.visibility==0?((TextView)v).text.toString():"";}
  if(v instanceof ViewGroup){String result="";for(View row:((ViewGroup)v).entries)result+=" "+labels(row);return result;}
  return "";
 }
 static TextView leaf(View screen,String label){
  if(screen instanceof TextView && ((TextView)screen).text.toString().equals(label))return (TextView)screen;
  if(screen instanceof ViewGroup)for(View item:((ViewGroup)screen).entries){TextView child=leaf(item,label);if(child!=null)return child;}
  return null;
 }
 public static void main(String[] args)throws Exception{
  MainActivity a=new MainActivity(); a.prefs.put("viewer1:follower_count",6L);
  LinearLayout left=new LinearLayout(),right=new LinearLayout();
  TextView following=new TextView("—"),fans=new TextView("—");left.addView(following);right.addView(fans);
  NextAccountUi.bindCounts(a,following,fans);
  req(fans.text.equals("6")&&following.text.equals("—")&&a.api.route.equals("/api/social-profile?network=1"),"own profile reads stale follower cache before background refresh");
  a.api.callback.done(new JSONObject("{\"username\":\"wrong\",\"self\":true,\"following_count\":7,\"follower_count\":9}"),null);
  req(fans.text.equals("6"),"other account response never changes own cache");
  a.api.callback.done(new JSONObject("{\"username\":\"viewer1\",\"self\":true,\"following_count\":7,\"follower_count\":9}"),null);
  req(fans.text.equals("9")&&following.text.equals("7")&&a.prefs.get("viewer1:follower_count").equals(9L),"account-scoped live counts replace persisted values");
  right.tap();
  req(a.api.route.endsWith("view=my_followers")&&!a.api.route.contains("user="),"fans button asks for session-owned list only");
  a.api.callback.done(new JSONObject("{\"items\":[{\"username\":\"alice\",\"nickname\":\"Alice\"}],\"has_more\":true}"),null);
  req(labels(a.frame).contains("Alice")&&leaf(a.frame,"加载更多")!=null,"fans rows show nickname and support cursor pagination");
  leaf(a.frame,"加载更多").tap();
  req(a.api.route.endsWith("view=my_followers&after=alice"),"next fans page uses last validated handle");
  a.api.callback.done(new JSONObject("{\"items\":[{\"username\":\"bob\",\"nickname\":\"Bob\"}],\"has_more\":false}"),null);
  req(labels(a.frame).contains("Alice")&&labels(a.frame).contains("Bob"),"next page appends safely");
  a.back.run();
  left.tap();
  req(a.me==1&&a.api.route.endsWith("view=my_following"),"back returns to Me; following tile opens owned following");
  LinearLayout about=new LinearLayout();NextAccountUi.addComplaintResults(a,about);about.entries.get(0).tap();
  req(a.api.verb.equals("PUT")&&a.api.request.getString("action").equals("complaint_results")&&a.api.request.getJSONObject("args").length()==0,"About launches signed own-results endpoint with no target identity");
  a.api.callback.done(new JSONObject("{\"items\":[{\"id\":\"a\",\"category\":\"complaint\",\"status\":\"resolved\",\"subject\":\"测试投诉\",\"resolution_reply\":\"已经解决\"},{\"id\":\"b\",\"category\":\"suggestion\",\"status\":\"closed\",\"subject\":\"不应出现\"}]}"),null);
  req(labels(a.frame).contains("已处理")&&labels(a.frame).contains("已经解决")&&!labels(a.frame).contains("不应出现"),"complaint status/reply display excludes unrelated categories");
  a.back.run();req(a.about==1,"Complaint screen back restores About");
  about.entries.get(0).tap();Api.Reply pending=a.api.callback;
  a.api.viewer="other";a.api.generation++;
  pending.done(new JSONObject("{\"items\":[{\"id\":\"a\",\"category\":\"complaint\",\"status\":\"resolved\",\"subject\":\"私人结果\"}]}"),null);
  req(!labels(a.frame).contains("私人结果"),"sign-in switch discards delayed complaint data");
  a.api.viewer="";a.api.callback=null;about.entries.get(0).tap();
  req(AlertDialog.dialogs==1&&a.api.callback==null,"signed-out tap asks to log in without requesting complaints");
 }
}
