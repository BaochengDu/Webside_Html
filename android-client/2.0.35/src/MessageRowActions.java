package com.dubaocheng.toolkit;

import android.app.AlertDialog;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Context;
import android.database.Cursor;
import android.database.sqlite.SQLiteDatabase;
import android.content.ContentValues;
import android.graphics.Color;
import android.graphics.drawable.GradientDrawable;
import android.os.Handler;
import android.os.Looper;
import android.text.TextUtils;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.view.inputmethod.InputMethodManager;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.ScrollView;
import android.widget.LinearLayout;
import android.widget.PopupWindow;
import android.widget.TextView;
import android.widget.Toast;
import org.json.JSONArray;
import org.json.JSONObject;
import java.util.WeakHashMap;
import java.util.HashMap;

final class MessageRowActions {
    private static final String DM="/api/direct-messages";
    private static final String AI=DM+"?ai_sessions=1";
    private static final String RECALL="消息已撤回";
    private static final String[] KEYS={"reply_to_id","reply_preview","edited_at","recalled_at"};
    private static final WeakHashMap<ChatUi,Quote> DRAFT=new WeakHashMap<>();
    private static final WeakHashMap<ChatUi,Pulse> PULSES=new WeakHashMap<>();
    private static final Handler UI=new Handler(Looper.getMainLooper());

    private static final class Quote {
        final String owner,channel,id,text; final EditText field; final LinearLayout bar;
        Quote(String owner,String channel,String id,String text,EditText field,LinearLayout bar) {
            this.owner=owner;this.channel=channel;this.id=id;this.text=text;this.field=field;this.bar=bar;
        }
    }

    static String val(JSONObject m,String k) {
        return m!=null&&!m.isNull(k)?m.optString(k,""):"";
    }
    static boolean isAI(String s) {return "ai:avatar".equals(s)||"ai:help".equals(s);}
    static String aiPeer(String s){return "ai:help".equals(s)?"help":"avatar";}
    static boolean recall(JSONObject m){return !val(m,"recalled_at").isEmpty();}
    private static boolean textMessage(String body) {
        String clean=body.trim();
        return !clean.isEmpty()&&!clean.startsWith("[[")&&!RECALL.equals(clean)
            &&!"[照片]".equals(clean)&&!"[图片]".equals(clean)&&!"[转账]".equals(clean)&&!"[语音]".equals(clean);
    }
    static boolean eligibleEdit(JSONObject m) {
        return m.optBoolean("mine")&&!recall(m)&&textMessage(val(m,"body"))&&ChatHistory.id(val(m,"id"));
    }
    private static String owner(ChatUi ui){return ui.a.api.username();}
    private static String channel(ChatUi ui){return isAI(ui.activePeer)?ui.activePeer:ui.actionsThread();}
    private static String shortText(String raw) {
        String v=raw.replaceAll("[\\r\\n\\t]+"," ").trim();
        return v.codePointCount(0,v.length())>100?v.substring(0,v.offsetByCodePoints(0,100))+"…":v;
    }
    private static void put(JSONObject d,String k,Object v){try{d.put(k,v);}catch(Exception ignored){}}
    private static JSONObject payload(Object... a) {
        JSONObject d=new JSONObject();for(int i=0;i+1<a.length;i+=2)put(d,(String)a[i],a[i+1]);return d;
    }

    static synchronized void schema(SQLiteDatabase db) {
        try(Cursor c=db.rawQuery("PRAGMA table_info(conversation_message)",null)) {
            int col=c.getColumnIndex("name");
            while(c.moveToNext()) if("action_meta".equals(c.getString(col))) return;
        }
        db.execSQL("ALTER TABLE conversation_message ADD COLUMN action_meta TEXT");
    }
    static String storageBody(JSONObject row) {return recall(row)?RECALL:val(row,"body");}
    private static JSONObject parse(String s) {try{return new JSONObject(s);}catch(Exception e){return new JSONObject();}}
    static void fromCursor(JSONObject row, Cursor c) {
        int col=c.getColumnIndex("action_meta");
        if(col<0||c.isNull(col))return;
        JSONObject m=parse(c.getString(col));
        for(String k:KEYS) if(!val(m,k).isEmpty()) put(row,k,val(m,k));
    }

    // Runs inside the existing ingest transaction for newly fetched/outbox messages.
    static void merge(SQLiteDatabase db,String owner,String channel,JSONObject row) {
        String id=val(row,"id");
        if(!ChatHistory.id(id)||owner.isEmpty()||channel.isEmpty())return;
        boolean informative=recall(row)||!val(row,"edited_at").isEmpty()||!val(row,"reply_to_id").isEmpty();
        if(!informative) return; // An older response may omit the new fields; never revert a prior edit/recall.
        String[] args={owner,channel,id.toLowerCase(java.util.Locale.ROOT)};
        final String where="owner=? AND channel=? AND id=?";
        JSONObject old=new JSONObject();
        boolean found=false;
        try(Cursor c=db.query("conversation_message",new String[]{"action_meta"},where,args,null,null,null)){
            if(c.moveToFirst()){found=true;if(!c.isNull(0))old=parse(c.getString(0));}
        }
        if(!found)return;
        String before=old.toString();
        boolean wasRecall=recall(old), incomingRecall=recall(row);
        long oldEdit=ChatHistory.millis(val(old,"edited_at")),newEdit=ChatHistory.millis(val(row,"edited_at"));
        ContentValues values=new ContentValues();
        for(String k:KEYS){
            if(!row.has(k))continue;
            if(("recalled_at".equals(k)||"edited_at".equals(k))&&val(row,k).isEmpty()) continue;
            if("edited_at".equals(k)&&oldEdit>newEdit)continue;
            if("reply_to_id".equals(k)&&!val(old,k).isEmpty()&&!val(old,k).equals(val(row,k)))continue;
            if(val(row,k).isEmpty()) old.remove(k); else put(old,k,val(row,k));
        }
        if(incomingRecall&&!wasRecall){values.put("body",RECALL);}
        else if(!wasRecall&&newEdit>0&&newEdit>oldEdit&&!val(row,"body").isEmpty()){
            values.put("body",val(row,"body"));
        }
        String after=old.toString();
        if(!before.equals(after))values.put("action_meta",after);
        if(values.size()>0)db.update("conversation_message",values,where,args);
    }
    static void stored(ChatHistory disk,String owner,String channel,JSONObject result) {
        if(result==null)return;
        JSONArray changes=result.optJSONArray("changes");
        if(changes==null||changes.length()==0)return;
        SQLiteDatabase db=disk.getWritableDatabase();
        db.beginTransaction();
        try {
            for(int i=0;i<Math.min(changes.length(),60);i++){
                JSONObject row=changes.optJSONObject(i);
                if(row!=null)merge(db,owner,channel,row);
            }
            db.setTransactionSuccessful();
        }finally{db.endTransaction();}
    }
    static void reconcile(ChatUi ui,JSONObject response) {
        if(response==null)return;
        JSONArray history=ui.actionsHistory();
        if(history==null||history.length()==0)return;
        HashMap<String,JSONObject> visible=new HashMap<>();
        for(int i=0;i<history.length();i++){
            JSONObject old=history.optJSONObject(i);String id=val(old,"id");
            if(!id.isEmpty())visible.put(id,old);
        }
        boolean changed=false;
        for(String list:new String[]{"messages","items","changes"}){
            JSONArray rows=response.optJSONArray(list);
            if(rows==null)continue;
            for(int i=0;i<Math.min(rows.length(),60);i++){
                JSONObject row=rows.optJSONObject(i);
                JSONObject old=visible.get(val(row,"id"));
                if(old==null||row==null)continue;
                boolean wasRecall=recall(old),recalled=recall(row);
                long known=ChatHistory.millis(val(old,"edited_at")),incoming=ChatHistory.millis(val(row,"edited_at"));
                String oldState=old.toString();
                if(recalled){put(old,"body",RECALL);put(old,"recalled_at",val(row,"recalled_at"));}
                else if(!wasRecall&&incoming>known){put(old,"body",val(row,"body"));put(old,"edited_at",val(row,"edited_at"));}
                if(!wasRecall&&!recalled&&!val(row,"reply_to_id").isEmpty()){
                    put(old,"reply_to_id",val(row,"reply_to_id"));
                    if(row.has("reply_preview")){if(row.isNull("reply_preview"))old.remove("reply_preview");else put(old,"reply_preview",val(row,"reply_preview"));}
                }
                changed|=!oldState.equals(old.toString());
            }
        }
        if(changed){
            ScrollView view=ui.actionsLog();int y=view==null?0:view.getScrollY();
            ui.actionsRefreshVisible();
            if(view!=null)view.post(()->{if(view==ui.actionsLog()&&view.isAttachedToWindow())view.scrollTo(0,y);});
        }
    }
    private static JSONObject inHistory(ChatUi ui, String id) {
        JSONArray history=ui.actionsHistory();
        if(history==null)return null;
        for(int i=0;i<history.length();i++) {
            JSONObject m=history.optJSONObject(i);if(id.equals(val(m,"id")))return m;
        }
        return null;
    }
    private static String summary(JSONObject m) {
        if(recall(m))return RECALL;
        String body=val(m,"body");
        return textMessage(body)?shortText(body):"[消息]";
    }
    static void clear(ChatUi ui) {
        Quote q=DRAFT.remove(ui);
        if(q!=null&&q.bar.getParent() instanceof ViewGroup)((ViewGroup)q.bar.getParent()).removeView(q.bar);
    }
    static void prepareOutgoing(ChatUi ui,JSONObject row) {
        Quote q=DRAFT.get(ui);
        if(q==null||!owner(ui).equals(q.owner)||!channel(ui).equals(q.channel)||ui.actionsInput()!=q.field)return;
        put(row,"reply_to_id",q.id);
        put(row,"reply_preview",q.text);
    }
    static void prepareFallback(ChatUi ui,JSONObject dest) {
        JSONObject row=new JSONObject();prepareOutgoing(ui,row);copyReply(row,dest);
        clear(ui);
    }
    static void copyReply(JSONObject source,JSONObject dest) {
        if(ChatHistory.id(val(source,"reply_to_id"))) put(dest,"reply_to_id",val(source,"reply_to_id"));
    }
    static void acceptedHuman(JSONObject pending,JSONObject canonical) {
        String id=val(pending,"reply_to_id");if(!ChatHistory.id(id)||canonical.has("reply_to_id"))return;
        copyReply(pending,canonical);
        if(!val(pending,"reply_preview").isEmpty())put(canonical,"reply_preview",val(pending,"reply_preview"));
    }
    static void aiOutgoing(ChatUi ui,JSONObject pending,JSONObject model) {
        prepareOutgoing(ui,pending);
        String quoted=val(pending,"reply_preview");
        if(!quoted.isEmpty()){
            String key="question";
            if(model.has(key))put(model,key,"【引用消息】"+quoted+"\n"+val(model,key));
            else {
                JSONArray arr=model.optJSONArray("messages");
                JSONObject m=arr==null?null:arr.optJSONObject(arr.length()-1);
                if(m!=null)put(m,"content","【引用消息】"+quoted+"\n"+val(m,"content"));
            }
        }
        clear(ui);
    }
    static void submittedAiHistory(ChatHistory disk,String owner,String peer,JSONObject pending) {
        String id=val(pending,"reply_to_id");
        if(ChatHistory.id(id)) merge(disk.getWritableDatabase(),owner,peer,pending);
    }

    static void decorate(ChatUi ui,LinearLayout group,JSONObject row) {
        if(row==null||group==null)return;
        boolean own=row.optBoolean("mine");
        if(recall(row)){
            group.removeAllViews();
            group.setGravity(Gravity.CENTER);
            TextView note=text(ui,own?"你撤回了一条消息":ui.actionsName()+" 撤回了一条消息",12,ui.muted());
            note.setPadding(0,ui.dp(5),0,ui.dp(5));
            group.addView(note,new LinearLayout.LayoutParams(-2,-2));
            return;
        }
        View bubble=null;
        for(int i=0;i<group.getChildCount();i++){
            View v=group.getChildAt(i);
            if(!(v instanceof FrameLayout)){bubble=v;break;} // Avatar is FrameLayout.
        }
        if(bubble==null)return;
        boolean textual=textMessage(val(row,"body"));
        if(textual&&bubble instanceof TextView)((TextView)bubble).setTextIsSelectable(false);
        if(textual||ChatHistory.id(val(row,"id"))){
            View.OnLongClickListener actions=v -> {menu(ui,v,row);return true;};
            bubble.setOnLongClickListener(actions);
            group.setOnLongClickListener(actions); // Attachment renderers may replace the bubble later.
        }
        boolean edited=!val(row,"edited_at").isEmpty();
        String target=val(row,"reply_to_id");
        if(!edited&&target.isEmpty())return;
        int pos=group.indexOfChild(bubble);
        ViewGroup.LayoutParams old=bubble.getLayoutParams();
        group.removeViewAt(pos);
        LinearLayout stack=new LinearLayout(ui.a);
        stack.setOrientation(LinearLayout.VERTICAL);
        stack.setGravity(own?Gravity.END:Gravity.START);
        group.addView(stack,pos,old);
        if(!target.isEmpty()){
            JSONObject m=inHistory(ui,target);
            String preview=m==null?val(row,"reply_preview"):summary(m);
            if(preview.isEmpty())preview="原消息暂不可见";
            TextView quote=text(ui,"❝ "+shortText(preview),12,ui.muted());
            quote.setMaxLines(2);quote.setEllipsize(TextUtils.TruncateAt.END);
            quote.setMaxWidth(Math.max(ui.dp(125),ui.a.getResources().getDisplayMetrics().widthPixels-ui.dp(116)));
            quote.setPadding(ui.dp(8),ui.dp(4),ui.dp(8),ui.dp(4));
            quote.setBackground(shape(ui,ui.card(),7));
            stack.addView(quote,new LinearLayout.LayoutParams(-2,-2));
        }
        if(edited){
            LinearLayout line=new LinearLayout(ui.a);
            line.setGravity(Gravity.BOTTOM|(own?Gravity.END:Gravity.START));
            line.addView(bubble,new LinearLayout.LayoutParams(-2,-2));
            TextView mark=text(ui,"已编辑",10,ui.muted());
            mark.setPadding(ui.dp(4),0,0,ui.dp(3));
            line.addView(mark,new LinearLayout.LayoutParams(-2,-2));
            stack.addView(line,new LinearLayout.LayoutParams(-2,-2));
        }else stack.addView(bubble,new LinearLayout.LayoutParams(-2,-2));
    }

    private static TextView text(ChatUi ui,String label,int sp,int color) {
        TextView x=new TextView(ui.a);x.setText(label);x.setTextSize(sp);x.setTextColor(color);return x;
    }
    private static GradientDrawable shape(ChatUi ui,int color,int radius) {
        GradientDrawable d=new GradientDrawable();d.setColor(color);d.setCornerRadius(ui.dp(radius));return d;
    }
    private static void toast(ChatUi ui,String s) {Toast.makeText(ui.a,s,Toast.LENGTH_SHORT).show();}
    private static void choice(ChatUi ui,LinearLayout group,PopupWindow popup,String icon,String label,Runnable run){
        TextView x=text(ui,icon+"\n"+label,13,0xffeeeeee);
        x.setGravity(Gravity.CENTER);x.setContentDescription(label);
        x.setPadding(ui.dp(8),ui.dp(8),ui.dp(8),ui.dp(8));
        group.addView(x,new LinearLayout.LayoutParams(ui.dp(66),ui.dp(61)));
        x.setOnClickListener(v->{popup.dismiss();run.run();});
    }
    private static void menu(ChatUi ui,View anchor,JSONObject row){
        String body=val(row,"body"),id=val(row,"id");boolean stable=ChatHistory.id(id);
        LinearLayout shell=new LinearLayout(ui.a);
        shell.setGravity(Gravity.CENTER);shell.setPadding(ui.dp(4),0,ui.dp(4),0);
        PopupWindow popup=new PopupWindow(shell,-2,-2,true);
        popup.setOutsideTouchable(true);popup.setBackgroundDrawable(shape(ui,0xff3f3f41,11));
        popup.setElevation(ui.dp(7));
        if(textMessage(body))choice(ui,shell,popup,"▣","复制",()->{
            ClipboardManager clip=(ClipboardManager)ui.a.getSystemService(Context.CLIPBOARD_SERVICE);
            if(clip!=null){clip.setPrimaryClip(ClipData.newPlainText("聊天消息",body));toast(ui,"已复制");}
        });
        if(stable)choice(ui,shell,popup,"❝","回复",()->reply(ui,row));
        if(eligibleEdit(row)){
            choice(ui,shell,popup,"✎","编辑",()->edit(ui,row));
            choice(ui,shell,popup,"↶","撤回",()->new AlertDialog.Builder(ui.a).setTitle("撤回这条消息？")
                .setNegativeButton("取消",null).setPositiveButton("撤回",(a,b)->mutate(ui,row,"recall",null)).show());
        }
        if(anchor.isAttachedToWindow()) popup.showAsDropDown(anchor,0,-anchor.getHeight()-ui.dp(64),Gravity.CENTER_HORIZONTAL);
    }
    private static void reply(ChatUi ui,JSONObject row){
        EditText input=ui.actionsInput();
        if(input==null||!(input.getParent() instanceof View))return;
        clear(ui);
        LinearLayout bar=new LinearLayout(ui.a);bar.setGravity(Gravity.CENTER_VERTICAL);
        String preview=summary(row);
        TextView label=text(ui,"❝ "+preview,12,ui.muted());label.setMaxLines(1);
        label.setEllipsize(TextUtils.TruncateAt.END);label.setPadding(ui.dp(10),0,ui.dp(8),0);
        bar.addView(label,new LinearLayout.LayoutParams(0,ui.dp(33),1));
        TextView cancel=text(ui,"×",18,ui.ink());cancel.setGravity(Gravity.CENTER);cancel.setContentDescription("取消回复");
        cancel.setOnClickListener(v->clear(ui));bar.addView(cancel,new LinearLayout.LayoutParams(ui.dp(42),ui.dp(35)));
        bar.setBackground(shape(ui,ui.card(),7));
        View composer=(View)input.getParent();
        if(!(composer.getParent() instanceof LinearLayout))return;
        LinearLayout host=(LinearLayout)composer.getParent();
        host.addView(bar,host.indexOfChild(composer),new LinearLayout.LayoutParams(-1,-2));
        DRAFT.put(ui,new Quote(owner(ui),channel(ui),val(row,"id"),preview,input,bar));
        input.requestFocus();InputMethodManager imm=(InputMethodManager)ui.a.getSystemService(Context.INPUT_METHOD_SERVICE);
        if(imm!=null)imm.showSoftInput(input,InputMethodManager.SHOW_IMPLICIT);
    }
    private static void edit(ChatUi ui,JSONObject row){
        EditText edit=new EditText(ui.a);edit.setText(val(row,"body"));edit.setSelection(edit.length());
        edit.setMinLines(2);edit.setMaxLines(6);
        AlertDialog d=new AlertDialog.Builder(ui.a).setTitle("编辑消息").setView(edit)
            .setNegativeButton("取消",null).setPositiveButton("保存",null).create();
        d.setOnShowListener(x->d.getButton(-1).setOnClickListener(v->{
            String body=edit.getText().toString().trim();
            int limit=isAI(ui.activePeer)?12000:1000;
            if(!textMessage(body)||body.codePointCount(0,body.length())>limit||body.indexOf(0)>=0){
                edit.setError("请输入有效文字（最多 "+limit+" 字）");return;
            }
            if(!body.equals(val(row,"body")))mutate(ui,row,"edit",body);
            d.dismiss();
        }));
        d.show();
    }
    private static void mutate(ChatUi ui,JSONObject former,String action,String body) {
        if(!eligibleEdit(former))return;
        String owner=owner(ui),channel=channel(ui),mid=val(former,"id");long generation=ui.a.api.chatGeneration();
        final boolean ai=isAI(channel);
        if(owner.isEmpty()||channel.isEmpty()||!ai&&!ChatHistory.id(channel))return;
        JSONObject message=payload("action",action,"message_id",mid);
        put(message,ai?"peer":"id",ai?aiPeer(channel):channel);
        if(body!=null)put(message,"body",body);
        ui.a.api.post(ai?AI:DM,message,(v,error)->{
            if(generation!=ui.a.api.chatGeneration()||!owner.equals(owner(ui)))return;
            JSONObject result=v==null?null:v.optJSONObject("message");
            if(result==null||!mid.equals(val(result,"id"))){
                if(channel.equals(channel(ui)))toast(ui,error==null?"操作没有完成，请重试。":error);return;
            }
            for(String key:new String[]{"created_at","mine"}) if(!result.has(key))put(result,key,former.opt(key));
            ui.disk.ingest(owner,channel,new JSONArray().put(result),true,false);
            if(channel.equals(channel(ui))&&"chat".equals(ui.detailMode)){
                reconcile(ui,payload("changes",new JSONArray().put(result)));ui.reloadHistory(false);
            }
        });
    }
    static void front(ChatUi ui) {
        if(!"chat".equals(ui.detailMode)||!isAI(ui.activePeer)) return;
        Pulse prior=PULSES.get(ui);String channel=ui.activePeer,who=owner(ui);
        if(who.isEmpty()||prior!=null&&prior.peer.equals(channel)&&prior.owner.equals(who)&&prior.active())return;
        Pulse p=new Pulse(ui,channel,who);PULSES.put(ui,p);UI.postDelayed(p,400);
    }
    private static final class Pulse implements Runnable {
        final ChatUi ui;final String peer,owner;final long gen;
        Pulse(ChatUi ui,String peer,String owner){this.ui=ui;this.peer=peer;this.owner=owner;this.gen=ui.a.api.chatGeneration();}
        boolean active(){View root=ui.actionsRoot();return PULSES.get(ui)==this&&root!=null&&root.isAttachedToWindow()
              &&!ui.actionsPaused()&&gen==ui.a.api.chatGeneration()&&owner.equals(owner(ui))&&peer.equals(ui.activePeer)
              &&"chat".equals(ui.detailMode);}
        private void later(long ms){if(active())UI.postDelayed(this,ms);else if(PULSES.get(ui)==this)PULSES.remove(ui);}
        public void run(){
            if(!active()){if(PULSES.get(ui)==this)PULSES.remove(ui);return;}
            if(ui.sending){later(500);return;}
            ui.a.api.get(AI+"&peer="+aiPeer(peer),(result,error)->{
                if(!active()){later(0);return;}
                try{
                    JSONArray items=result==null?null:result.optJSONArray("messages");
                    if(items==null&&result!=null)items=result.optJSONArray("items");
                    if(items!=null){
                        ui.disk.ingest(owner,peer,items,true,false);
                        stored(ui.disk,owner,peer,result);
                        if(!ui.sending){reconcile(ui,result);ui.reloadHistory(false);}
                    }
                }finally{later(error==null?1800:4500);}
            });
        }
    }
}
