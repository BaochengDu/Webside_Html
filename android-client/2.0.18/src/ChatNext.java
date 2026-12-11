package com.dubaocheng.toolkit;
import android.app.*;
import android.content.*;
import android.graphics.Color;
import android.graphics.drawable.GradientDrawable;
import android.os.*;
import android.text.*;
import android.text.style.BackgroundColorSpan;
import android.view.*;
import android.widget.*;
import java.lang.reflect.*;
import java.text.Collator;
import java.util.*;
import java.util.concurrent.*;
import org.json.*;

final class ChatNext {
    private static final int ROW=0x7e0104c1, QUEUED=0x7e0104c2, SEPARATOR=0x7e0104c3;
    private static final String DM="/api/direct-messages";
    private static final Set<String> SENDING=new HashSet<>();
    private static final WeakHashMap<ChatUi,Search> SEARCHES=new WeakHashMap<>();
    private static final ExecutorService QUERY=Executors.newSingleThreadExecutor();
    private static final Map<String,Field> FIELDS=new HashMap<>();
    private static final Map<String,Method> METHODS=new HashMap<>();
    private static Object read(ChatUi chat,String key){try{
        Field f=FIELDS.get(key);if(f==null){f=ChatUi.class.getDeclaredField(key);f.setAccessible(true);FIELDS.put(key,f);}return f.get(chat);
    }catch(Exception ignored){return null;}}
    private static void write(ChatUi chat,String name,Object value){
        read(chat,name);try{Field field=FIELDS.get(name);if(field!=null)field.set(chat,value);}catch(Exception ignored){}
    }
    private static Object call(ChatUi chat,String name,Class<?>[] types,Object... values){try{
        Method m=METHODS.get(name);if(m==null){m=ChatUi.class.getDeclaredMethod(name,types);m.setAccessible(true);METHODS.put(name,m);}
        return m.invoke(chat,values);
    }catch(Exception ignored){return null;}}
    private static MainActivity a(ChatUi c){return c.a;}
    private static String string(ChatUi c,String n){Object x=read(c,n);return x instanceof String?(String)x:"";}
    private static String own(ChatUi c){String s=a(c).api.username();return s==null?"":s;}
    private static SharedPreferences prefs(Context c){return c.getSharedPreferences("tongchat_local_next",0);}
    private static boolean handle(String s){return s!=null&&s.matches("[a-z0-9_]{3,32}");}
    private static String setting(String owner,String peer,String kind){return owner+"/"+peer+"/"+kind;}
    static boolean muted(Context c,String owner,String peer){
        return handle(owner)&&handle(peer)&&prefs(c).getBoolean(setting(owner,peer,"mute"),false);
    }
    private static boolean pinned(ChatUi c,String peer){
        return handle(peer)&&prefs(a(c)).getBoolean(setting(own(c),peer,"pin"),false);
    }
    private static String alias(ChatUi c,String peer){
        return handle(peer)?prefs(a(c)).getString(setting(own(c),peer,"note"),""):"";
    }
    static String display(ChatUi c,String peer,String name){String n=alias(c,peer);return n.isEmpty()?name:n;}
    static String profile(ChatUi c,String peer,String name){String n=alias(c,peer);return n.isEmpty()?name:name+"（"+n+"）";}
    static boolean noticeMuted(Context c,String owner,JSONObject item){
        return c!=null&&"dm".equals(item.optString("type"))&&muted(c,owner,item.optString("dm_username"));
    }
    static boolean badge(TextView view,String raw){
        if(!"•".equals(dot(raw)))return false;
        view.setText("•");view.setTextSize(15);view.setTextColor(0xffc12143);
        view.setBackground(null);view.setContentDescription("未读消息");
        return true;
    }
    static String dot(String value){return value!=null&&value.matches("(?:[1-9][0-9]*|99\\+)")?"•":value;}
    static String noCacheText(String ignored){return "";}
    private static LinearLayout host(ChatUi c){return (LinearLayout)read(c,"messages");}
    private static boolean isOpen(ChatUi c,String owner,String thread){return owner.equals(own(c))&&thread.equals(string(c,"activeThread"))&&"chat".equals(string(c,"detailMode"))&&host(c)!=null;}
    private static void render(ChatUi c,boolean end){call(c,"renderMessages",new Class<?>[]{boolean.class},end);}
    private static final Class<?>[] NO=new Class<?>[0];
    private static void refresh(ChatUi c){write(c,"observed","");call(c,"refreshList",NO);}
    static boolean submit(ChatUi c){
        String peer=string(c,"activePeer");if(!handle(peer))return false;
        MainActivity a=a(c);String owner=own(c),thread=string(c,"activeThread");
        if(!handle(owner)||!ChatHistory.id(thread)||!isOpen(c,owner,thread))return true;
        for(String flag:new String[]{"sending","recording","starting","processing"})if(Boolean.TRUE.equals(read(c,flag)))return true;
        EditText input=(EditText)read(c,"input");JSONObject state=(JSONObject)read(c,"thread");
        if(input==null||state==null||!state.optBoolean("can_send"))return true;
        String word=input.getText().toString().trim();
        if(word.isEmpty()){input.setError("请输入消息");return true;}
        if(word.codePointCount(0,word.length())>1000||word.indexOf(0)>=0){input.setError("请输入 1–1000 个字符");return true;}
        String id=UUID.randomUUID().toString();
        JSONObject entry=obj("id",id,"body",word,"created_at",ChatHistory.stamp(System.currentTimeMillis()));
        JSONArray all=queue(a,owner,thread);
        if(all.length()>=80){a.toast("待处理消息过多，请先重发之前的消息。");return true;}
        all.put(entry);if(!save(a,owner,thread,all)){a.toast("无法保存发送记录，请重试。");return true;}
        input.setText("");
        send(c,owner,thread,entry);return true;
    }
    private static JSONObject obj(Object... fields){
        JSONObject value=new JSONObject();for(int i=0;i<fields.length;i+=2)try{value.put((String)fields[i],fields[i+1]);}catch(JSONException ignored){}
        return value;
    }
    private static JSONArray queue(Context a,String owner,String thread){
        try{return new JSONArray(prefs(a).getString(setting(owner,thread,"out"),"[]"));}catch(JSONException e){return new JSONArray();}
    }
    private static boolean save(Context a,String owner,String thread,JSONArray rows){
        return prefs(a).edit().putString(setting(owner,thread,"out"),rows.toString()).commit();
    }
    private static void send(ChatUi c,String owner,String thread,JSONObject entry){
        MainActivity a=a(c);if(!isOpen(c,owner,thread))return;
        String id=entry.optString("id"),key=owner+"/"+id;if(!ChatHistory.id(id)||!SENDING.add(key))return;
        afterRender(c);ScrollView log=(ScrollView)read(c,"log");if(log!=null)log.post(()->log.fullScroll(View.FOCUS_DOWN));
        long epoch=a.api.subtitleCloudSession();
        a.api.post(DM,obj("action","send","id",thread,"message",id,"body",entry.optString("body")),(r,error)->{
            SENDING.remove(key);if(epoch!=a.api.subtitleCloudSession()||!owner.equals(own(c)))return;
            if(error==null&&r!=null&&id.equals(r.optString("id"))){
                ChatHistory disk=(ChatHistory)read(c,"disk");
                JSONArray payload=new JSONArray().put(obj("id",id,"body",entry.optString("body"),"created_at",entry.optString("created_at"),"mine",true));
                if(disk!=null)disk.ingest(owner,thread,payload,true,false);
                JSONArray rows=queue(a,owner,thread);
                for(int i=rows.length()-1;i>=0;i--){JSONObject row=rows.optJSONObject(i);if(row!=null&&id.equals(row.optString("id")))rows.remove(i);}
                save(a,owner,thread,rows);
                if(isOpen(c,owner,thread)){
                    call(c,"reloadHistory",new Class<?>[]{boolean.class},true);
                    call(c,"getThread",new Class<?>[]{boolean.class},true);
                }
            }
            if(isOpen(c,owner,thread))afterRender(c);
        });
    }
    static void tag(View v,JSONObject message){if(v!=null&&message!=null)v.setTag(ROW,message.optString("id"));}
    static void afterRender(ChatUi c){
        LinearLayout area=host(c);if(area==null)return;
        String owner=own(c),peer=string(c,"activePeer"),thread=string(c,"activeThread");
        TextView title=(TextView)read(c,"toolbarTitle");
        if(title!=null)title.setText(display(c,peer,string(c,"activeName")));
        if(!handle(owner)||!ChatHistory.id(thread)||!isOpen(c,owner,thread))return;
        for(int i=area.getChildCount()-1;i>=0;i--){View old=area.getChildAt(i);if(old.getTag(QUEUED)!=null)area.removeViewAt(i);}
        JSONArray entries=queue(a(c),owner,thread);HashSet<String> already=new HashSet<>();
        JSONArray existing=(JSONArray)read(c,"history");
        if(existing!=null)for(int i=0;i<existing.length();i++){JSONObject row=existing.optJSONObject(i);if(row!=null)already.add(row.optString("id"));}
        boolean changed=false;
        for(int i=0;i<entries.length();i++){
            JSONObject entry=entries.optJSONObject(i);if(entry==null)continue;
            String id=entry.optString("id");if(already.contains(id)){entries.remove(i--);changed=true;continue;}
            LinearLayout row=new LinearLayout(a(c));row.setGravity(Gravity.RIGHT|Gravity.CENTER_VERTICAL);row.setPadding(a(c).dp(5),a(c).dp(4),a(c).dp(5),a(c).dp(4));
            row.setTag(QUEUED,id);row.setTag(ROW,id);
            boolean sending=SENDING.contains(owner+"/"+id);
            if(!sending){
                TextView retry=new TextView(a(c));retry.setText("!");retry.setTextColor(Color.WHITE);retry.setGravity(Gravity.CENTER);
                retry.setContentDescription("发送失败，点按重试");
                GradientDrawable red=new GradientDrawable();red.setShape(GradientDrawable.OVAL);red.setColor(0xffc32144);retry.setBackground(red);
                LinearLayout.LayoutParams lp=new LinearLayout.LayoutParams(a(c).dp(25),a(c).dp(25));lp.rightMargin=a(c).dp(7);
                row.addView(retry,lp);retry.setOnClickListener(v->send(c,owner,thread,entry));
            }
            TextView bubble=new TextView(a(c));bubble.setText(entry.optString("body"));bubble.setTextColor(0xff291846);bubble.setTextSize(16);
            bubble.setMaxWidth((int)(a(c).getResources().getDisplayMetrics().widthPixels*.68f));bubble.setPadding(a(c).dp(12),a(c).dp(8),a(c).dp(12),a(c).dp(8));
            GradientDrawable lilac=new GradientDrawable();lilac.setCornerRadius(a(c).dp(13));lilac.setColor(0xffe6d8ff);bubble.setBackground(lilac);
            row.addView(bubble);area.addView(row,new LinearLayout.LayoutParams(-1,-2));
        }
        if(changed)save(a(c),owner,thread,entries);
    }
    static JSONArray order(ChatUi c,JSONArray input,boolean contacts){
        if(input==null)return input;
        List<JSONObject> rows=new ArrayList<>();
        for(int i=0;i<input.length();i++){JSONObject row=input.optJSONObject(i);if(row!=null)rows.add(row);}
        if(contacts){
            Collator pinyin=Collator.getInstance(Locale.SIMPLIFIED_CHINESE);
            rows.sort((x,y)->{int k=pinyin.compare(x.optString("nickname",x.optString("username")),y.optString("nickname",y.optString("username")));return k==0?x.optString("username").compareTo(y.optString("username")):k;});
        } else rows.sort((x,y)->Boolean.compare(pinned(c,y.optString("username")),pinned(c,x.optString("username"))));
        return new JSONArray(rows);
    }
    static void border(ChatUi c,LinearLayout parent,String peer){
        if(!handle(peer)||Boolean.TRUE.equals(read(c,"contactMode")))return;
        boolean pin=pinned(c,peer);
        Object old=parent.getTag(SEPARATOR);
        if(!pin&&Boolean.TRUE.equals(old)){
            View line=new View(a(c));line.setBackgroundColor(0xffb6a3ca);parent.addView(line,new LinearLayout.LayoutParams(-1,a(c).dp(3)));
        }
        parent.setTag(SEPARATOR,pin);
    }
    static void options(ChatUi c){
        String peer=string(c,"activePeer"),owner=own(c);JSONObject thread=(JSONObject)read(c,"thread");
        if(!handle(peer)||!handle(owner)||thread==null)return;
        MainActivity a=a(c);String current=alias(c,peer);boolean pin=pinned(c,peer),mute=muted(a,owner,peer),block=thread.optBoolean("blocked_by_me");
        new AlertDialog.Builder(a).setItems(new String[]{"搜索聊天记录","设置备注",mute?"关闭消息免打扰":"开启消息免打扰",pin?"取消置顶":"置顶聊天","查看对方主页",block?"取消屏蔽":"屏蔽对方"},(dialog,n)->{
            if(!peer.equals(string(c,"activePeer"))||!owner.equals(own(c)))return;
            switch(n){
             case 0:search(c);break;
             case 1:
                EditText text=new EditText(a);text.setSingleLine(true);text.setFilters(new InputFilter[]{new InputFilter.LengthFilter(40)});text.setText(current);
                new AlertDialog.Builder(a).setTitle("设置备注").setMessage("留空可移除备注").setView(text).setNegativeButton("取消",null)
                 .setPositiveButton("保存",(d,z)->{prefs(a).edit().putString(setting(owner,peer,"note"),text.getText().toString().trim()).apply();afterRender(c);refresh(c);}).show();break;
             case 2:prefs(a).edit().putBoolean(setting(owner,peer,"mute"),!mute).apply();a.toast(mute?"已关闭免打扰":"已开启免打扰");break;
             case 3:prefs(a).edit().putBoolean(setting(owner,peer,"pin"),!pin).apply();refresh(c);break;
             case 4:c.profile(peer);break;
             case 5:
                if(block) call(c,"threadAction",new Class<?>[]{String.class},"unblock");
                else new AlertDialog.Builder(a).setTitle("屏蔽对方？").setMessage("屏蔽后双方不能通过这个会话发消息。")
                 .setNegativeButton("取消",null).setPositiveButton("屏蔽",(d,z)->call(c,"threadAction",new Class<?>[]{String.class},"block")).show();
            }
        }).show();
    }
    private static final class Search {
        List<JSONObject> results=new ArrayList<>();int index=0;String query="";
    }
    private static void search(ChatUi c){
        MainActivity a=a(c);String owner=own(c),thread=string(c,"activeThread");
        ChatHistory history=(ChatHistory)read(c,"disk");if(history==null)return;
        LinearLayout controls=a.column();controls.setPadding(a.dp(18),0,a.dp(18),0);
        EditText input=new EditText(a);input.setSingleLine(true);input.setHint("输入关键字");controls.addView(input);
        TextView total=new TextView(a);controls.addView(total);LinearLayout nav=new LinearLayout(a);controls.addView(nav);
        Button prev=new Button(a),next=new Button(a),run=new Button(a);prev.setText("上一个");next.setText("下一个");run.setText("查找");nav.addView(prev);nav.addView(next);nav.addView(run);
        AlertDialog dlg=new AlertDialog.Builder(a).setTitle("搜索聊天记录").setView(controls).setNegativeButton("关闭",null).create();
        Search s=new Search();SEARCHES.put(c,s);
        Runnable update=()->{
            boolean found=!s.results.isEmpty();prev.setEnabled(found&&s.index>0);next.setEnabled(found&&s.index+1<s.results.size());
            total.setText(found?(s.index+1)+" / "+s.results.size():"没有匹配的聊天记录");
            if(found)jump(c,s.results.get(s.index),s.query);
        };
        run.setOnClickListener(v->{
            String q=input.getText().toString().trim();if(q.isEmpty()){input.setError("请输入关键字");return;}
            if(!isOpen(c,owner,thread))return;
            run.setEnabled(false);prev.setEnabled(false);next.setEnabled(false);
            QUERY.execute(()->{
                JSONArray rows=history.page(owner,thread,null,10000);
                List<JSONObject> results=new ArrayList<>();String term=q.toLowerCase(Locale.ROOT);
                for(int i=0;i<rows.length();i++){JSONObject item=rows.optJSONObject(i);if(item!=null&&item.optString("body").toLowerCase(Locale.ROOT).contains(term))results.add(item);}
                results.sort((x,y)->Long.compare(ChatHistory.millis(x.optString("created_at")),ChatHistory.millis(y.optString("created_at"))));
                a.runOnUiThread(()->{if(dlg.isShowing()&&isOpen(c,owner,thread)&&SEARCHES.get(c)==s){
                    s.results=results;s.index=0;s.query=q;run.setEnabled(true);update.run();
                }});
            });
        });
        prev.setEnabled(false);next.setEnabled(false);
        prev.setOnClickListener(v->{if(s.index>0){s.index--;update.run();}});next.setOnClickListener(v->{if(s.index+1<s.results.size()){s.index++;update.run();}});
        dlg.show();if(dlg.getWindow()!=null){dlg.getWindow().setGravity(Gravity.BOTTOM);dlg.getWindow().setLayout(-1,-2);dlg.getWindow().setDimAmount(.12f);}
    }
    private static TextView text(View v,String value){
        if(v instanceof TextView&&value.contentEquals(((TextView)v).getText()))return (TextView)v;
        if(v instanceof ViewGroup){ViewGroup p=(ViewGroup)v;for(int z=0;z<p.getChildCount();z++){TextView t=text(p.getChildAt(z),value);if(t!=null)return t;}}
        return null;
    }
    private static void jump(ChatUi c,JSONObject m,String q){
        LinearLayout p=host(c);if(p==null)return;
        String id=m.optString("id"),body=m.optString("body");View row=p.findViewWithTag(id);
        if(row==null||!id.equals(row.getTag(ROW))){
            JSONArray current=(JSONArray)read(c,"history");JSONArray combined=new JSONArray();boolean seen=false;
            if(current!=null)for(int k=0;k<current.length();k++){JSONObject item=current.optJSONObject(k);if(item==null)continue;
                if(id.equals(item.optString("id")))seen=true;combined.put(item);}
            if(!seen){
                List<JSONObject> sorted=new ArrayList<>();for(int k=0;k<combined.length();k++)sorted.add(combined.optJSONObject(k));sorted.add(m);
                sorted.sort((x,y)->Long.compare(ChatHistory.millis(x.optString("created_at")),ChatHistory.millis(y.optString("created_at"))));
                combined=new JSONArray(sorted);
            }
            write(c,"history",combined);write(c,"visibleStart",0);write(c,"observed","");render(c,false);
            row=null;for(int i=0;i<p.getChildCount();i++)if(id.equals(p.getChildAt(i).getTag(ROW))){row=p.getChildAt(i);break;}
        }
        if(row==null)return;
        ScrollView log=(ScrollView)read(c,"log");View locate=row;
        if(log!=null)log.post(()->log.smoothScrollTo(0,Math.max(0,locate.getTop()-a(c).dp(26))));
        TextView message=text(row,body);if(message==null)return;
        String plain=body.toLowerCase(Locale.ROOT),key=q.toLowerCase(Locale.ROOT);
        List<Integer> positions=new ArrayList<>();for(int i=plain.indexOf(key);i>=0;i=plain.indexOf(key,i+key.length()))if(i+key.length()<=body.length())positions.add(i);
        long marker=SystemClock.uptimeMillis();message.setTag(ROW,marker);
        for(int step=0;step<=7;step++){
            final int level=step;
            message.postDelayed(()->{
                if(!Long.valueOf(marker).equals(message.getTag(ROW)))return;
                if(level==7){message.setText(body);return;}
                SpannableString span=new SpannableString(body);
                for(int at:positions)span.setSpan(new BackgroundColorSpan(Color.argb(255-level*36,255,228,64)),at,at+key.length(),Spanned.SPAN_EXCLUSIVE_EXCLUSIVE);
                message.setText(span);
            },step==0?0:5000+step*120);
        }
    }
}
