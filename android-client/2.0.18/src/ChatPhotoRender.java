package com.dubaocheng.toolkit;

import android.graphics.Bitmap;
import android.app.AlertDialog;
import android.graphics.drawable.Drawable;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.os.SystemClock;
import org.json.JSONObject;
import java.lang.reflect.Field;

/** Presentation-only adapter; it never calls relay endpoints or treats chat text as authority. */
public final class ChatPhotoRender {
    private static final int PHOTO_TAG=0x7e0104b6;
    private ChatPhotoRender(){}
    private static final class Exact {
        static final Field A=field("a"), GEN=field("generation"), MODE=field("detailMode"), THREAD=field("activeThread"),
                           STATUS=field("thread"), PEER=field("activePeer"), HOST=field("messages"), PAUSED=field("paused");
        private static Field field(String name){
            try{Field field=ChatUi.class.getDeclaredField(name);field.setAccessible(true);return field;}
            catch(Exception unavailable){return null;}
        }
    }
    private static final class Scope {
        final MainActivity a;
        final LinearLayout host;
        final String account,thread,peer;
        final long generation,accountEpoch;
        Scope(ChatUi chat) throws Exception{
            a=(MainActivity)Exact.A.get(chat);host=(LinearLayout)Exact.HOST.get(chat);generation=Exact.GEN.getLong(chat);
            account=a.api.username();accountEpoch=a.api.subtitleCloudSession();thread=(String)Exact.THREAD.get(chat);peer=(String)Exact.PEER.get(chat);
            JSONObject route=(JSONObject)Exact.STATUS.get(chat);
            if(!"chat".equals(Exact.MODE.get(chat))||Exact.PAUSED.getBoolean(chat)||host==null||!a.loggedIn()
                ||a.isFinishing()||a.isDestroyed()||!LocalPhotoScope.valid(account,thread)||!LocalPhotoScope.userKey(peer)
                ||account.equals(peer)||route==null||!thread.equalsIgnoreCase(route.optString("id"))
                ||!peer.equals(route.optString("username")))throw new IllegalStateException();
        }
    }
    private static boolean current(ChatUi chat,Scope s){
        try{
            Scope now=new Scope(chat);
            return s.host==now.host&&s.generation==now.generation&&s.accountEpoch==now.accountEpoch&&s.account.equals(now.account)
                    &&s.thread.equalsIgnoreCase(now.thread)&&s.peer.equals(now.peer)&&s.host.isAttachedToWindow();
        }catch(Exception unavailable){return false;}
    }
    private static final class Tag {
        final PhotoBubbleIdentity candidate;boolean busy,shown,dirty;long nextAttempt;
        Tag(PhotoBubbleIdentity candidate){this.candidate=candidate;}
    }
    public static void tagText(View row,JSONObject source){
        if(row==null||source==null)return;
        PhotoBubbleIdentity candidate=PhotoBubbleIdentity.candidate(source.opt("id"),source.opt("body"),source.opt("mine"));
        if(candidate!=null)row.setTag(PHOTO_TAG,new Tag(candidate));
    }
    public static void refresh(ChatUi chat){scan(chat,true);}
    public static void rendered(ChatUi chat){scan(chat,false);}
    private static void scan(ChatUi chat,boolean immediate){
        final Scope s;
        try{s=new Scope(chat);}catch(Exception unavailable){return;}
        if(!s.host.isAttachedToWindow()){
            if(!immediate)s.host.post(()->scan(chat,true));return;
        }
        long now=SystemClock.elapsedRealtime();
        for(int i=0;i<s.host.getChildCount();i++){
            View v=s.host.getChildAt(i);
            if(!(v instanceof LinearLayout)||!(v.getTag(PHOTO_TAG) instanceof Tag))continue;
            LinearLayout row=(LinearLayout)v;Tag tag=(Tag)row.getTag(PHOTO_TAG);
            if(tag.busy){if(immediate)tag.dirty=true;continue;}
            if(tag.shown||(!immediate&&tag.nextAttempt>now))continue;
            TextView label=placeholder(row);
            if(label==null)continue;
            requestOne(chat,s,row,tag,label);
        }
    }
    private static void requestOne(ChatUi chat,Scope s,LinearLayout row,Tag tag,TextView label){
        if(!current(chat,s))return;
        tag.busy=true;tag.nextAttempt=SystemClock.elapsedRealtime()+3500;
        String attachment=tag.candidate.attachment;
        ChatPhotoLocal.Guard same=()->current(chat,s)&&row.getParent()==s.host&&row.getTag(PHOTO_TAG)==tag;
        PhotoV3.thumbnail(s.a,s.account,s.accountEpoch,s.thread,attachment,same,(image,error)->{
            if(image!=null){
                tag.busy=false;
                if(!tag.shown&&same.active()&&label.getParent()==row)render(chat,s,row,label,tag,image);
                else image.recycle();
                return;
            }
            // A local-only thumbnail may already exist from a prior app version or from our outgoing copy.
            ChatPhotoLocal.thumbnail(s.a,s.account,s.thread,attachment,tag.candidate.mine,same,(local)->{
                tag.busy=false;tag.dirty=false;
                if(local==null)return;
                if(!tag.shown&&same.active()&&label.getParent()==row)render(chat,s,row,label,tag,local);
                else local.recycle();
            });
        });
    }

    private static TextView placeholder(LinearLayout row){
        for(int i=0;i<row.getChildCount();i++){
            View v=row.getChildAt(i);
            if(v instanceof TextView&&"[照片]".contentEquals(((TextView)v).getText()))return (TextView)v;
        }
        return null;
    }
    private static void render(ChatUi chat,Scope s,LinearLayout row,TextView label,Tag tag,Bitmap image){
        int index=row.indexOfChild(label);
        if(index<0){image.recycle();return;}
        ViewGroup.LayoutParams previous=label.getLayoutParams();
        LinearLayout.LayoutParams lp=previous instanceof LinearLayout.LayoutParams
                ?new LinearLayout.LayoutParams((LinearLayout.LayoutParams)previous):new LinearLayout.LayoutParams(-2,-2);
        float factor=Math.min(s.a.dp(178)/(float)image.getWidth(),s.a.dp(174)/(float)image.getHeight());
        int width=Math.max(s.a.dp(48),Math.round(image.getWidth()*factor)),
            height=Math.max(s.a.dp(48),Math.round(image.getHeight()*factor));
        FrameLayout box=new FrameLayout(s.a);
        Drawable background=label.getBackground();
        if(background!=null&&background.getConstantState()!=null)box.setBackground(background.getConstantState().newDrawable().mutate());
        box.setClipToOutline(true);box.setFocusable(true);
        box.setContentDescription("聊天照片，点开查看");
        ImageView preview=new ImageView(s.a);preview.setImageBitmap(image);preview.setScaleType(ImageView.ScaleType.FIT_CENTER);
        preview.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO);
        box.addView(preview,new FrameLayout.LayoutParams(width,height));
        java.util.function.Consumer<Boolean> show=(save)->{
            if(current(chat,s)&&row.getParent()==s.host&&row.getTag(PHOTO_TAG)==tag)
                PhotoV3.preview(s.a,s.account,s.accountEpoch,s.thread,tag.candidate.attachment,
                    tag.candidate.mine,image,()->current(chat,s),save);
        };
        box.setOnClickListener(view->show.accept(false));
        box.setOnLongClickListener(view->{
            if(!current(chat,s))return false;
            new AlertDialog.Builder(s.a).setItems(new String[]{"查看原图","保存照片"},(d,i)->show.accept(i==1)).show();
            return true;
        });
        row.removeViewAt(index);row.addView(box,index,lp);tag.shown=true;
    }
}
