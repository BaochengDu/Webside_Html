package tc.fixture;

import android.app.Activity;
import android.app.Dialog;
import android.app.Instrumentation;
import android.content.Intent;
import android.os.Bundle;
import android.view.View;
import android.view.ViewGroup;
import android.widget.NumberPicker;
import android.widget.TextView;
import java.lang.reflect.*;
import org.json.*;

public final class FixtureSmoke extends Instrumentation {
 private final String id="2499bc00-1201-40f1-a210-30b37dc642a7";
 private static void check(boolean good,String what){if(!good)throw new AssertionError(what);}
 private static Method method(Class<?> c,String n,Class<?>... types)throws Exception{Method m=c.getDeclaredMethod(n,types);m.setAccessible(true);return m;}
 private static Field field(Class<?> c,String n)throws Exception{Field f=c.getDeclaredField(n);f.setAccessible(true);return f;}
 private static TextView text(View v,String s){
  if(v instanceof TextView&&((TextView)v).getText().toString().contains(s))return (TextView)v;
  if(v instanceof ViewGroup){ViewGroup g=(ViewGroup)v;for(int i=0;i<g.getChildCount();i++){TextView t=text(g.getChildAt(i),s);if(t!=null)return t;}}
  return null;
 }
 private static void click(View v,String s){TextView t=text(v,s);check(t!=null&&t.performClick(),"click "+s);}
 private static int wheels(View v){
  int n=v instanceof NumberPicker?1:0;
  if(v instanceof ViewGroup){ViewGroup g=(ViewGroup)v;for(int i=0;i<g.getChildCount();i++)n+=wheels(g.getChildAt(i));}
  return n;
 }
 @Override public void onCreate(Bundle parameters){super.onCreate(parameters);start();}
 @Override public void onStart(){
  Bundle output=new Bundle();
  try{
   Intent intent=new Intent(Intent.ACTION_MAIN).setClassName("com.dubaocheng.toolkit","com.dubaocheng.toolkit.MainActivity");
   intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
   Activity activity=startActivitySync(intent);
   Throwable[] errors={null};
   runOnMainSync(()->{
    try{
     ClassLoader loader=activity.getClassLoader();Class<?> travel=loader.loadClass("com.dubaocheng.toolkit.TravelNative");
     Class<?> ca=activity.getClass();
     Object api=field(ca,"api").get(activity);
     Class<?> session=loader.loadClass("com.dubaocheng.toolkit.Api$Session");
     Constructor<?> ss=session.getDeclaredConstructor(String.class,String.class,long.class,long.class,JSONObject.class);ss.setAccessible(true);
     long now=System.currentTimeMillis();
     JSONObject me=new JSONObject().put("username","synthetic_fixture");
     field(api.getClass(),"session").set(api,ss.newInstance("no-production-credential","synthetic",now+3600000,now,me));
     Constructor<?> t=travel.getDeclaredConstructor(ca);t.setAccessible(true);Object page=t.newInstance(activity);
     Method draw=method(travel,"draw",String.class,JSONObject.class,String.class,boolean.class);
     JSONObject trip=new JSONObject().put("id",id).put("title","深圳周末两日游").put("start","2026-12-19").put("end","2026-12-20").put("role","owner");
     JSONObject park=new JSONObject().put("id","2499bc00-1201-40f1-a210-30b37dc642a8").put("day","2026-12-19").put("at","09:30").put("place","深圳湾公园").put("map","https://surl.amap.com/fixture").put("note","从海风运动公园入口集合").put("rev",1);
     JSONObject lunch=new JSONObject().put("day","2026-12-19").put("at","12:00").put("place","午餐").put("map","").put("note","到附近再选餐厅");
     trip.put("events",new JSONArray().put(lunch).put(park));
     field(travel,"current").set(page,id);
     draw.invoke(page,id,trip,"合成测试数据",true);
     View root=(View)field(travel,"root").get(page);
     check(text(root,"09:30")!=null&&text(root,"12:00")!=null&&text(root,"打开高德地图")!=null&&text(root,"从海风")!=null,"timeline/date/map");
     click(root,"添加安排");
     Dialog dlg=(Dialog)field(travel,"popup").get(page);
     click(dlg.getWindow().getDecorView(),"09:30");
     Dialog picker=(Dialog)field(travel,"popup").get(page);
     check(wheels(picker.getWindow().getDecorView())==2,"hours and minutes native numeric wheels");
     picker.dismiss();dlg.dismiss();
     JSONObject fixture=new JSONObject().put("items",new JSONArray().put(trip));
     field(travel,"current").set(page,"");
     draw.invoke(page,"",fixture,"合成测试数据",true);
     root=(View)field(travel,"root").get(page);
     check(text(root,"深圳周末两日游")!=null&&text(root,"输入邀请码")!=null,"my trips and invite");
     View card=(View)text(root,"深圳周末两日游").getParent();
     check(card.performLongClick(),"owner long press");
     dlg=(Dialog)field(travel,"popup").get(page);
     click(dlg.getWindow().getDecorView(),"删除行程");
     dlg=(Dialog)field(travel,"popup").get(page);
     check(text(dlg.getWindow().getDecorView(),"此操作不可撤销")!=null,"delete requires explicit confirmation");
     dlg.dismiss();
     click(root,"分享");
     dlg=(Dialog)field(travel,"popup").get(page);
     View sheet=dlg.getWindow().getDecorView();
     check(text(sheet,"发送到聊天")!=null&&text(sheet,"生成邀请码")!=null&&text(sheet,"生成链接")!=null&&text(sheet,"管理编辑权限")!=null,"share modes");
     click(sheet,"生成链接");dlg=(Dialog)field(travel,"popup").get(page);
     check(text(dlg.getWindow().getDecorView(),"无需登录")!=null,"public link disclosure");
     dlg.dismiss();
     Class<?> cache=loader.loadClass("com.dubaocheng.toolkit.TravelCache");
     Object preview=field(travel,"cache").get(page);
     String key="synthetic_fixture:"+id;
     method(cache,"put",String.class,JSONObject.class).invoke(preview,key,trip);
     JSONObject saved=(JSONObject)method(cache,"read",String.class).invoke(preview,key);
     check(saved!=null&&"深圳周末两日游".equals(saved.optString("title")),"Android Keystore AES-GCM roundtrip");
     check(method(cache,"read",String.class).invoke(preview,"another_fixture:"+id)==null,"other-account namespace");
     method(cache,"remove",String.class).invoke(preview,key);
     field(travel,"current").set(page,id);
     draw.invoke(page,id,trip,"合成测试数据",true);
    }catch(Throwable e){errors[0]=e;}
   });
   if(errors[0]!=null)throw errors[0];
   output.putString("stream","Travel fixture OK: timeline, native wheel, owner deletion confirm, sharing, link disclosure, cache crypto and account split.\n");
   finish(Activity.RESULT_OK,output);
  }catch(Throwable e){
   output.putString("stream",android.util.Log.getStackTraceString(e));finish(Activity.RESULT_CANCELED,output);
  }
 }
}
