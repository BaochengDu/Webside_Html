package com.dubaocheng.toolkit;

import android.app.Dialog;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.graphics.Path;
import android.content.Intent;
import android.content.res.ColorStateList;
import android.graphics.drawable.GradientDrawable;
import android.graphics.drawable.ColorDrawable;
import android.graphics.drawable.RippleDrawable;
import android.view.Gravity;
import android.view.View;
import android.view.ViewTreeObserver;
import android.widget.LinearLayout;
import android.widget.FrameLayout;
import android.widget.TextView;
import org.json.JSONObject;
import java.lang.reflect.Field;
import java.util.WeakHashMap;

/** Native composer overlay. Nothing selected here is sent as a plain-text message. */
public final class ChatActions {
    private ChatActions(){}
    private static final Object PLUS_TAG=new Object();
    private static final String AUTO_PREFS="chat_photo_auto_receive_v1";
    private static final long RECEIVE_INTERVAL_MS=12000L;
    private static final WeakHashMap<MainActivity,CameraSession> CAMERAS=new WeakHashMap<>();
    // Do not associate an old external camera result with a newer conversation.
    private static final WeakHashMap<MainActivity,Boolean> CANCELLED_CAMERAS=new WeakHashMap<>();
    private static final class CameraSession {
        final ChatUi chat;
        final Scope scope;
        final ChatPhotoCamera camera;
        CameraSession(ChatUi chat,Scope scope){
            this.chat=chat;this.scope=scope;camera=new ChatPhotoCamera(scope.a);
        }
    }
    private static final class Exact {
        static final Field A=field("a"), COMPOSER=field("composer"), GEN=field("generation"), MODE=field("detailMode"),
            PEER=field("activePeer"), NAME=field("activeName"), ID=field("activeThread"), STATUS=field("thread");
        private static Field field(String name){
            try{Field f=ChatUi.class.getDeclaredField(name);f.setAccessible(true);return f;}catch(Exception ignored){return null;}
        }
    }
    private static final class Scope {
        final MainActivity a;
        final LinearLayout row;
        final long epoch, accountEpoch;
        final String owner, peer, thread, nickname;
        ChatPhotoRelay relay;
        boolean checking,selecting;
        String draftId; Dialog draftPreview;
        Scope(ChatUi chat) throws Exception{
            a=(MainActivity)Exact.A.get(chat);row=(LinearLayout)Exact.COMPOSER.get(chat);epoch=Exact.GEN.getLong(chat);
            owner=a.api.username();accountEpoch=a.api.subtitleCloudSession();peer=(String)Exact.PEER.get(chat);thread=(String)Exact.ID.get(chat);
            String n=(String)Exact.NAME.get(chat);nickname=n==null||n.trim().isEmpty()?peer:n;
            if(!"chat".equals(Exact.MODE.get(chat))||row==null||a.isFinishing()||a.isDestroyed()||!a.loggedIn()||!acceptedScope(owner,peer,thread))
                throw new IllegalStateException();
        }
    }
    static boolean acceptedScope(String owner,String peer,String thread){
        return handle(owner)&&handle(peer)&&!owner.equals(peer)&&thread!=null&&thread.matches("(?i)[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}");
    }
    private static boolean handle(String value){return value!=null&&value.matches("[a-z0-9_]{3,32}");}
    private static Scope scope(ChatUi chat){try{return new Scope(chat);}catch(Exception ignored){return null;}}
    private static boolean sameScope(ChatUi chat,Scope expected){
        Scope now=scope(chat);
        return now!=null&&now.row==expected.row&&now.epoch==expected.epoch&&now.accountEpoch==expected.accountEpoch
            &&now.owner.equals(expected.owner)&&now.peer.equals(expected.peer)&&now.thread.equals(expected.thread)
            &&now.row.isAttachedToWindow();
    }
    private static boolean current(ChatUi chat,Scope expected){
        if(!sameScope(chat,expected)||!expected.row.isShown())return false;
        try{
            JSONObject status=(JSONObject)Exact.STATUS.get(chat);
            // Match the canonical account and conversation, never the display alias.
            return status!=null&&status.optBoolean("can_send")&&expected.peer.equals(status.optString("username"))
                &&expected.thread.equalsIgnoreCase(status.optString("id"));
        }catch(Exception ignored){return false;}
    }
    private static int color(LinearLayout row){
        return row.getBackground() instanceof ColorDrawable?((ColorDrawable)row.getBackground()).getColor():0xfffffdff;
    }
    private static boolean dark(int color){
        return (.299*((color>>16)&255)+.587*((color>>8)&255)+.114*(color&255))<120;
    }
    private static RippleDrawable surface(Scope s,int color,int line,int radius,boolean dim){
        GradientDrawable rounded=new GradientDrawable();
        rounded.setColor(color);rounded.setCornerRadius(s.a.dp(radius));
        if(line!=0)rounded.setStroke(s.a.dp(1),line);
        return new RippleDrawable(ColorStateList.valueOf(dim?0x40e6ccff:0x22613ca4),rounded,null);
    }
    public static void install(ChatUi chat){
        Scope s=scope(chat);if(s==null||!(s.row.getParent() instanceof LinearLayout))return;
        for(int i=0;i<s.row.getChildCount();i++)if(s.row.getChildAt(i).getTag()==PLUS_TAG)return;
        final LinearLayout outer=(LinearLayout)s.row.getParent();
        if(outer.getOrientation()!=LinearLayout.VERTICAL)return;
        final int background=color(s.row);final boolean dim=dark(background);
        final int ink=dim?0xfff5eaff:0xff4d2e91, fill=dim?0xff443258:0xfff1e7ff, line=dim?0xff65517d:0xffdfc9f2;
        FrameLayout plus=new FrameLayout(s.a);plus.setTag(PLUS_TAG);
        plus.setContentDescription("展开聊天工具");plus.setFocusable(true);
        plus.setBackground(surface(s,fill,line,11,dim));
        Glyph plusGlyph=new Glyph(s,0,ink);
        plus.addView(plusGlyph,new FrameLayout.LayoutParams(s.a.dp(23),s.a.dp(23),Gravity.CENTER));
        LinearLayout.LayoutParams square=new LinearLayout.LayoutParams(s.a.dp(43),s.a.dp(45));square.leftMargin=s.a.dp(5);
        s.row.addView(plus,square);
        LinearLayout panel=new LinearLayout(s.a);panel.setOrientation(LinearLayout.HORIZONTAL);
        panel.setGravity(Gravity.TOP|Gravity.START);panel.setPadding(s.a.dp(11),s.a.dp(11),s.a.dp(11),s.a.dp(10));
        panel.setBackgroundColor(background);panel.setVisibility(View.GONE);
        outer.addView(panel,outer.indexOfChild(s.row)+1,new LinearLayout.LayoutParams(-1,-2));
        Runnable close=()->setExpanded(panel,plus,plusGlyph,false);
        final Runnable receiveTick=new Runnable(){
            @Override public void run(){
                if(!sameScope(chat,s))return;
                if(current(chat,s)&&s.a.hasWindowFocus()&&s.a.getSharedPreferences(AUTO_PREFS,0).getBoolean(s.owner,false)){
                    // Relay checks runtime capability and existing device key again, and only ACKs after durable local storage.
                    // Never register/re-register from passive receipt.
                    relay(chat,s).receiveNext((id,state,error)->{
                        if(current(chat,s)&&("saved".equals(state)||"saved_pending_ack".equals(state))){
                            ChatPhotoRender.refresh(chat);TransferChatHooks.force(chat);
                        }
                    });
                }
                s.row.postDelayed(this,RECEIVE_INTERVAL_MS);
            }
        };
        if(ChatPhotoRelayApi.buildAllowsRelay())s.row.postDelayed(receiveTick,RECEIVE_INTERVAL_MS);
        View.OnLayoutChangeListener layout=(v,l,t,r,b,ol,ot,or,ob)->{if(!current(chat,s))close.run();};
        s.row.addOnLayoutChangeListener(layout);
        ViewTreeObserver.OnGlobalLayoutListener observe=()->{
            if(panel.getVisibility()==View.VISIBLE&&!current(chat,s))close.run();
        };
        s.row.getViewTreeObserver().addOnGlobalLayoutListener(observe);
        s.row.addOnAttachStateChangeListener(new View.OnAttachStateChangeListener(){
            public void onViewAttachedToWindow(View v){}
            public void onViewDetachedFromWindow(View v){
                close.run();s.row.removeCallbacks(receiveTick);
                if(s.draftPreview!=null)s.draftPreview.dismiss();
                if(s.draftId!=null)ChatPhotoLocal.discardDraft(s.a,s.owner,s.thread,s.draftId);
                s.draftPreview=null;s.draftId=null;
                if(v.getViewTreeObserver().isAlive())v.getViewTreeObserver().removeOnGlobalLayoutListener(observe);
                v.removeOnLayoutChangeListener(layout);
                CameraSession capture=CAMERAS.get(s.a);
                if(capture!=null&&capture.scope==s){
                    CAMERAS.remove(s.a);CANCELLED_CAMERAS.put(s.a,true);capture.camera.cancel();
                }
            }
        });
        panel.addView(tile(s,1,"相册",ink,fill,line,dim,()->{
            if(!current(chat,s))return;close.run();preflight(chat,s,()->chooseGallery(chat,s));
        }),tileSize(s));
        panel.addView(tile(s,2,"拍摄",ink,fill,line,dim,()->{
            if(!current(chat,s))return;close.run();preflight(chat,s,()->capture(chat,s));
        }),tileSize(s));
        panel.addView(tile(s,3,"转潼币",ink,fill,line,dim,()->{
            if(!current(chat,s))return;close.run();s.a.hideKeyboard();
            WalletTransfer.openPeer(s.a,s.peer,s.nickname,()->current(chat,s),()->{
                if(current(chat,s))TransferChatHooks.force(chat);
            });
        }),tileSize(s));
        panel.addView(tile(s,1,"重试发图",ink,fill,line,dim,()->{
            if(!current(chat,s)||s.selecting)return;
            close.run();s.selecting=true;
            ChatPhotoV2.send(s.a,s.owner,s.accountEpoch,s.thread,null,()->current(chat,s),
                (id,error)->finishPhoto(chat,s,id,error));
        }),tileSize(s));
        plus.setOnClickListener(v->{
            if(!current(chat,s)){close.run();s.a.toast("当前会话还不能发送消息");return;}
            boolean open=panel.getVisibility()!=View.VISIBLE;
            if(open)s.a.hideKeyboard();
            setExpanded(panel,plus,plusGlyph,open);
        });
    }
    private static void setExpanded(View panel,View plus,View glyph,boolean expanded){
        panel.setVisibility(expanded?View.VISIBLE:View.GONE);
        plus.setContentDescription(expanded?"收起聊天工具":"展开聊天工具");
        plus.setSelected(expanded);glyph.setRotation(expanded?45f:0f);
    }
    private static LinearLayout.LayoutParams tileSize(Scope s){
        return new LinearLayout.LayoutParams(s.a.dp(76),-2);
    }
    private static View tile(Scope s,int shape,String text,int ink,int fill,int line,boolean dim,Runnable action){
        LinearLayout tile=new LinearLayout(s.a);
        tile.setOrientation(LinearLayout.VERTICAL);tile.setGravity(Gravity.CENTER_HORIZONTAL);
        tile.setPadding(s.a.dp(5),s.a.dp(4),s.a.dp(5),s.a.dp(4));
        tile.setFocusable(true);tile.setContentDescription(text);
        tile.setBackground(surface(s,0,0,12,dim));
        FrameLayout icon=new FrameLayout(s.a);icon.setBackground(surface(s,fill,line,13,dim));
        icon.addView(new Glyph(s,shape,ink),new FrameLayout.LayoutParams(s.a.dp(26),s.a.dp(26),Gravity.CENTER));
        tile.addView(icon,new LinearLayout.LayoutParams(s.a.dp(51),s.a.dp(51)));
        TextView label=new TextView(s.a);label.setText(text);label.setTextColor(ink);label.setGravity(Gravity.CENTER);label.setTextSize(12);
        label.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO);
        LinearLayout.LayoutParams labelLayout=new LinearLayout.LayoutParams(-1,-2);labelLayout.topMargin=s.a.dp(6);
        tile.addView(label,labelLayout);tile.setOnClickListener(v->action.run());
        return tile;
    }
    private static final class Glyph extends View {
        private final Paint paint=new Paint(Paint.ANTI_ALIAS_FLAG);
        private final Path path=new Path();
        private final int style;
        Glyph(Scope s,int style,int color){
            super(s.a);this.style=style;paint.setColor(color);paint.setStyle(Paint.Style.STROKE);
            paint.setStrokeWidth(1.65f);paint.setStrokeJoin(Paint.Join.ROUND);paint.setStrokeCap(Paint.Cap.ROUND);
            setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO);
        }
        @Override protected void onDraw(Canvas canvas){
            super.onDraw(canvas);
            canvas.save();canvas.scale(getWidth()/24f,getHeight()/24f);
            if(style==0){
                canvas.drawLine(12,5,12,19,paint);canvas.drawLine(5,12,19,12,paint);
            }else if(style==1){
                canvas.drawRoundRect(3,4,21,20,3,3,paint);canvas.drawCircle(8.3f,9.1f,1.3f,paint);
                path.reset();path.moveTo(4,17);path.lineTo(10,12.5f);path.lineTo(13.3f,15.3f);path.lineTo(17,11.6f);path.lineTo(20.5f,14.8f);
                canvas.drawPath(path,paint);
            }else if(style==2){
                path.reset();path.moveTo(8,7);path.lineTo(9.4f,4.5f);path.lineTo(14.6f,4.5f);path.lineTo(16,7);
                path.lineTo(20,7);path.quadTo(21,7,21,8);path.lineTo(21,18);path.quadTo(21,19,20,19);
                path.lineTo(4,19);path.quadTo(3,19,3,18);path.lineTo(3,8);path.quadTo(3,7,4,7);path.close();
                canvas.drawPath(path,paint);canvas.drawCircle(12,12.75f,3.1f,paint);
            }else{
                canvas.drawCircle(12,12,8.8f,paint);
                path.reset();path.moveTo(7.7f,10);path.lineTo(16.3f,10);path.lineTo(13.9f,7.6f);
                path.moveTo(16.3f,14);path.lineTo(7.7f,14);path.lineTo(10.1f,16.4f);canvas.drawPath(path,paint);
            }
            canvas.restore();
        }
    }
    private static void preflight(ChatUi chat,Scope s,Runnable choose){
        if(!current(chat,s)||s.checking||s.selecting)return;
        s.checking=true;s.a.hideKeyboard();
        ChatPhotoV2.preflight(s.a,s.owner,s.accountEpoch,()->current(chat,s),(id,error)->{
            s.checking=false;
            if(!current(chat,s))return;
            if(error!=null)s.a.toast(error);else choose.run();
        });
    }
    private static void chooseGallery(ChatUi chat,Scope s){
        s.selecting=true;
        ChatPhotoLocal.choose(s.a,s.owner,s.thread,()->current(chat,s),(id,error)->previewLocal(chat,s,id,error,()->chooseGallery(chat,s)));
    }
    private static void capture(ChatUi chat,Scope s){
        if(CAMERAS.containsKey(s.a)||CANCELLED_CAMERAS.containsKey(s.a)){s.a.toast("上一次拍摄还没有结束");return;}
        CameraSession capture=new CameraSession(chat,s);CAMERAS.put(s.a,capture);s.selecting=true;
        if(!capture.camera.launch(true)){CAMERAS.remove(s.a);s.selecting=false;s.a.toast("暂时无法打开系统相机");}
    }
    private static void previewLocal(ChatUi chat,Scope s,String id,String error,Runnable reopen){
        if(!current(chat,s)){s.selecting=false;if(id!=null)ChatPhotoLocal.discardDraft(s.a,s.owner,s.thread,id);return;}
        if(error!=null){s.selecting=false;s.a.toast(error);return;}
        if(id==null){s.selecting=false;return;}
        s.draftId=id;
        Runnable abandon=()->{
            s.draftPreview=null;s.draftId=null;s.selecting=false;
            ChatPhotoLocal.discardDraft(s.a,s.owner,s.thread,id);
            if(current(chat,s))reopen.run();
        };
        ChatPhotoLocal.showDraftPreview(s.a,s.owner,s.thread,id,()->current(chat,s),dialog->s.draftPreview=dialog,()->{
            s.draftPreview=null;
            if(!current(chat,s)){s.selecting=false;ChatPhotoLocal.discardDraft(s.a,s.owner,s.thread,id);s.draftId=null;return;}
            ChatPhotoLocal.exportForRelay(s.a,s.owner,s.thread,id,()->current(chat,s),(bytes,failure)->{
                s.draftId=null;ChatPhotoLocal.discardDraft(s.a,s.owner,s.thread,id);
                if(failure!=null||bytes==null){finishPhoto(chat,s,null,failure==null?"未能读取照片。":failure);return;}
                ChatPhotoV2.send(s.a,s.owner,s.accountEpoch,s.thread,bytes,()->current(chat,s),
                    (attachment,problem)->finishPhoto(chat,s,attachment,problem));
            });
        },abandon);
    }
    private static void finishPhoto(ChatUi chat,Scope s,String id,String error){
        s.selecting=false;if(!current(chat,s))return;
        if(id!=null){ChatPhotoRender.refresh(chat);TransferChatHooks.force(chat);}
        s.a.toast(error==null?"照片已发送":error);
    }
    private static ChatPhotoRelay relay(ChatUi chat,Scope s){
        if(s.relay==null)s.relay=new ChatPhotoRelay(s.a,s.owner,s.thread,()->current(chat,s));
        return s.relay;
    }
    public static boolean result(MainActivity activity,int request,int code,Intent data){
        if(request==ChatPhotoCamera.REQUEST){
            CANCELLED_CAMERAS.remove(activity);
            CameraSession capture=CAMERAS.remove(activity);if(capture==null)return true;
            Scope s=capture.scope;ChatUi chat=capture.chat;
            boolean[] delivered={false};
            capture.camera.handleActivityResult(request,code,data,(uri,cleanup)->{
                delivered[0]=true;
                if(!current(chat,s)){s.selecting=false;cleanup.run();return;}
                ChatPhotoLocal.importUri(activity,s.owner,s.thread,uri,()->current(chat,s),cleanup,
                    (id,error)->previewLocal(chat,s,id,error,()->capture(chat,s)));
            });
            if(!delivered[0]){
                s.selecting=false;
                if(code==android.app.Activity.RESULT_OK&&current(chat,s))s.a.toast("这次拍摄没有可发送的照片");
            }
            return true;
        }
        return ChatPhotoLocal.onActivityResult(activity,request,code,data);
    }
}
