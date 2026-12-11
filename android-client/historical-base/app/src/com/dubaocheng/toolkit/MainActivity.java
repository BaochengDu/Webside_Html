package com.dubaocheng.toolkit;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.Intent;
import android.content.res.ColorStateList;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.graphics.drawable.RippleDrawable;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.view.inputmethod.InputMethodManager;
import android.widget.*;
import org.json.JSONObject;
import org.json.JSONArray;
import java.util.UUID;
import java.util.function.Consumer;

public final class MainActivity extends Activity {
    static final int INK=0xff241935,PURPLE=0xff5330b8,MUTED=0xff655777,LINE=0xffe2d6ee,BG=0xfff7f2fc;
    static final int YELLOW=0xffffec97,WHITE=0xfffffdff;
    private static final String[] TABS={"聊天","通讯录","发现","我"};
    private static final String[] ICONS={"chat","people","discover","me"};
    private int tab=2,screen=0;
    private FrameLayout pane;
    private LinearLayout nav;
    private SpeechCapture microphone;
    private ChatUi chat;
    private ProfilePicture picture;
    private Moments momentUi;
    Api api;
    private boolean detail,loading;
    @Override public void onCreate(Bundle saved){
        super.onCreate(saved);
        api=new Api(this);chat=new ChatUi(this);microphone=new SpeechCapture(this);picture=new ProfilePicture(this);
        if(saved!=null)tab=saved.getInt("tab",2);
        else if(api.signedIn())tab=0;
        if(!loggedIn()&&(tab==0||tab==1))tab=2;
        LinearLayout root=column();root.setBackgroundColor(BG);
        pane=new FrameLayout(this);root.addView(pane,new LinearLayout.LayoutParams(-1,0,1));
        nav=new LinearLayout(this);nav.setPadding(dp(7),dp(4),dp(7),dp(3));nav.setBackgroundColor(WHITE);
        View line=new View(this);line.setBackgroundColor(LINE);root.addView(line,new LinearLayout.LayoutParams(-1,dp(1)));
        root.addView(nav,new LinearLayout.LayoutParams(-1,dp(60)));
        setContentView(root);
        render();
        if(api.signedIn())api.restore((data,error)->{if(!isFinishing()&&!detail&&tab==3)render();});
    }
    @Override public void onSaveInstanceState(Bundle state){state.putInt("tab",tab);super.onSaveInstanceState(state);}
    boolean loggedIn(){return api.signedIn();}
    int dp(int n){return Math.round(n*getResources().getDisplayMetrics().density);}
    public void speech(Runnable ready,Consumer<String> done,Consumer<String> error){if(!loggedIn()){error.accept("请先登录");return;}microphone.start(ready,done,error);}
    public void stopSpeech(){microphone.stop();}
    public void cancelSpeech(){microphone.cancel();}
    @Override public void onRequestPermissionsResult(int request,String[] permissions,int[] results){
        super.onRequestPermissionsResult(request,permissions,results);
        if(request==SpeechCapture.PERMISSION)microphone.permission();
    }
    @Override public void onWindowFocusChanged(boolean focused){super.onWindowFocusChanged(focused);if(focused&&microphone!=null)microphone.focus();}
    @Override protected void onStart(){super.onStart();if(chat!=null)chat.resume();}
    @Override protected void onStop(){chat.pause();microphone.background();super.onStop();}
    @Override protected void onDestroy(){chat.deactivate();microphone.cancel();OfflineTools.close();super.onDestroy();}
    @Override protected void onActivityResult(int request,int result,Intent data){
        super.onActivityResult(request,result,data);
        if(picture.result(request,result,data))return;
        if(momentUi!=null&&momentUi.result(request,result,data))return;
        OfflineTools.onActivityResult(this,request,result,data);
    }
    @Override public void onBackPressed(){if(detail){if(chat.onBack())return;closeDetail();}else if(tab!=2)select(2);else super.onBackPressed();}
    void showDetail(View content){
        if(isDestroyed())return;
        screen++;detail=true;pane.removeAllViews();pane.addView(content,new FrameLayout.LayoutParams(-1,-1));nav.setVisibility(View.GONE);
    }
    void closeDetail(){if(isDestroyed())return;OfflineTools.close();microphone.cancel();chat.deactivate();hideKeyboard();render();}
    private void select(int value){
        if(value==tab&&!detail)return;
        OfflineTools.close();microphone.cancel();chat.deactivate();hideKeyboard();tab=value;render();
    }
    private void render(){
        if(isDestroyed())return;
        screen++;detail=false;nav.setVisibility(View.VISIBLE);nav.removeAllViews();pane.removeAllViews();
        for(int i=0;i<4;i++){
            final int pos=i;LinearLayout slot=column();slot.setGravity(Gravity.CENTER);slot.setPadding(dp(3),dp(4),dp(3),dp(2));
            slot.setBackground(actionBg(i==tab?0xffede2ff:WHITE,16,0));
            Icon image=new Icon(this,ICONS[i],i==tab?PURPLE:MUTED);
            slot.addView(image,new LinearLayout.LayoutParams(dp(24),dp(24)));
            TextView name=label(TABS[i],11,i==tab?PURPLE:MUTED,i==tab);name.setGravity(Gravity.CENTER);slot.addView(name);
            slot.setContentDescription(TABS[i]);slot.setSelected(i==tab);slot.setFocusable(true);slot.setOnClickListener(v->select(pos));
            LinearLayout.LayoutParams lp=new LinearLayout.LayoutParams(0,-1,1);lp.setMargins(dp(2),0,dp(2),0);nav.addView(slot,lp);
        }
        View view=tab==2?discover():tab==3?me():!loggedIn()?gate(TABS[tab]):tab==0?chat.chatTab():chat.contactsTab();
        pane.addView(view,new FrameLayout.LayoutParams(-1,-1));
    }
    LinearLayout column(){LinearLayout box=new LinearLayout(this);box.setOrientation(LinearLayout.VERTICAL);return box;}
    LinearLayout row(){LinearLayout box=new LinearLayout(this);box.setGravity(Gravity.CENTER_VERTICAL);return box;}
    TextView label(String value,int size,int color,boolean strong){
        TextView out=new TextView(this);out.setText(value);out.setTextColor(color);out.setTextSize(size);
        if(strong)out.setTypeface(Typeface.DEFAULT,Typeface.BOLD);return out;
    }
    GradientDrawable card(int fill,int radius,int border){
        GradientDrawable d=new GradientDrawable();d.setColor(fill);d.setCornerRadius(dp(radius));if(border!=0)d.setStroke(dp(1),border);return d;
    }
    RippleDrawable actionBg(int fill,int radius,int border){return new RippleDrawable(ColorStateList.valueOf(0x225330b8),card(fill,radius,border),null);}
    void toast(String message){if(!isDestroyed())Toast.makeText(this,message,Toast.LENGTH_SHORT).show();}
    void hideKeyboard(){View focused=getCurrentFocus();if(focused!=null)((InputMethodManager)getSystemService(INPUT_METHOD_SERVICE)).hideSoftInputFromWindow(focused.getWindowToken(),0);}
    TextView button(String title,int fill,Runnable run){
        TextView b=label(title,15,INK,true);b.setGravity(Gravity.CENTER);b.setMinimumHeight(dp(46));b.setPadding(dp(14),dp(8),dp(14),dp(8));
        b.setBackground(actionBg(fill,13,LINE));b.setFocusable(true);b.setOnClickListener(v->run.run());return b;
    }
    private View header(String title,boolean back,String action,Runnable onAction){
        LinearLayout bar=row();bar.setPadding(dp(12),dp(7),dp(12),dp(7));bar.setMinimumHeight(dp(56));bar.setBackgroundColor(WHITE);
        TextView left=label(back?"‹":"✦",24,back?PURPLE:INK,true);left.setGravity(Gravity.CENTER);
        if(back){left.setContentDescription("返回");left.setOnClickListener(v->onBackPressed());left.setBackground(actionBg(WHITE,12,0));}else left.setBackground(card(YELLOW,12,INK));
        bar.addView(left,new LinearLayout.LayoutParams(dp(40),dp(40)));
        TextView center=label(title,19,INK,true);center.setGravity(Gravity.CENTER);bar.addView(center,new LinearLayout.LayoutParams(0,-2,1));
        TextView right=label(action==null?"":action,14,PURPLE,true);right.setGravity(Gravity.CENTER);
        if(onAction!=null){right.setFocusable(true);right.setOnClickListener(v->onAction.run());right.setBackground(actionBg(WHITE,12,0));}
        bar.addView(right,new LinearLayout.LayoutParams(dp(47),dp(40)));return bar;
    }
    private LinearLayout content(LinearLayout parent){
        ScrollView scroll=new ScrollView(this);scroll.setFillViewport(false);
        parent.addView(scroll,new LinearLayout.LayoutParams(-1,0,1));
        LinearLayout list=column();list.setPadding(dp(16),dp(14),dp(16),dp(18));scroll.addView(list,new ScrollView.LayoutParams(-1,-2));return list;
    }
    private void append(LinearLayout target,View child,int top){
        LinearLayout.LayoutParams span=new LinearLayout.LayoutParams(-1,-2);span.topMargin=dp(top);target.addView(child,span);
    }
    private LinearLayout hero(String eyebrow,String heading,String sub){
        LinearLayout card=column();card.setPadding(dp(17),dp(15),dp(17),dp(17));
        GradientDrawable gradient=new GradientDrawable(GradientDrawable.Orientation.TL_BR,new int[]{0xffffefb7,0xfff1e4ff,0xffe3d7ff});
        gradient.setCornerRadius(dp(19));gradient.setStroke(dp(1),0xffcabae5);card.setBackground(gradient);
        card.addView(label(eyebrow,11,PURPLE,true));append(card,label(heading,29,INK,true),4);append(card,label(sub,14,MUTED,false),6);return card;
    }
    private View listItem(String symbol,String title,String sub,int tint,Runnable click){
        LinearLayout r=row();r.setPadding(dp(11),dp(10),dp(12),dp(10));r.setBackground(actionBg(WHITE,13,LINE));r.setFocusable(true);r.setOnClickListener(v->click.run());
        TextView mark=label(symbol,17,INK,true);mark.setGravity(Gravity.CENTER);mark.setBackground(card(tint,10,0));r.addView(mark,new LinearLayout.LayoutParams(dp(37),dp(37)));
        LinearLayout words=column();words.setPadding(dp(12),0,dp(8),0);words.addView(label(title,16,INK,true));
        if(sub!=null)append(words,label(sub,12,MUTED,false),2);
        r.addView(words,new LinearLayout.LayoutParams(0,-2,1));TextView arrow=label("›",23,PURPLE,false);r.addView(arrow);return r;
    }
    private View discover(){
        LinearLayout frame=column();frame.addView(header("发现",false,null,null));
        LinearLayout box=content(frame);
        append(box,hero("✦  BOWEN TOOLKIT / 02","发现","常用工具装在手机里，断网也能用本地功能。"),0);
        append(box,listItem("圈","朋友圈",loggedIn()?"看动态、点赞和回复":"登录后查看朋友圈",0xffeedcff,()->{if(loggedIn())moments();else select(3);}),14);
        append(box,listItem("图","图片工具","压缩、调整大小和格式转换",0xffd7f4da,()->tool("image")),7);
        append(box,listItem("PDF","PDF 工具","合并、拆分与提取页",0xffffe6e7,()->tool("pdf")),7);
        append(box,listItem("扫","证件扫描","校正、滤镜与导出",0xffffe9ab,()->tool("scan")),7);
        append(box,listItem("字","视频字幕","设备上生成普通话字幕",0xffdce7ff,()->tool("subtitles")),7);
        append(box,listItem("玩","小游戏","本地游玩",0xffffe9ab,()->tool("games")),7);
        return frame;
    }
    private void tool(String key){
        String name=key.equals("image")?"图片工具":key.equals("pdf")?"PDF 工具":key.equals("scan")?"证件扫描":key.equals("subtitles")?"视频字幕":"小游戏";
        LinearLayout tool=column();
        tool.addView(titled(name,null,null));
        tool.addView(OfflineTools.open(this,key),new LinearLayout.LayoutParams(-1,0,1));
        showDetail(tool);
    }
    private View gate(String title){
        LinearLayout frame=column();frame.addView(header(title,false,null,null));LinearLayout list=content(frame);
        append(list,hero("✦  BOWEN / ACCOUNT","登录后继续","聊天、通讯录和朋友圈需要登录。发现页的本地工具不用登录。"),0);
        append(list,button("去登录",YELLOW,()->select(3)),13);return frame;
    }
    private JSONObject account(){JSONObject a=api.cachedAccount();if(a==null)return new JSONObject();JSONObject p=a.optJSONObject("profile");return p==null?a:p;}
    private View me(){
        LinearLayout frame=column();frame.addView(header("我",false,null,null));LinearLayout list=content(frame);
        if(!loggedIn()){
            append(list,hero("✦  BOWEN / ACCOUNT","登录工具箱","用小站账号 ID 或邮箱登录。"),0);
            EditText identity=field("账号 ID / 邮箱",false);EditText pass=field("密码",true);
            append(list,identity,14);append(list,pass,8);TextView status=label("",13,MUTED,false);append(list,status,6);
            final int expected=screen;
            Runnable sign=()->{
                String id=identity.getText().toString().trim(),password=pass.getText().toString();
                if(loading)return;
                if(id.isEmpty()||password.isEmpty()){status.setText("请输入账号和密码");return;}
                hideKeyboard();loading=true;status.setText("正在登录…");
                api.login(id,password,(data,error)->{
                    loading=false;
                    if(screen!=expected||isDestroyed())return;
                    if(error!=null){status.setText(error);return;}
                    pass.getText().clear();tab=0;render();
                });
            };
            append(list,button("登录",YELLOW,sign),9);
            pass.setOnEditorActionListener((v,action,event)->{if(action==android.view.inputmethod.EditorInfo.IME_ACTION_DONE){sign.run();return true;}return false;});
            append(list,listItem("＋","注册或找回密码","用小站网页注册，再回到 App 登录",0xffedddff,()->openOfficial("/account.html")),11);
            return frame;
        }
        JSONObject p=account();
        String handle=api.username(),nick=p.optString("nickname",handle==null?"Bowen 用户":handle);
        append(list,hero("✦  BOWEN / ME",nick,handle==null?"小站账号":"@"+handle),0);
        LinearLayout photoLine=row();photoLine.setPadding(dp(12),dp(8),dp(12),dp(8));photoLine.setBackground(card(WHITE,13,LINE));
        ImageView avatar=new ImageView(this);avatar.setScaleType(ImageView.ScaleType.CENTER_CROP);avatar.setBackground(card(YELLOW,12,0));avatar.setClipToOutline(true);
        photoLine.addView(avatar,new LinearLayout.LayoutParams(dp(58),dp(58)));
        if(handle!=null)api.avatar(avatar,handle);
        TextView change=button("选择头像",0xfff7edff,picture::open);
        LinearLayout.LayoutParams w=new LinearLayout.LayoutParams(0,-2,1);w.leftMargin=dp(11);photoLine.addView(change,w);append(list,photoLine,13);
        append(list,listItem("人","我的主页","查看关注、粉丝与主页资料",0xffedddff,()->{if(handle!=null)chat.profile(handle);}),8);
        append(list,listItem("名","修改昵称","只改昵称，账号 ID 不变",0xffffe8b7,()->editNickname(nick)),7);
        append(list,listItem("圈","朋友圈","看小站动态",0xffdfebff,this::moments),7);
        append(list,listItem("设","设置","关于、退出登录",0xffe5ddff,this::settings),7);
        return frame;
    }
    private EditText field(String hint,boolean password){
        EditText e=new EditText(this);e.setSingleLine(true);e.setHint(hint);e.setTextColor(INK);e.setHintTextColor(MUTED);
        e.setPadding(dp(12),dp(12),dp(12),dp(12));e.setBackground(card(WHITE,13,LINE));
        e.setInputType(password?android.text.InputType.TYPE_CLASS_TEXT|android.text.InputType.TYPE_TEXT_VARIATION_PASSWORD:android.text.InputType.TYPE_CLASS_TEXT|android.text.InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS);
        e.setImeOptions(android.view.inputmethod.EditorInfo.IME_ACTION_DONE);return e;
    }
    private void editNickname(String nick){
        final EditText e=field("新昵称",false);e.setMaxLines(1);e.setFilters(new android.text.InputFilter[]{new android.text.InputFilter.LengthFilter(40)});e.setText(nick);
        new AlertDialog.Builder(this).setTitle("修改昵称").setView(e).setNegativeButton("取消",null).setPositiveButton("保存",(dialog,which)->{
            String name=e.getText().toString().trim();if(name.isEmpty()){toast("昵称不能为空");return;}
            api.put("/api/cloud-session",json("action","nickname_save","args",json("nickname",name)),(out,error)->{
                if(error!=null){toast(error);return;}api.me((updated,failed)->{if(!isDestroyed()&&!detail&&tab==3)render();});toast("昵称已更新");
            });
        }).show();
    }
    private void settings(){
        LinearLayout frame=column();frame.addView(header("设置",true,null,null));LinearLayout list=content(frame);
        append(list,hero("✦  BOWEN / SETTINGS",getString(R.string.app_name),"2.0.0 试用版 · 原生客户端"),0);
        append(list,listItem("隐","本机与联网","工具和语音识别在设备上运行",0xffdfebff,()->new AlertDialog.Builder(this).setTitle("本机与联网").setMessage("图片、PDF、字幕语音识别等本地功能无需上传。登录、好友、朋友圈、消息同步和 AI 回复需要联网。退出登录会移除本账号的登录凭据和头像缓存。").setPositiveButton("知道了",null).show()),12);
        append(list,button("退出登录",0xffffe6e7,()->new AlertDialog.Builder(this).setTitle("退出登录？").setMessage("退出后仍可以使用发现页的本地工具。").setNegativeButton("取消",null).setPositiveButton("退出",(d,n)->{
            chat.deactivate();microphone.cancel();api.logout((data,error)->{tab=3;render();});
        }).show()),11);
        showDetail(frame);
    }
    void avatarChanged(){String user=api.username();if(user!=null)api.refreshAvatar(user);if(!detail&&tab==3)render();}
    void openOfficial(String path){try{startActivity(new Intent(Intent.ACTION_VIEW,android.net.Uri.parse("https://dubaocheng.com"+path)));}catch(RuntimeException e){toast("本机没有可用浏览器");}}
    static JSONObject json(Object... parts){JSONObject o=new JSONObject();try{for(int i=0;i+1<parts.length;i+=2)o.put((String)parts[i],parts[i+1]);}catch(Exception e){throw new IllegalArgumentException(e);}return o;}
    private void moments(){momentUi=new Moments(this);momentUi.open();}
    void openPerson(String handle){chat.profile(handle);}
    View titled(String title,String action,Runnable run){return header(title,true,action,run);}
    LinearLayout scrollContent(LinearLayout parent){return content(parent);}
    void add(LinearLayout target,View child,int margin){append(target,child,margin);}
}
