package com.dubaocheng.toolkit;

import android.app.AlertDialog;
import android.content.Context;
import android.content.SharedPreferences;
import android.content.res.ColorStateList;
import android.content.res.Configuration;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.graphics.drawable.RippleDrawable;
import android.net.Uri;
import android.os.Handler;
import android.os.Looper;
import android.text.InputFilter;
import android.text.Spannable;
import android.text.TextUtils;
import android.view.Gravity;
import android.view.KeyEvent;
import android.view.View;
import android.view.inputmethod.BaseInputConnection;
import android.view.inputmethod.EditorInfo;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import org.json.JSONArray;
import org.json.JSONObject;
import java.text.SimpleDateFormat;
import java.util.Calendar;
import java.util.LinkedHashMap;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;

final class ChatUi {
    static final String HELP="ai:help", AVATAR="ai:avatar";
    private static final String DM="/api/direct-messages", PROFILE="/api/social-profile";
    private static final String NETWORK="/api/social-profile?network=1", FOLLOW=NETWORK+"&view=friends";
    private static final LinearLayout.LayoutParams MATCH=new LinearLayout.LayoutParams(-1,-2);
    final MainActivity a;
    final Handler ui=new Handler(Looper.getMainLooper());
    final SharedPreferences local;
    private volatile String detailMode="", activePeer="";
    private String activeThread="", activeName="", parentPeer="", observed="", requestInFlight="", draftId="", draftText="";
    private View tabRoot,detailRoot;
    private LinearLayout rows, messages, actions, composer;
    private TextView hint, subtitle, send, toolbarTitle, older;
    private FrameLayout voice;
    private VoiceGlyph voiceIcon;
    private ScrollView log;
    private EditText input;
    private JSONObject thread;
    private boolean contactMode, paused, sending, recording, starting, processing, loadingOlder, hasOlder;
    private long generation, presence;
    private String marked="";
    private JSONArray history=new JSONArray();
    private int visibleStart;
    private final Map<String,JSONObject> byHandle=new LinkedHashMap<>();
    private final Map<String,String> drafts=new LinkedHashMap<>();
    private final Runnable poll=this::refresh;
    ChatUi(MainActivity owner){a=owner;local=a.getSharedPreferences("bowen_chat_v2",Context.MODE_PRIVATE);}
    int dp(int v){return a.dp(v);}
    private boolean night(){return (a.getResources().getConfiguration().uiMode&Configuration.UI_MODE_NIGHT_MASK)==Configuration.UI_MODE_NIGHT_YES;}
    private int bg(){return night()?0xff21182e:0xfff5effd;}
    private int ink(){return night()?0xfffaf4ff:0xff29213b;}
    private int muted(){return night()?0xffd8c9e9:0xff6a5b7d;}
    private int purple(){return night()?0xffdcc2ff:0xff52319c;}
    private int line(){return night()?0xff59436d:0xffded0ef;}
    private int card(){return night()?0xff30243e:0xfffffcff;}
    private int mine(){return night()?0xff563c72:0xffe6d6ff;}
    private static final int YELLOW=0xffffe588;
    private GradientDrawable shape(int fill,int radius,boolean border){
        GradientDrawable d=new GradientDrawable();d.setCornerRadius(dp(radius));d.setColor(fill);
        if(border)d.setStroke(dp(1),line());return d;
    }
    private GradientDrawable gradient(){
        GradientDrawable d=new GradientDrawable(GradientDrawable.Orientation.TL_BR,night()?new int[]{0xff322144,0xff392858}:new int[]{0xfffff0c1,0xffede0ff});
        d.setCornerRadius(dp(17));d.setStroke(dp(1),line());return d;
    }
    private RippleDrawable ripple(int color,int radius,boolean border){
        return new RippleDrawable(ColorStateList.valueOf(night()?0x30ffffff:0x207047b0),shape(color,radius,border),null);
    }
    private final class VoiceGlyph extends View {
        private final android.graphics.Paint p=new android.graphics.Paint(android.graphics.Paint.ANTI_ALIAS_FLAG);
        VoiceGlyph(){super(a);setImportantForAccessibility(IMPORTANT_FOR_ACCESSIBILITY_NO);}
        @Override protected void onDraw(android.graphics.Canvas c){
            c.save();c.scale(getWidth()/24f,getHeight()/24f);p.setColor(purple());p.setStrokeWidth(1.8f);p.setStrokeCap(android.graphics.Paint.Cap.ROUND);
            if(recording){p.setStyle(android.graphics.Paint.Style.FILL);c.drawRoundRect(6,6,18,18,2.2f,2.2f,p);}
            else{
                p.setStyle(android.graphics.Paint.Style.STROKE);c.drawRoundRect(8.5f,3,15.5f,13.5f,3.5f,3.5f,p);
                c.drawArc(5.5f,6,18.5f,17.5f,0,180,false,p);c.drawLine(12,17.5f,12,21,p);c.drawLine(9,21,15,21,p);
            }
            c.restore();
        }
    }
    private LinearLayout column(){LinearLayout x=new LinearLayout(a);x.setOrientation(1);return x;}
    private LinearLayout row(){LinearLayout x=new LinearLayout(a);x.setGravity(Gravity.CENTER_VERTICAL);return x;}
    private TextView text(String value,int size,int color,boolean bold){
        TextView v=new TextView(a);v.setText(value);v.setTextSize(size);v.setTextColor(color);
        if(bold)v.setTypeface(Typeface.DEFAULT,Typeface.BOLD);return v;
    }
    private TextView button(String label,boolean strong,Runnable action){
        TextView v=text(label,14,strong?0xff29213b:purple(),true);v.setGravity(Gravity.CENTER);
        v.setPadding(dp(12),dp(8),dp(12),dp(8));v.setMinHeight(dp(42));v.setBackground(ripple(strong?YELLOW:card(),11,true));
        v.setOnClickListener(w->action.run());return v;
    }
    private void spacer(LinearLayout parent,int height){View v=new View(a);parent.addView(v,new LinearLayout.LayoutParams(1,dp(height)));}
    private void separator(LinearLayout parent){View v=new View(a);v.setBackgroundColor(line());parent.addView(v,new LinearLayout.LayoutParams(-1,dp(1)));}
    private static String name(JSONObject o,String fallback){return o==null?fallback:o.optString("nickname",fallback);}
    private boolean self(String handle){return handle!=null&&handle.equalsIgnoreCase(a.api.username());}
    private boolean ai(String peer){return HELP.equals(peer)||AVATAR.equals(peer);}
    private String aiName(String peer){return HELP.equals(peer)?"网站客服":"Bowen 分身";}
    private static boolean handle(String s){return s!=null&&s.matches("[A-Za-z0-9_]{3,32}");}
    private boolean signed(){return a.loggedIn()&&!a.api.username().isEmpty();}
    private String key(String kind,String x){return a.api.username()+":"+kind+":"+x;}
    private static String en(String s){return Uri.encode(s);}
    private static JSONObject json(Object... kv){JSONObject x=new JSONObject();try{for(int i=0;i<kv.length;i+=2)x.put((String)kv[i],kv[i+1]);}catch(Exception ignored){}return x;}
    private JSONArray cached(String k){
        if(!signed())return new JSONArray();
        try{return new JSONArray(local.getString(k,"[]"));}catch(Exception e){return new JSONArray();}
    }
    private void save(String k,JSONArray arr){
        if(signed())local.edit().putString(k,arr.toString()).apply();
    }
    private static JSONObject obj(JSONArray x,int i){return x==null?null:x.optJSONObject(i);}
    private static boolean attached(View v){return v!=null&&v.isAttachedToWindow();}
    private FrameLayout portrait(String user,String label,int size){
        FrameLayout frame=new FrameLayout(a);frame.setLayoutParams(new LinearLayout.LayoutParams(dp(size),dp(size)));
        frame.setBackground(shape(HELP.equals(user)?YELLOW:mine(),10,false));frame.setClipToOutline(true);
        String initial=label==null||label.trim().isEmpty()?"✦":new String(Character.toChars(label.trim().codePointAt(0)));
        TextView glyph=text(HELP.equals(user)?"★":initial,size>=54?23:17,HELP.equals(user)?0xff29213b:purple(),true);
        glyph.setGravity(Gravity.CENTER);frame.addView(glyph,new FrameLayout.LayoutParams(-1,-1));
        if(!HELP.equals(user)){
            ImageView image=new ImageView(a);image.setScaleType(ImageView.ScaleType.CENTER_CROP);
            frame.addView(image,new FrameLayout.LayoutParams(-1,-1));
            if(AVATAR.equals(user)){
                try(java.io.InputStream stream=a.getAssets().open("bowen-avatar.png")){
                    image.setImageDrawable(android.graphics.drawable.Drawable.createFromStream(stream,null));
                }catch(Exception ignored){}
            }else if(handle(user))a.api.avatar(image,user);
        }
        return frame;
    }
    private LinearLayout banner(String eyebrow,String title,String desc){
        LinearLayout line=row();line.setBackground(gradient());line.setPadding(dp(13),dp(11),dp(13),dp(11));
        FrameLayout mark=portrait(HELP,"",44);line.addView(mark);
        LinearLayout copy=column();LinearLayout.LayoutParams p=new LinearLayout.LayoutParams(0,-2,1);p.leftMargin=dp(11);line.addView(copy,p);
        copy.addView(text(eyebrow,10,purple(),true));copy.addView(text(title,22,ink(),true));
        if(desc!=null)copy.addView(text(desc,13,muted(),false));return line;
    }
    private LinearLayout block(){LinearLayout pane=column();pane.setBackground(shape(card(),16,true));return pane;}
    private void tag(LinearLayout panel,String word){TextView v=text(word,12,purple(),true);v.setPadding(dp(13),dp(12),dp(12),dp(5));panel.addView(v,MATCH);}
    private void note(LinearLayout panel,String label){TextView v=text(label,13,muted(),false);v.setPadding(dp(13),dp(12),dp(12),dp(14));panel.addView(v,MATCH);}
    private void item(LinearLayout parent,String user,String who,String desc,String trailing,Runnable click){
        LinearLayout box=row();box.setMinimumHeight(dp(61));box.setPadding(dp(11),dp(7),dp(10),dp(7));box.setBackground(ripple(Color.TRANSPARENT,11,false));
        box.addView(portrait(user,who,42));
        LinearLayout copy=column();LinearLayout.LayoutParams own=new LinearLayout.LayoutParams(0,-2,1);own.leftMargin=dp(10);box.addView(copy,own);
        TextView name=text(who,16,ink(),true);name.setSingleLine();name.setEllipsize(TextUtils.TruncateAt.END);copy.addView(name);
        if(desc!=null&&!desc.isEmpty()){TextView details=text(desc,13,muted(),false);details.setSingleLine();details.setEllipsize(TextUtils.TruncateAt.END);copy.addView(details);}
        if(trailing!=null&&!trailing.isEmpty()){TextView v=text(trailing,12,purple(),true);v.setPadding(dp(7),0,0,0);box.addView(v);}
        box.setOnClickListener(v->click.run());parent.addView(box,MATCH);separator(parent);
    }
    View chatTab(){return tab(false);}
    View contactsTab(){return tab(true);}
    private View tab(boolean contacts){
        contactMode=contacts;generation++;observed="";detailMode="";detailRoot=null;parentPeer="";
        LinearLayout shell=column();shell.setBackgroundColor(bg());
        if(!signed()){note(shell,"登录后才能使用"+(contacts?"通讯录":"聊天")+"。");tabRoot=shell;return shell;}
        ScrollView scroll=new ScrollView(a);scroll.setFillViewport(false);scroll.setVerticalScrollBarEnabled(false);
        shell.addView(scroll,new LinearLayout.LayoutParams(-1,-1));
        LinearLayout layout=column();layout.setPadding(dp(13),dp(12),dp(13),dp(18));scroll.addView(layout);
        layout.addView(banner("BOWEN / "+(contacts?"CONTACTS":"CHAT"),contacts?"通讯录":"聊天",contacts?"AI 联系人 · 互相关注的好友":"给好友或 AI 发条消息"),MATCH);
        spacer(layout,8);
        layout.addView(button(contacts?"＋ 查找帐号":"＋ 发起聊天",false,()->find(contacts?"查找帐号":"发起聊天")),MATCH);
        spacer(layout,8);rows=column();layout.addView(rows,MATCH);tabRoot=shell;
        renderList(cached(key("list","dm")),cached(key("list","contacts")),"");
        shell.addOnAttachStateChangeListener(new View.OnAttachStateChangeListener(){
            public void onViewAttachedToWindow(View v){if(v==tabRoot)resume();}
            public void onViewDetachedFromWindow(View v){if(v==tabRoot&&detailRoot==null)ui.removeCallbacks(poll);}
        });
        return shell;
    }
    private void find(String title){
        if(!signed())return;
        EditText field=new EditText(a);field.setSingleLine(true);field.setHint("输入账号 ID，例如 @bowen");
        field.setInputType(android.text.InputType.TYPE_CLASS_TEXT|android.text.InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS);
        FrameLayout box=new FrameLayout(a);box.setPadding(dp(20),dp(6),dp(20),0);box.addView(field);
        AlertDialog popup=new AlertDialog.Builder(a).setTitle(title).setView(box).setNegativeButton("取消",null).setPositiveButton("打开主页",null).create();
        popup.setOnShowListener(d->popup.getButton(AlertDialog.BUTTON_POSITIVE).setOnClickListener(v->{
            String id=field.getText().toString().trim().replaceFirst("^@","").toLowerCase(Locale.ROOT);
            if(!handle(id)){field.setError("请输入完整账号 ID");return;}
            popup.dismiss();profile(id);
        }));popup.show();
    }
    void clearAccountCache(){
        String owner=a.api.username();
        if(owner.isEmpty())return;
        String prefix=owner+":";
        SharedPreferences.Editor remove=local.edit();
        for(String key:local.getAll().keySet())if(key.startsWith(prefix))remove.remove(key);
        remove.apply();
        drafts.keySet().removeIf(key->key.startsWith(prefix));
    }
    void deactivate(){generation++;ui.removeCallbacks(poll);abandonComposer();tabRoot=null;detailRoot=null;rows=null;detailMode="";parentPeer="";observed="";byHandle.clear();}
    void pause(){paused=true;ui.removeCallbacks(poll);if(recording||processing){a.cancelSpeech();resetVoice();message("录音已取消。");}}
    void resume(){paused=false;schedule(80);}
    private void schedule(long ms){ui.removeCallbacks(poll);if(!paused&&signed()&&(attached(detailRoot)||attached(tabRoot)))ui.postDelayed(poll,ms);}
    private void refresh(){
        if(paused||!signed())return;
        if("chat".equals(detailMode)&&attached(detailRoot)){
            if(!ai(activePeer)&&!activeThread.isEmpty())getThread(false);
        }else if(detailMode.isEmpty()&&attached(tabRoot))refreshList();
    }
    private void ping(long epoch){
        long now=android.os.SystemClock.elapsedRealtime();if(now-presence<30000&&presence!=0)return;
        presence=now;a.api.post(DM,json("action","presence"),(v,e)->{});
    }
    private void refreshList(){
        long e=generation;boolean contacts=contactMode;
        ping(e);
        a.api.get(DM,(reply,error)->{
            if(!same(e)||!attached(tabRoot)||!detailMode.isEmpty())return;
            JSONArray inbox=reply==null?cached(key("list","dm")):reply.optJSONArray("items");
            if(inbox==null)inbox=new JSONArray();
            if(reply!=null)save(key("list","dm"),inbox);
            JSONArray threadRows=inbox;
            if(!contacts){renderList(inbox,new JSONArray(),error);schedule(3000);return;}
            a.api.get(FOLLOW,(data,issue)->{
                if(!same(e)||!attached(tabRoot)||!detailMode.isEmpty())return;
                JSONArray fresh=data==null?null:data.optJSONArray("items");
                JSONArray friends=fresh==null?cached(key("list","contacts")):fresh;
                if(fresh!=null)save(key("list","contacts"),friends);
                String problem=fresh==null?(issue==null?"好友服务暂未接入试用版":issue):error;
                renderList(threadRows,friends,problem);schedule(6000);
            });
        });
    }
    private boolean same(long e){return signed()&&e==generation;}
    private void renderList(JSONArray inbox,JSONArray friends,String problem){
        if(rows==null)return;
        String snapshot=inbox.toString()+"/"+friends+String.valueOf(problem)+contactMode;
        if(snapshot.equals(observed))return;observed=snapshot;
        rows.removeAllViews();byHandle.clear();
        for(int i=0;i<inbox.length();i++){JSONObject t=obj(inbox,i);if(t!=null&&handle(t.optString("username")))byHandle.put(t.optString("username"),t);}
        if(problem!=null&&!problem.isEmpty())note(rows,problem+" · 暂显示已保存的内容");
        LinearLayout panel=block();rows.addView(panel,MATCH);
        tag(panel,contactMode?"AI 联系人":"AI 会话");
        for(String p:new String[]{HELP,AVATAR}){
            JSONArray h=cached(key("ai",p));JSONObject latest=h.optJSONObject(h.length()-1);
            item(panel,p,aiName(p)+"  (AI)",contactMode?"点开聊天":latest==null?(HELP.equals(p)?"找工具、问用法":"杜岳潼的 AI 分身"):latest.optString("body"),null,()->open(p));
        }
        spacer(rows,8);LinearLayout humans=block();rows.addView(humans,MATCH);tag(humans,contactMode?"好友 · 互相关注":"真人私信");
        if(contactMode){
            if(friends.length()==0)note(humans,"互相关注后，对方会出现在这里。");
            for(int i=0;i<friends.length();i++){
                JSONObject f=obj(friends,i);if(f==null)continue;
                String user=f.optString("username").toLowerCase(Locale.ROOT);if(!handle(user))continue;
                item(humans,user,name(f,user),"@"+user,"›",()->profile(user));
            }
            LinearLayout requests=block();boolean have=false;
            for(JSONObject t:byHandle.values()){
                if(!"pending".equals(t.optString("status")))continue;
                if(!have)tag(requests,"聊天申请");have=true;
                String user=t.optString("username");item(requests,user,name(t,user),status(t),null,()->open(user));
            }
            if(have){spacer(rows,8);rows.addView(requests,MATCH);}
        }else{
            if(byHandle.isEmpty())note(humans,"还没有会话，可以从「发起聊天」开始。");
            for(JSONObject t:byHandle.values()){
                String user=t.optString("username");
                JSONArray h=cached(key("dm",t.optString("id")));JSONObject latest=h.optJSONObject(h.length()-1);
                int count=t.optInt("unread");
                item(humans,user,name(t,user),latest==null?status(t):latest.optString("body"),count>0?(count>99?"99+":""+count):null,()->open(user));
            }
        }
    }
    private static String status(JSONObject t){
        if(t==null)return "";
        if(t.optBoolean("blocked_by_me"))return "已屏蔽";
        String s=t.optString("status");
        if("pending".equals(s))return "incoming".equals(t.optString("direction"))?"收到聊天申请":"等待对方同意";
        if("declined".equals(s))return "对方未接受申请";
        return t.optBoolean("online")?"在线":"";
    }
    void open(String peer){
        if(!signed()||(!ai(peer)&&(!handle(peer)||self(peer))))return;
        if(!ai(peer)){
            peer=peer.toLowerCase(Locale.ROOT);
            JSONObject known=byHandle.get(peer);
            if(known==null){profile(peer);return;}
            showConversation(peer,name(known,peer),known.optString("id"),known);
        }else showConversation(peer,aiName(peer),"",null);
    }
    private void abandonComposer(){
        if("chat".equals(detailMode)&&input!=null&&!activePeer.isEmpty()&&signed()){
            if(drafts.size()>25)drafts.clear();
            drafts.put(key("draft",activePeer),input.getText().toString());
        }
        if(recording||starting||processing)a.cancelSpeech();
        starting=false;recording=false;processing=false;input=null;send=null;voice=null;voiceIcon=null;
    }
    private void beginDetail(String mode){
        generation++;ui.removeCallbacks(poll);abandonComposer();
        detailMode=mode;observed="";requestInFlight="";
    }
    private LinearLayout top(LinearLayout body,String title,String sub,Runnable titleAction,Runnable moreAction){
        LinearLayout bar=row();bar.setPadding(dp(10),dp(8),dp(10),dp(8));bar.setBackground(gradient());
        TextView back=button("‹",false,this::goBack);back.setTextSize(23);back.setContentDescription("返回");bar.addView(back,new LinearLayout.LayoutParams(dp(46),dp(43)));
        LinearLayout name=column();name.setGravity(Gravity.CENTER);name.setPadding(dp(8),0,dp(8),0);
        toolbarTitle=text(title,18,ink(),true);toolbarTitle.setGravity(Gravity.CENTER);toolbarTitle.setSingleLine();toolbarTitle.setEllipsize(TextUtils.TruncateAt.END);
        subtitle=text(sub,12,muted(),false);subtitle.setGravity(Gravity.CENTER);subtitle.setVisibility(sub.isEmpty()?View.GONE:View.VISIBLE);
        name.addView(toolbarTitle,new LinearLayout.LayoutParams(-1,-2));name.addView(subtitle,new LinearLayout.LayoutParams(-1,-2));bar.addView(name,new LinearLayout.LayoutParams(0,-2,1));
        if(titleAction!=null)name.setOnClickListener(v->titleAction.run());
        if(moreAction!=null){TextView more=button("···",false,moreAction);more.setContentDescription("会话设置");bar.addView(more,new LinearLayout.LayoutParams(dp(46),dp(43)));}
        else{View blank=new View(a);bar.addView(blank,new LinearLayout.LayoutParams(dp(46),1));}
        body.addView(bar,MATCH);return bar;
    }
    boolean onBack(){if(detailMode.isEmpty())return false;goBack();return true;}
    private void goBack(){
        if("profile".equals(detailMode)&&!parentPeer.isEmpty()){
            String from=parentPeer;parentPeer="";open(from);return;
        }
        generation++;ui.removeCallbacks(poll);abandonComposer();detailMode="";detailRoot=null;parentPeer="";observed="";
        a.closeDetail();resume();
    }
    private void installDetail(View v){
        detailRoot=v;a.showDetail(v);
        v.addOnAttachStateChangeListener(new View.OnAttachStateChangeListener(){
            public void onViewAttachedToWindow(View view){if(view==detailRoot)schedule(20);}
            public void onViewDetachedFromWindow(View view){if(view==detailRoot)ui.removeCallbacks(poll);}
        });schedule(20);
    }
    private void showConversation(String peer,String label,String threadId,JSONObject current){
        beginDetail("chat");activePeer=peer;activeName=label;activeThread=threadId;thread=current;
        marked="";sending=false;loadingOlder=false;draftId="";draftText="";
        boolean bot=ai(peer);String k=key(bot?"ai":"dm",bot?peer:activeThread);history=cached(k);
        hasOlder=false;visibleStart=Math.max(0,history.length()-30);
        LinearLayout outer=column();outer.setBackgroundColor(bg());
        top(outer,label,bot?"(AI)":status(current),bot?null:()->profile(peer),bot?null:this::conversationOptions);
        actions=row();actions.setVisibility(View.GONE);actions.setPadding(dp(11),dp(4),dp(11),dp(4));outer.addView(actions,MATCH);
        hint=text("",12,muted(),false);hint.setPadding(dp(13),dp(3),dp(13),dp(3));hint.setVisibility(View.GONE);
        hint.setAccessibilityLiveRegion(View.ACCESSIBILITY_LIVE_REGION_POLITE);
        outer.addView(hint,MATCH);
        log=new ScrollView(a);log.setVerticalScrollBarEnabled(false);log.setFillViewport(false);
        messages=column();messages.setPadding(dp(11),dp(5),dp(11),dp(6));log.addView(messages);
        outer.addView(log,new LinearLayout.LayoutParams(-1,0,1));
        separator(outer);composer=row();composer.setBackgroundColor(card());composer.setPadding(dp(8),dp(7),dp(8),dp(7));
        voice=new FrameLayout(a);voice.setContentDescription("语音输入");voice.setFocusable(true);voice.setBackground(ripple(card(),11,true));
        voiceIcon=new VoiceGlyph();voice.addView(voiceIcon,new FrameLayout.LayoutParams(dp(22),dp(22),Gravity.CENTER));
        voice.setOnClickListener(v->mic());composer.addView(voice,new LinearLayout.LayoutParams(dp(48),dp(45)));
        input=new EditText(a);input.setTextColor(ink());input.setHintTextColor(muted());input.setHint("输入消息…");input.setTextSize(16);
        input.setGravity(Gravity.CENTER_VERTICAL|Gravity.START);input.setPadding(dp(12),dp(7),dp(12),dp(7));input.setBackground(shape(bg(),14,true));
        input.setMinHeight(dp(45));input.setMaxLines(4);input.setInputType(android.text.InputType.TYPE_CLASS_TEXT|android.text.InputType.TYPE_TEXT_FLAG_MULTI_LINE);
        input.setFilters(new InputFilter[]{new InputFilter.LengthFilter(HELP.equals(peer)?400:AVATAR.equals(peer)?1000:1000)});
        input.setImeOptions(EditorInfo.IME_ACTION_SEND);input.setText(drafts.getOrDefault(key("draft",peer),""));
        LinearLayout.LayoutParams fill=new LinearLayout.LayoutParams(0,-2,1);fill.leftMargin=dp(6);fill.rightMargin=dp(6);composer.addView(input,fill);
        send=button("发送",true,this::submit);composer.addView(send,new LinearLayout.LayoutParams(-2,dp(45)));
        input.setOnEditorActionListener((v,id,event)->{
            if(id!=EditorInfo.IME_ACTION_SEND||inComposition(input))return false;
            submit();return true;
        });
        input.setOnKeyListener((v,key,event)->{
            if((key!=KeyEvent.KEYCODE_ENTER&&key!=KeyEvent.KEYCODE_NUMPAD_ENTER)||event.isShiftPressed()||inComposition(input))return false;
            if(event.getAction()==KeyEvent.ACTION_DOWN&&event.getRepeatCount()==0)submit();return true;
        });
        outer.addView(composer,MATCH);
        showThreadState();renderMessages(true);
        installDetail(outer);
    }
    private static boolean inComposition(EditText v){
        if(v==null||!(v.getText() instanceof Spannable))return false;
        return BaseInputConnection.getComposingSpanStart(v.getText())>=0||BaseInputConnection.getComposingSpanEnd(v.getText())>=0;
    }
    private void showThreadState(){
        if(composer==null||actions==null)return;
        boolean can=ai(activePeer)||thread!=null&&thread.optBoolean("can_send");
        composer.setVisibility(can?View.VISIBLE:View.GONE);
        String state=ai(activePeer)?"(AI)":status(thread);subtitle.setText(state);subtitle.setVisibility(state.isEmpty()?View.GONE:View.VISIBLE);
        actions.removeAllViews();actions.setVisibility(View.GONE);
        if(thread==null)return;
        String stat=thread.optString("status");
        if(thread.optBoolean("blocked_by_me")){
            actions.setVisibility(View.VISIBLE);actions.addView(button("取消屏蔽",false,()->threadAction("unblock")));
        }else if("pending".equals(stat)&&"incoming".equals(thread.optString("direction"))){
            actions.setVisibility(View.VISIBLE);actions.addView(button("同意聊天",true,()->threadAction("accept")));
            View gap=new View(a);actions.addView(gap,new LinearLayout.LayoutParams(dp(7),1));actions.addView(button("拒绝",false,()->threadAction("decline")));
        }
    }
    private void conversationOptions(){
        if(thread==null)return;
        boolean blocked=thread.optBoolean("blocked_by_me");
        new AlertDialog.Builder(a).setItems(new String[]{"查看对方主页",blocked?"取消屏蔽":"屏蔽对方"},(dialog,which)->{
            if(which==0)profile(activePeer);else if(blocked)threadAction("unblock");
            else new AlertDialog.Builder(a).setTitle("屏蔽对方？").setMessage("屏蔽后，双方不能再通过这个会话发消息。").setNegativeButton("取消",null)
                    .setPositiveButton("屏蔽",(d,i)->threadAction("block")).show();
        }).show();
    }
    private void threadAction(String op){
        if(!signed()||activeThread.isEmpty()||!requestInFlight.isEmpty())return;
        String id=activeThread;long e=generation;requestInFlight=op;
        a.api.post(DM,json("action",op,"id",id),(result,error)->{
            if(!same(e)||!id.equals(activeThread))return;requestInFlight="";
            if(error!=null){message(error);return;}
            getThread(true);
        });
    }
    private void message(String text){
        if(hint==null)return;
        hint.setText(text==null?"":text);hint.setVisibility(text==null||text.isEmpty()?View.GONE:View.VISIBLE);
    }
    private void resetVoice(){starting=false;recording=false;processing=false;voiceState();}
    private void voiceState(){
        if(voice==null||send==null)return;
        voiceIcon.invalidate();voice.setContentDescription(recording?"停止录音":"语音输入");
        voice.setEnabled(!sending&&!starting&&!processing);
        voice.setAlpha(voice.isEnabled()?1f:.55f);send.setEnabled(!sending&&!starting&&!recording&&!processing);
        send.setAlpha(send.isEnabled()?1f:.55f);
    }
    private void mic(){
        if(!signed()||input==null||!attached(detailRoot)||sending)return;
        if(recording){recording=false;processing=true;voiceState();message("本机转写中…");a.stopSpeech();return;}
        if(starting||processing)return;
        long e=generation;starting=true;a.hideKeyboard();voiceState();message("正在打开麦克风…");
        a.speech(()->{if(same(e)&&input!=null){starting=false;recording=true;voiceState();message("正在录音 · 最长 20 秒，点方块停止");}},
            words->{if(same(e)&&input!=null){
                resetVoice();String fix=words==null?"":words.trim();
                if(fix.isEmpty()){message("没听清，再说一次吧。");return;}
                int at=Math.max(0,input.getSelectionStart()), end=Math.max(at,input.getSelectionEnd());
                if(at==input.length()&&at>0&&!Character.isWhitespace(input.getText().charAt(at-1)))fix=" "+fix;
                input.getText().replace(at,end,fix);
                message("文字已填入，确认后再发送。");
            }},
            what->{if(same(e)){resetVoice();message(what==null?"无法录音，请重试。":what);}}
        );
    }
    private void submit(){
        if(!signed()||input==null||sending||recording||starting||processing||!attached(detailRoot))return;
        String message=input.getText().toString().trim();if(message.isEmpty()){input.setError("请输入消息");return;}
        if(ai(activePeer)){submitAi(message);return;}
        if(thread==null||!thread.optBoolean("can_send")||activeThread.isEmpty())return;
        sending=true;voiceState();message(null);
        String id=activeThread, clientId=message.equals(draftText)&&!draftId.isEmpty()?draftId:UUID.randomUUID().toString();
        draftId=clientId;draftText=message;long e=generation;
        a.api.post(DM,json("action","send","id",id,"body",message,"message",clientId),(result,error)->{
            if(!same(e)||!id.equals(activeThread))return;
            sending=false;voiceState();
            if(error!=null){message(error);return;}
            if(input!=null&&message.equals(input.getText().toString().trim()))input.setText("");
            draftId="";draftText="";getThread(true);
        });
    }
    private void submitAi(String msg){
        String peer=activePeer,k=key("ai",peer);
        long e=generation;boolean help=HELP.equals(peer);
        sending=true;voiceState();message("正在回复…");input.setText("");
        JSONArray recent=new JSONArray();
        for(int i=Math.max(0,history.length()-(help?6:8));i<history.length();i++){
            JSONObject m=history.optJSONObject(i);if(m==null)continue;
            String content=m.optString("body");
            if(help&&content.length()>400)content=content.substring(0,400);
            recent.put(json("role",m.optBoolean("mine")?"user":"assistant","content",content));
        }
        JSONObject payload;
        if(help)payload=json("question",msg,"history",recent);
        else{recent.put(json("role","user","content",msg));payload=json("messages",recent);}
        JSONObject pending=localMessage(msg,true);
        history.put(pending);renderMessages(true);
        a.api.post(help?"/api/site-help":"/api/deepseek-avatar",payload,(data,error)->{
            if(!same(e)||!peer.equals(activePeer))return;
            sending=false;voiceState();
            String answer=data==null?"":data.optString(help?"answer":"reply").trim();
            if(error!=null||answer.isEmpty()){
                if(history.optJSONObject(history.length()-1)==pending)history.remove(history.length()-1);
                if(TextUtils.isEmpty(input.getText()))input.setText(msg);
                renderMessages(false);message(error==null?"没有收到回复，请重试。":error);return;
            }
            history.put(localMessage(answer,false));
            while(history.length()>120)history.remove(0);
            save(k,history);message(null);renderMessages(true);
        });
    }
    private static JSONObject localMessage(String body,boolean mine){
        String time=new SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSSXXX",Locale.US).format(new java.util.Date());
        return json("id",UUID.randomUUID().toString(),"body",body,"mine",mine,"created_at",time);
    }
    private void getThread(boolean immediate){
        if(!signed()||activeThread.isEmpty()||!attached(detailRoot))return;
        String id=activeThread,peer=activePeer;long e=generation;ping(e);
        a.api.get(DM+"?thread="+en(id),(reply,error)->{
            if(!same(e)||!id.equals(activeThread)||!"chat".equals(detailMode))return;
            if(error!=null){if(!recording&&!starting&&!processing)message(error+" · 仍可看已保存的消息");schedule(4000);return;}
            if(reply==null){schedule(4000);return;}
            JSONObject next=reply.optJSONObject("thread");
            JSONArray items=reply.optJSONArray("messages");
            if(next==null||items==null){schedule(4000);return;}
            if(!recording&&!starting&&!processing&&hint.getText().toString().endsWith("仍可看已保存的消息"))message(null);
            String oldState=thread==null?"":status(thread)+"|"+thread.optBoolean("can_send")+"|"+thread.optString("status");
            thread=next;byHandle.put(peer,next);
            String newState=status(thread)+"|"+thread.optBoolean("can_send")+"|"+thread.optString("status");
            if(!newState.equals(oldState))showThreadState();
            String nextName=name(next,peer);
            if(!nextName.equals(activeName)){activeName=nextName;toolbarTitle.setText(nextName);observed="";}
            boolean before=hasOlder;
            if(history.length()<=30)hasOlder=reply.optBoolean("has_more");
            LinkedHashMap<String,JSONObject> merged=new LinkedHashMap<>();
            for(int i=0;i<history.length();i++){JSONObject m=obj(history,i);if(m!=null&&!m.optString("id").isEmpty())merged.put(m.optString("id"),m);}
            for(int i=items.length()-1;i>=0;i--){JSONObject m=obj(items,i);if(m!=null&&!m.optString("id").isEmpty())merged.put(m.optString("id"),m);}
            JSONArray ordered=new JSONArray();for(JSONObject m:merged.values())ordered.put(m);
            // Re-sort when a stale cache and the first server page did not overlap.
            if(history.length()>0&&items.length()>0)ordered=chronological(ordered);
            boolean changed=!ordered.toString().equals(history.toString());
            history=ordered;save(key("dm",id),cap(history,120));
            if(changed||before!=hasOlder||immediate)renderMessages(immediate||nearEnd());
            JSONObject newest=obj(items,0);
            if(next.optInt("unread")>0&&newest!=null&&!marked.equals(newest.optString("id"))&&nearEnd()){
                String mid=newest.optString("id");marked=mid;
                a.api.post(DM,json("action","read","id",id,"message",mid),(v,err)->{if(same(e)&&err!=null&&mid.equals(marked))marked="";});
            }
            schedule(2500);
        });
    }
    private static JSONArray cap(JSONArray source,int limit){
        JSONArray r=new JSONArray();for(int i=Math.max(0,source.length()-limit);i<source.length();i++)r.put(source.opt(i));return r;
    }
    private static JSONArray chronological(JSONArray source){
        java.util.ArrayList<JSONObject> rows=new java.util.ArrayList<>();
        for(int i=0;i<source.length();i++){JSONObject m=obj(source,i);if(m!=null)rows.add(m);}
        rows.sort((l,r)->{
            int time=Long.compare(when(l.optString("created_at")),when(r.optString("created_at")));
            return time==0?l.optString("id").compareTo(r.optString("id")):time;
        });
        JSONArray result=new JSONArray();for(JSONObject m:rows)result.put(m);return result;
    }
    private static long when(String stamp){
        if(stamp==null||stamp.isEmpty())return 0;
        try{
            String normalized=stamp.replaceFirst("(\\.\\d{3})\\d+(?=Z|[+-])","$1");
            SimpleDateFormat parser=new SimpleDateFormat(normalized.indexOf('.')>=0?"yyyy-MM-dd'T'HH:mm:ss.SSSXXX":"yyyy-MM-dd'T'HH:mm:ssXXX",Locale.US);
            java.util.Date parsed=parser.parse(normalized);return parsed==null?0:parsed.getTime();
        }catch(Exception e){return 0;}
    }
    private static String date(long stamp){
        if(stamp<1)return "";
        Calendar day=Calendar.getInstance(), m=Calendar.getInstance();m.setTimeInMillis(stamp);
        boolean today=day.get(Calendar.YEAR)==m.get(Calendar.YEAR)&&day.get(Calendar.DAY_OF_YEAR)==m.get(Calendar.DAY_OF_YEAR);
        String pat=today?"HH:mm":day.get(Calendar.YEAR)==m.get(Calendar.YEAR)?"M月d日 HH:mm":"yyyy年M月d日 HH:mm";
        return new SimpleDateFormat(pat,Locale.getDefault()).format(new java.util.Date(stamp));
    }
    private boolean nearEnd(){
        return log!=null&&messages!=null&&messages.getHeight()-log.getHeight()-log.getScrollY()<dp(90);
    }
    private void renderMessages(boolean bottom){
        if(messages==null)return;
        String key=history.toString()+"|"+visibleStart+"|"+hasOlder+"|"+activeName;
        if(key.equals(observed))return;observed=key;
        messages.removeAllViews();
        if(visibleStart>0||hasOlder){
            older=button("更早的消息",false,this::loadOlder);
            LinearLayout.LayoutParams p=new LinearLayout.LayoutParams(-2,-2);p.gravity=Gravity.CENTER_HORIZONTAL;
            p.bottomMargin=dp(5);messages.addView(older,p);
        }
        if(history.length()==0){
            String start=HELP.equals(activePeer)?"你好，有什么工具想了解？":AVATAR.equals(activePeer)?"我是 Bowen 分身。来聊聊吧。":"还没有消息。";
            TextView tip=text(start,13,muted(),false);tip.setGravity(Gravity.CENTER);tip.setPadding(0,dp(15),0,0);messages.addView(tip,MATCH);
        }
        long last=0;
        for(int i=visibleStart;i<history.length();i++){
            JSONObject m=obj(history,i);if(m==null)continue;
            long time=when(m.optString("created_at"));
            if(time>0&&(last==0||time-last>=300000)){
                TextView ts=text(date(time),11,muted(),false);ts.setGravity(Gravity.CENTER);ts.setPadding(0,dp(8),0,dp(5));messages.addView(ts,MATCH);
            }
            last=time;
            boolean own=m.optBoolean("mine");String who=own?a.api.username():activePeer;
            String display=own?name(a.api.cachedAccount(),who):activeName;
            LinearLayout group=row();group.setGravity(Gravity.TOP|(own?Gravity.RIGHT:Gravity.LEFT));group.setPadding(0,dp(3),0,dp(4));
            FrameLayout av=portrait(who,display,37);
            if(!own&&!ai(who))av.setOnClickListener(v->profile(who));
            TextView bubble=text(m.optString("body"),16,ink(),false);bubble.setTextIsSelectable(true);
            bubble.setMaxWidth(Math.max(dp(125),a.getResources().getDisplayMetrics().widthPixels-dp(113)));
            bubble.setPadding(dp(11),dp(7),dp(11),dp(7));bubble.setBackground(shape(own?mine():card(),11,false));
            LinearLayout.LayoutParams p=new LinearLayout.LayoutParams(-2,-2);
            if(own){p.rightMargin=dp(7);group.addView(bubble,p);group.addView(av);}
            else{group.addView(av);p.leftMargin=dp(7);group.addView(bubble,p);}
            messages.addView(group,MATCH);
        }
        if(bottom){ScrollView current=log;current.post(()->{if(current==log)current.scrollTo(0,messages.getHeight());});}
    }
    private void loadOlder(){
        if(loadingOlder)return;
        int oldHeight=messages.getHeight();
        if(visibleStart>0){
            visibleStart=Math.max(0,visibleStart-30);renderMessages(false);keepPosition(oldHeight);return;
        }
        if(!hasOlder||activeThread.isEmpty())return;
        JSONObject oldest=obj(history,0);
        if(oldest==null)return;
        loadingOlder=true;long e=generation;String id=activeThread;
        String url=DM+"?thread="+en(id)+"&before="+en(oldest.optString("created_at"))+"&prior="+en(oldest.optString("id"));
        a.api.get(url,(res,error)->{
            if(!same(e)||!id.equals(activeThread))return;
            loadingOlder=false;
            if(error!=null){message(error);return;}
            JSONArray page=res==null?null:res.optJSONArray("messages");
            if(page==null)return;
            hasOlder=res.optBoolean("has_more");LinkedHashMap<String,JSONObject> merge=new LinkedHashMap<>();
            for(int i=page.length()-1;i>=0;i--){JSONObject o=obj(page,i);if(o!=null)merge.put(o.optString("id"),o);}
            for(int i=0;i<history.length();i++){JSONObject o=obj(history,i);if(o!=null)merge.put(o.optString("id"),o);}
            JSONArray all=new JSONArray();for(JSONObject m:merge.values())all.put(m);history=all;
            renderMessages(false);keepPosition(oldHeight);
        });
    }
    private void keepPosition(int oldHeight){ScrollView current=log;LinearLayout container=messages;current.post(()->{
        if(current==log&&container==messages)current.scrollTo(0,Math.max(0,container.getHeight()-oldHeight));
    });}
    void profile(String handle){
        if(!signed()||!handle(handle))return;
        final String who=handle.toLowerCase(Locale.ROOT);
        String origin="chat".equals(detailMode)?activePeer:parentPeer;
        beginDetail("profile");parentPeer=origin;long e=generation;
        LinearLayout outer=column();outer.setBackgroundColor(bg());top(outer,self(who)?"我的主页":"个人主页","",null,null);
        ScrollView sc=new ScrollView(a);outer.addView(sc,new LinearLayout.LayoutParams(-1,0,1));
        LinearLayout info=column();info.setPadding(dp(13),dp(13),dp(13),dp(16));sc.addView(info);
        installDetail(outer);
        JSONObject cachedProfile;
        try{cachedProfile=new JSONObject(local.getString(key("profile",who),"{}"));}catch(Exception ignored){cachedProfile=new JSONObject();}
        JSONObject existing=cachedProfile;
        showProfile(info,who,existing,null,"正在加载主页…");
        a.api.get(PROFILE+"?user="+en(who),(acct,issue)->{
            if(!same(e)||!"profile".equals(detailMode))return;
            JSONObject display=acct==null?existing:acct;
            if(acct!=null)local.edit().putString(key("profile",who),acct.toString()).apply();
            showProfile(info,who,display,null,issue);
            refreshNetwork(info,who,display,e,issue);
        });
    }
    private void refreshNetwork(LinearLayout panel,String who,JSONObject account,long e,String profileIssue){
        a.api.get(NETWORK+"&user="+en(who),(network,error)->{
            if(!same(e)||!"profile".equals(detailMode))return;
            boolean available=network!=null&&network.has("following_count")&&network.has("follower_count")&&network.has("friend");
            showProfile(panel,who,account,available?network:null,available?profileIssue:"关注和粉丝服务暂未接入或不可用。");
        });
    }
    private void showProfile(LinearLayout panel,String user,JSONObject account,JSONObject network,String issue){
        panel.removeAllViews();
        String who=name(account,name(network,user));boolean own=self(user);
        LinearLayout hero=row();hero.setBackground(gradient());hero.setPadding(dp(13),dp(12),dp(13),dp(12));
        hero.addView(portrait(user,who,61));LinearLayout copy=column();LinearLayout.LayoutParams lp=new LinearLayout.LayoutParams(0,-2,1);lp.leftMargin=dp(11);hero.addView(copy,lp);
        copy.addView(text(who,22,ink(),true));copy.addView(text("@"+user+(account.optBoolean("is_member")?"  ·  会员":""),13,purple(),true));panel.addView(hero,MATCH);
        spacer(panel,9);
        LinearLayout tiles=row();tiles.setBackground(shape(card(),14,true));
        statistic(tiles,network,"following_count","关注");statistic(tiles,network,"follower_count","粉丝");statistic(tiles,account,"posts","动态");statistic(tiles,account,"likes","获赞");
        panel.addView(tiles,MATCH);
        if(issue!=null&&!issue.isEmpty())note(panel,issue);
        if(own)return;
        if(account.optString("username").isEmpty()&&network==null)return;
        boolean blocked=network!=null&&network.optBoolean("blocked");
        boolean friend=network!=null&&network.optBoolean("friend")&&!blocked;
        JSONObject known=byHandle.get(user);
        spacer(panel,8);
        if(network!=null&&!blocked){
            boolean following=network.optBoolean("following");
            if(friend)note(panel,"你们已互相关注，可以直接聊天。");
            else if(network.optBoolean("follows_you"))note(panel,"对方已关注你。回关后成为好友。");
            long e=generation;
            TextView follow=button(following?"取消关注":"关注",!following,()->{
                if(!same(e)||!requestInFlight.isEmpty())return;requestInFlight="follow";
                a.api.post(NETWORK,json("user",user,"follow",!following),(data,error)->{
                    if(!same(e))return;requestInFlight="";
                    if(error!=null){showProfile(panel,user,account,network,error);return;}
                    showProfile(panel,user,account,data,null);
                });
            });
            panel.addView(follow,MATCH);spacer(panel,7);
        }
        if(blocked){note(panel,"当前不能关注或发起聊天。");return;}
        String dmLabel=known==null?(friend?"发消息":"申请聊天"):"打开会话";
        panel.addView(button(dmLabel,true,()->{
            if(known!=null){showConversation(user,who,known.optString("id"),known);return;}
            if(friend){openFriend(panel,user,who,account,network);return;}
            new AlertDialog.Builder(a).setTitle("发起聊天申请").setMessage("不需要先关注。对方接受后，你们就可以发消息。").setNegativeButton("取消",null)
                    .setPositiveButton("发出申请",(d,w)->startThread(panel,user,who,false,account,network)).show();
        }),MATCH);
    }
    private void statistic(LinearLayout row,JSONObject data,String key,String label){
        LinearLayout tile=column();tile.setGravity(Gravity.CENTER);tile.setPadding(dp(6),dp(8),dp(6),dp(8));
        String count=data==null||!data.has(key)?"—":Long.toString(data.optLong(key,0));
        TextView top=text(count,18,ink(),true);top.setGravity(Gravity.CENTER);
        TextView under=text(label,12,muted(),false);under.setGravity(Gravity.CENTER);
        tile.addView(top);tile.addView(under);row.addView(tile,new LinearLayout.LayoutParams(0,-2,1));
    }
    private void openFriend(LinearLayout pane,String user,String who,JSONObject account,JSONObject network){
        String threadId=network.optString("thread_id");
        if(threadId.matches("[0-9a-fA-F-]{36}")){showConversation(user,who,threadId,byHandle.get(user));return;}
        startThread(pane,user,who,true,account,network);
    }
    private void startThread(LinearLayout pane,String user,String who,boolean friend,JSONObject account,JSONObject network){
        long e=generation;if(!same(e)||!requestInFlight.isEmpty())return;requestInFlight="chat";
        a.api.post(DM,json("action",friend?"friend_open":"request","handle",user),(res,error)->{
            if(!same(e))return;requestInFlight="";
            String id=res==null?"":res.optString("id");
            if(error!=null||id.isEmpty()){showProfile(pane,user,account,network,error==null?"未能打开会话，请重试。":error);return;}
            showConversation(user,who,id,null);
        });
    }
}
