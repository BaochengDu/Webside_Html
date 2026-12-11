package com.dubaocheng.toolkit;

import android.app.AlertDialog;
import android.content.SharedPreferences;
import android.graphics.drawable.GradientDrawable;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import org.json.JSONArray;
import org.json.JSONObject;
import java.util.HashSet;

final class NextAccountUi {
    static final String COUNT_ENDPOINT="/api/social-profile?network=1";
    static final String RESULTS_ENDPOINT="/api/cloud-session";
    static final String PREF="tongchat-own-network-counts-v1";
    static final String FOLLOW="following_count", FANS="follower_count";
    static final int INK=0xff241935, MUTED=0xff655777, PURPLE=0xff5330b8,
            SURFACE=0xfffffdff, PAGE=0xfff7f2fc, LINE=0xffe2d6ee;
    private NextAccountUi(){}
    static boolean handle(String value){return value!=null&&value.matches("[a-z0-9_]{3,32}");}
    static long count(JSONObject json,String name){
        if(json==null)return -1;
        Object raw=json.opt(name);
        if(!(raw instanceof Number))return -1;
        double value=((Number)raw).doubleValue();
        long whole=((Number)raw).longValue();
        return !Double.isNaN(value)&&!Double.isInfinite(value)&&value==whole&&whole>=0&&whole<=9007199254740991L?whole:-1;
    }
    static String status(String key){
        switch(key){
            case "new": return "已提交";
            case "in_review": return "处理中";
            case "resolved": return "已处理";
            case "closed": return "已关闭";
            default: return "";
        }
    }
    static String followPath(boolean followers,String after){
        String base=COUNT_ENDPOINT+"&view="+(followers?"my_followers":"my_following");
        return handle(after)?base+"&after="+after:base;
    }
    static boolean category(String key){return "complaint".equals(key)||"appeal".equals(key);}
    static String bounded(String value,int max){
        if(value==null)return "";
        String t=value.trim();
        return t.length()<=max?t:t.substring(0,max)+"…";
    }
    static String date(String value){
        String s=bounded(value,40);
        return s.length()>=10&&s.substring(0,10).matches("[0-9]{4}-[0-9]{2}-[0-9]{2}")?s.substring(0,10):"";
    }
    private static final class Session {
        final MainActivity a;
        final Api api;
        final String viewer;
        final long version;
        Session(MainActivity a){
            this.a=a;api=a.api;viewer=api==null?"":api.username();
            version=api==null?-1:api.subtitleCloudSession();
        }
        boolean live(){
            return api!=null && a.api==api && handle(viewer)&&!a.isFinishing()&&!a.isDestroyed()&&a.loggedIn()
                && viewer.equals(api.username())&&version==api.subtitleCloudSession();
        }
        SharedPreferences cache(){return a.getSharedPreferences(PREF,0);}
        String key(String name){return viewer+":"+name;}
    }
    static void bindCounts(MainActivity a,TextView following,TextView fans){
        Session s=new Session(a);
        if(!s.live())return;
        bindTile(s,following,false);
        bindTile(s,fans,true);
        try{
            SharedPreferences pref=s.cache();
            setNumber(following,pref.getLong(s.key(FOLLOW),-1));
            setNumber(fans,pref.getLong(s.key(FANS),-1));
        }catch(RuntimeException ignored){}
        s.api.get(COUNT_ENDPOINT,(json,error)->{
            if(!s.live()||error!=null||json==null||!json.optBoolean("self")||!s.viewer.equals(json.optString("username")))return;
            long f=count(json,FOLLOW),n=count(json,FANS);
            try{
                SharedPreferences.Editor edit=s.cache().edit();
                if(f>=0)edit.putLong(s.key(FOLLOW),f);
                if(n>=0)edit.putLong(s.key(FANS),n);
                if(f>=0||n>=0)edit.apply();
            }catch(RuntimeException ignored){}
            setNumber(following,f);setNumber(fans,n);
        });
    }
    private static void setNumber(TextView view,long n){if(n>=0)view.setText(Long.toString(n));}
    private static void bindTile(Session scope,TextView number,boolean followers){
        View touch=number.getParent() instanceof View?(View)number.getParent():number;
        touch.setFocusable(true);
        touch.setContentDescription(followers?"查看我的粉丝":"查看我的关注");
        touch.setOnClickListener(v->{if(scope.live())new Results(scope,followers?2:1).open();});
    }

    static void addComplaintResults(MainActivity a,LinearLayout list){
        LinearLayout tile=a.column();
        pad(a,tile,13,10);
        tile.setBackground(shape(a,SURFACE));
        tile.setFocusable(true);
        TextView title=a.label("投诉结果",16,INK,true);
        tile.addView(title);
        TextView info=a.label("查看我的投诉处理进度与回复",12,MUTED,false);
        tile.addView(info);
        tile.setOnClickListener(v->{
            Session s=new Session(a);
            if(!s.live()){
                new AlertDialog.Builder(a).setTitle("投诉结果").setMessage("请先登录，再查看自己的投诉结果。").setPositiveButton("知道了",null).show();
                return;
            }
            new Results(s,0).open();
        });
        a.add(list,tile,7);
    }

    private static final class Results{
        final Session session;
        final MainActivity a;
        final int mode;
        final LinearLayout content;
        final TextView note,more;
        final HashSet<String> seen=new HashSet<>();
        String cursor="";
        int count=0,loadId=0;
        boolean busy=false;
        Results(Session s,int mode){
            this.session=s;this.a=s.a;this.mode=mode;
            content=a.column();
            note=a.label("",13,MUTED,false);
            more=a.label("加载更多",15,PURPLE,true);
        }
        void open(){
            if(!session.live())return;
            String title=mode==0?"投诉结果":mode==1?"我关注的人":"我的粉丝";
            LinearLayout frame=a.column();
            frame.setBackgroundColor(Appearance.color(a,PAGE));
            frame.addView(Appearance.header(a,title,true,"刷新",this::reset));
            ScrollView scroll=new ScrollView(a);
            scroll.setFillViewport(true);
            frame.addView(scroll,new LinearLayout.LayoutParams(-1,0,1f));
            scroll.addView(content,new ScrollView.LayoutParams(-1,-2));
            pad(a,content,14,10);
            a.v205Detail(frame,mode==0?a::nextAbout:a::v205ShowMe);
            reset();
        }
        void reset(){
            if(!session.live())return;
            busy=false;cursor="";count=0;seen.clear();
            content.removeAllViews();
            a.add(content,note,5);
            load();
        }
        void load(){
            if(busy||!session.live())return;
            busy=true;
            final int id=++loadId;
            note.setVisibility(View.VISIBLE);
            note.setText(count==0?"正在加载…":"正在加载更多…");
            more.setVisibility(View.GONE);
            if(mode!=0){
                session.api.get(followPath(mode==2,cursor),(json,error)->receive(id,json,error));
                return;
            }
            try{
                JSONObject payload=new JSONObject().put("action","complaint_results").put("args",new JSONObject());
                session.api.put(RESULTS_ENDPOINT,payload,(json,error)->receive(id,json,error));
            }catch(org.json.JSONException invalid){receive(id,null,"暂时无法载入。");}
        }
        void receive(int id,JSONObject data,String error){
            if(id!=loadId)return;
            busy=false;
            if(!content.isAttachedToWindow())return;
            if(!session.live()){
                content.removeAllViews();
                a.add(content,a.label("登录状态已变更，请返回后重试。",13,MUTED,false),5);
                return;
            }
            JSONArray items=data==null?null:data.optJSONArray("items");
            if(error!=null||items==null){
                note.setText("暂时无法载入，请重试。");note.setVisibility(View.VISIBLE);
                showMore("重试");return;
            }
            String last="";
            for(int i=0;i<Math.min(items.length(),100);i++){
                JSONObject row=items.optJSONObject(i);
                if(row==null)continue;
                if(mode==0)showResult(row);
                else {
                    String username=row.optString("username");
                    if(!handle(username))continue;
                    last=username;
                    if(seen.add(username))showPerson(row,username);
                }
            }
            note.setText(count==0?(mode==0?"还没有投诉记录。":mode==1?"你还没有关注任何人。":"你还没有粉丝。"):"");
            note.setVisibility(count==0?View.VISIBLE:View.GONE);
            if(mode!=0&&data.optBoolean("has_more")&&handle(last)&&!last.equals(cursor)){
                cursor=last;showMore("加载更多");
            }
        }
        void showMore(String label){
            more.setText(label);more.setVisibility(View.VISIBLE);more.setGravity(android.view.Gravity.CENTER);
            more.setMinHeight(a.dp(48));
            more.setFocusable(true);
            more.setOnClickListener(v->load());
            if(more.getParent()==content)content.removeView(more);
            a.add(content,more,8);
        }
        LinearLayout addCard(){
            LinearLayout row=a.column();pad(a,row,12,10);row.setBackground(shape(a,SURFACE));
            if(more.getParent()==content){content.removeView(more);}
            a.add(content,row,8);count++;return row;
        }
        void showPerson(JSONObject result,String user){
            LinearLayout row=addCard();
            String nick=bounded(result.optString("nickname"),80);
            row.addView(a.label(nick.isEmpty()?user:nick,16,INK,true));
            a.add(row,a.label("@"+user,12,MUTED,false),3);
        }
        void showResult(JSONObject result){
            String kind=result.optString("category"),state=status(result.optString("status"));
            String key=result.optString("id");
            if(!category(kind)||state.isEmpty()||key.isEmpty()||!seen.add(key))return;
            LinearLayout row=addCard();
            String title=bounded(result.optString("subject"),160);
            row.addView(a.label(title.isEmpty()?("appeal".equals(kind)?"申诉":"投诉"):title,16,INK,true));
            String made=date(result.optString("created_at"));
            a.add(row,a.label(state+(made.isEmpty()?"":"  ·  "+made),13,PURPLE,true),5);
            String reply=bounded(result.optString("resolution_reply"),1400);
            if(!reply.isEmpty()){
                String date=date(result.optString("resolved_at"));
                a.add(row,a.label("站长回复"+(date.isEmpty()?"":"  ·  "+date),13,MUTED,true),9);
                a.add(row,a.label(reply,14,INK,false),4);
            }
        }
    }
    private static void pad(MainActivity a,View v,int x,int y){v.setPadding(a.dp(x),a.dp(y),a.dp(x),a.dp(y));}
    private static GradientDrawable shape(MainActivity a,int color){
        GradientDrawable card=new GradientDrawable();
        card.setColor(Appearance.color(a,color));
        card.setCornerRadius(a.dp(12));
        card.setStroke(Math.max(1,a.dp(1)),Appearance.color(a,LINE));
        return card;
    }
}
