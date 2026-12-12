package com.dubaocheng.toolkit;

import android.content.*;
import android.graphics.Canvas;
import android.graphics.Bitmap;
import android.graphics.drawable.ColorDrawable;
import android.os.Looper;
import android.view.ContextThemeWrapper;
import android.widget.*;
import java.io.File;
import java.lang.reflect.*;
import java.util.*;
import org.json.JSONObject;

public final class SocialSmoke {
    static void require(boolean result, String message){if(!result)throw new AssertionError(message);}
    static Object field(Class<?> type, Object receiver, String field, Object value) throws Exception {
        Field f=type.getDeclaredField(field); f.setAccessible(true); Object old=f.get(receiver); f.set(receiver,value); return old;
    }
    static Object instance(String name, Class<?>[] params, Object...args)throws Exception{
        Constructor<?> ctor=Class.forName(name).getDeclaredConstructor(params);ctor.setAccessible(true);
        return ctor.newInstance(args);
    }
    static SharedPreferences memory() {
        Map<String,Object> map=new HashMap<>();
        return (SharedPreferences) Proxy.newProxyInstance(SocialSmoke.class.getClassLoader(),new Class[]{SharedPreferences.class},
            (p,m,a)-> {
                switch(m.getName()){
                    case "getAll": return new HashMap<>(map);
                    case "getString": case "getInt": case "getLong": case "getBoolean":
                        return map.getOrDefault(a[0],a[1]);
                    case "contains": return map.containsKey(a[0]);
                    case "edit": return Proxy.newProxyInstance(SocialSmoke.class.getClassLoader(),new Class[]{SharedPreferences.Editor.class},
                        (q,n,b)->{
                            switch(n.getName()){
                                case "apply":return null;
                                case "commit":return true;
                                case "remove":map.remove(b[0]);return q;
                                case "clear":map.clear();return q;
                                default:map.put((String)b[0],b[1]);return q;
                            }
                        });
                    default:return null;
                }
            }
        );
    }
    static Object session(String who) throws Exception {
        long now=System.currentTimeMillis();
        return instance("com.dubaocheng.toolkit.Api$Session",new Class[]{String.class,String.class,long.class,long.class,JSONObject.class},
            "test-token","test-refresh",now+120000L,now,new JSONObject().put("username",who));
    }
    static int markerPixels(TextView bell) {
        Bitmap pic=Bitmap.createBitmap(96,96,Bitmap.Config.ARGB_8888);
        bell.getCompoundDrawablesRelative()[0].draw(new Canvas(pic));
        int found=0;
        for(int y=0;y<96;y++)for(int x=0;x<96;x++)if(pic.getPixel(x,y)==0xffd83050)found++;
        pic.recycle();return found;
    }
    public static void main(String[] args)throws Exception {
        if(Looper.getMainLooper()==null)Looper.prepareMainLooper();
        Class<?> thread=Class.forName("android.app.ActivityThread");
        Method sys=thread.getDeclaredMethod("systemMain");sys.setAccessible(true);
        Method context=thread.getDeclaredMethod("getSystemContext");context.setAccessible(true);
        Context system=(Context)context.invoke(sys.invoke(null));
        Map<String,SharedPreferences> all=new HashMap<>();
        ContextThemed themed=new ContextThemed(system,all);
        MainActivity a=new MainActivity();
        Method attach=ContextThemeWrapper.class.getDeclaredMethod("attachBaseContext",Context.class);
        attach.setAccessible(true); attach.invoke(a,themed);
        Api api=(Api)instance("com.dubaocheng.toolkit.Api",new Class[]{Context.class},themed);
        a.api=api;
        field(Api.class,api,"session",session("owner"));
        ChatUi ui=(ChatUi)instance("com.dubaocheng.toolkit.ChatUi",new Class[]{MainActivity.class},a);
        TextView bell=new TextView(themed);
        SocialUiFix.bell(bell,2);
        boolean badge=markerPixels(bell)>0;
        require(badge && bell.getContentDescription().toString().contains("2 条未读"),"unread interaction badge");
        SocialUiFix.bell(bell,0);
        require(markerPixels(bell)==0 && "互动消息".contentEquals(bell.getContentDescription()),"read hides red dot");

        LinearLayout row=new LinearLayout(themed);
        FrameLayout avatar=new FrameLayout(themed);
        TextView message=new TextView(themed);message.setText("测试消息");
        message.setBackground(new ColorDrawable(0xffeae3fa));message.setPadding(9,7,9,8);
        row.addView(message);row.addView(avatar);
        JSONObject edited=new JSONObject().put("body","测试消息").put("mine",true).put("id","deba2301-4467-4456-9719-30e6aeb28c41").put("edited_at","2026-12-12T03:00:00Z");
        MessageRowActions.decorate(ui,row,edited);
        LinearLayout stack=(LinearLayout)row.getChildAt(0);
        LinearLayout bubble=(LinearLayout)stack.getChildAt(0);
        require(bubble.getBackground()!=null&&bubble.getChildAt(0)==message&&message.getBackground()==null,"single shared bubble background");
        require("已编辑".contentEquals(((TextView)bubble.getChildAt(1)).getText()),"small marker inside bubble");
        require(bubble.isLongClickable()&&message.isLongClickable(),"text and mark share long press");

        SharedPreferences cached=themed.getSharedPreferences("tongchat_peer_profile_v1",0);
        JSONObject peer=new JSONObject().put("username","buddy").put("nickname","新昵称");
        JSONObject rowCache=new JSONObject().put("profile",peer).put("network",new JSONObject().put("friend",true));
        // First read triggers the production sweep; populate fixtures only after it runs.
        SocialUiFix.cachedName(ui,"nobody","原名");
        cached.edit().putString("owner:buddy",rowCache.toString()).apply();
        require("新昵称".equals(SocialUiFix.cachedName(ui,"buddy","原名")),"friend name refresh read from viewer cache");
        Class<?> next=Class.forName("com.dubaocheng.toolkit.ChatNext");
        Method display=next.getDeclaredMethod("display",ChatUi.class,String.class,String.class);display.setAccessible(true);
        require("新昵称".equals(display.invoke(null,ui,"buddy","原名")),"display uses current cache before applying remarks");
        field(Api.class,api,"session",session("other"));
        require("原名".equals(SocialUiFix.cachedName(ui,"buddy","原名")),"no cross-account cached nicknames");
        System.out.println("Android behavior: edited bubble, bell pixels + accessibility, scoped nickname passed");
        System.exit(0);
    }
    static final class ContextThemed extends ContextThemeWrapper {
        private final Map<String,SharedPreferences> prefs;
        ContextThemed(Context c, Map<String,SharedPreferences> p){super(c, android.R.style.Theme_Material_Light);prefs=p;}
        @Override public SharedPreferences getSharedPreferences(String name,int mode){return prefs.computeIfAbsent(name,k->memory());}
        @Override public Context getApplicationContext(){return this;}
        @Override public File getNoBackupFilesDir(){return new File("/data/local/tmp/tong-social-smoke");}
    }
}
