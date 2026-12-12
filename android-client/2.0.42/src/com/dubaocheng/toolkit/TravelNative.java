package com.dubaocheng.toolkit;
import android.app.Dialog;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Context;
import android.content.Intent;
import android.content.res.ColorStateList;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.graphics.drawable.RippleDrawable;
import android.net.Uri;
import android.text.InputFilter;
import android.text.InputType;
import android.view.Gravity;
import android.view.View;
import android.view.Window;
import android.view.WindowManager;
import android.widget.*;
import org.json.*;
import java.net.URI;
import java.util.*;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.function.Consumer;
import java.util.regex.*;

final class TravelNative {
 static final ExecutorService WORK=Executors.newSingleThreadExecutor();
 static final Pattern ID=Pattern.compile("(?i)[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}");
 private static final Pattern MARKER=Pattern.compile("\\[\\[trip:("+ID.pattern()+")\\]\\]");
 private static final Pattern HANDLE=Pattern.compile("[a-z0-9_]{3,32}");
 final MainActivity a; final String owner; final long epoch; final TravelCache cache;
 final int ink,muted,surface,canvas,light,accent,line;
 LinearLayout root; ScrollView scroll; String current="",day=""; boolean pending; int generation; Dialog popup; Runnable chatBack;
 private static final int GOLD=0xffffe28a,DANGER=0xffe84e71;

 private TravelNative(MainActivity a){
  this.a=a;owner=a.api.username();epoch=a.api.subtitleCloudSession();cache=new TravelCache(a);
  boolean d=Appearance.dark(a);
  ink=d?0xfffbf0ff:0xff29163a;muted=d?0xffd1bdd9:0xff655175;
  surface=d?0xff292133:0xfffffbff;canvas=d?0xff1b1525:0xfffaf7fd;
  light=d?0xff403059:0xffeee4fc;accent=d?0xffd7baff:0xff6837a7;line=d?0xff604a77:0xffded0eb;
 }
 static void open(MainActivity a){new TravelNative(a).open("");}
 static void sweep(Context a){TravelCache.schedule(a);}
 // Exact marker only; older stored conversations need no migration.
 static String chatTripId(String body){
  if(body==null||body.length()!=45)return null;
  Matcher m=MARKER.matcher(body);
  return m.matches()?m.group(1).toLowerCase(Locale.ROOT):null;
 }
 private static final String CHAT_LABEL="[旅行行程]";
 private static final java.util.LinkedHashMap<String,ChatMeta> CHAT_META=new java.util.LinkedHashMap<>();
 private static final java.util.Map<String,ArrayList<Consumer<ChatMeta>>> CHAT_PENDING=new java.util.HashMap<>();
 private static final class ChatMeta {
  final String title,date;final long checked;
  ChatMeta(String title,String date){this.title=title;this.date=date;checked=System.currentTimeMillis();}
 }
 static String chatDate(String start,String end){
  try{
   CivilDate x=CivilDate.parse(start),y=CivilDate.parse(end);
   if(y.isBefore(x))return "";
   String s=x.getMonthValue()+"月"+x.getDayOfMonth()+"日";
   if(start.equals(end))return s;
   String t=y.getMonthValue()+"月"+y.getDayOfMonth()+"日";
   return x.getYear()==y.getYear()?s+" – "+t:x.getYear()+"年"+s+" – "+y.getYear()+"年"+t;
  }catch(Exception ignored){return "";}
 }
 private static ChatMeta chatMeta(String id,JSONObject o){
  if(o==null||!id.equalsIgnoreCase(o.optString("id")))return new ChatMeta("","");
  String title=o.optString("title").replaceAll("[\\r\\n\\t]+"," ").trim();
  if(title.length()>100)title=title.substring(0,100);
  return new ChatMeta(title,chatDate(o.optString("start"),o.optString("end")));
 }
 private void chatMetadata(String id,Consumer<ChatMeta> apply){
  if(!activeAccount())return;
  String key=scope(id)+":"+epoch;
  ChatMeta recent=CHAT_META.get(key);
  if(recent!=null&&System.currentTimeMillis()-recent.checked>=0&&System.currentTimeMillis()-recent.checked<60000){
   apply.accept(recent);return;
  }
  ArrayList<Consumer<ChatMeta>> wait=CHAT_PENDING.get(key);
  if(wait!=null){if(wait.size()<80)wait.add(apply);return;}
  if(CHAT_PENDING.size()>=16)return;
  ArrayList<Consumer<ChatMeta>> group=new ArrayList<>();group.add(apply);CHAT_PENDING.put(key,group);
  WORK.execute(()->{
   ChatMeta meta=new ChatMeta("","");
   try {
    if(activeAccount()){
     // Show the existing encrypted, account-scoped snapshot during the refresh.
     ChatMeta cached=chatMeta(id,cache.read(scope(id)));
     if(!cached.title.isEmpty()){
      meta=cached;
      a.runOnUiThread(()->{
       if(activeAccount())for(Consumer<ChatMeta> c:new ArrayList<>(group))c.accept(cached);
      });
     }
     JSONObject item=null;String code;
     try{item=call("get",j("id",id));code=status(item);}catch(Exception e){code=status(e);}
     if(activeAccount()&&"ok".equals(code)){
      meta=chatMeta(id,item);if(!meta.title.isEmpty())cache.put(scope(id),item);
     }else if(activeAccount()&&inaccessible(code)){
      cache.remove(scope(id));meta=new ChatMeta("","");
     }
    }
   } finally {
    ChatMeta result=meta;
    a.runOnUiThread(()->{
     CHAT_PENDING.remove(key);
     if(!activeAccount())return;
     if(CHAT_META.size()>=96&&!CHAT_META.containsKey(key))CHAT_META.remove(CHAT_META.keySet().iterator().next());
     CHAT_META.put(key,result);
     for(Consumer<ChatMeta> c:group)c.accept(result);
    });
   }
  });
 }
 static void chatPreview(TextView text,MainActivity a,String body){
  String id=chatTripId(body);if(id==null)return;
  text.setText(CHAT_LABEL);
  java.lang.ref.WeakReference<TextView> ref=new java.lang.ref.WeakReference<>(text);
  new TravelNative(a).chatMetadata(id,m->{TextView v=ref.get();if(v!=null)v.setText(m.title.isEmpty()?CHAT_LABEL:CHAT_LABEL+" "+m.title);});
 }
 // Keep the width independent of the full-width divider and long titles.
 static int chatCardWidthPx(int preferred,int available){
  return available < 0 ? preferred : Math.min(preferred,available);
 }
 private static final class CompactChatCard extends LinearLayout {
  private final int preferredWidth;
  CompactChatCard(Context context,int preferredWidth){
   super(context);this.preferredWidth=preferredWidth;setOrientation(VERTICAL);
  }
  @Override protected void onMeasure(int widthSpec,int heightSpec){
   final int available=MeasureSpec.getMode(widthSpec)==MeasureSpec.UNSPECIFIED ? -1 : MeasureSpec.getSize(widthSpec);
   super.onMeasure(MeasureSpec.makeMeasureSpec(chatCardWidthPx(preferredWidth,available),MeasureSpec.EXACTLY),heightSpec);
  }
 }
 static View chatCard(TextView original,MainActivity a,JSONObject msg,ChatUi chat){
  if(msg==null||msg.optBoolean("recalled")||msg.optBoolean("is_recalled")||!msg.isNull("recalled_at"))return original;
  String id=chatTripId(msg.optString("body"));if(id==null)return original;
  TravelNative t=new TravelNative(a);
  final boolean dark=Appearance.dark(a);
  int top=dark?0xff382b4b:0xfffaf4ff,bottom=dark?0xff4a3561:0xffeaddfa;
  GradientDrawable panel=new GradientDrawable(GradientDrawable.Orientation.TL_BR,new int[]{top,bottom});
  panel.setCornerRadius(t.dp(13));panel.setStroke(t.dp(1),t.line);
  LinearLayout card=new CompactChatCard(a,t.dp(204));
  card.setBackground(new RippleDrawable(ColorStateList.valueOf(0x306d3eb3),panel,t.shape(-1,0,13)));
  t.pad(card,12,8);
  card.addView(t.travelHeading("旅行行程",12,t.accent));
  TextView title=t.label("共享行程",18,t.ink,true);
  title.setMaxLines(2);title.setEllipsize(android.text.TextUtils.TruncateAt.END);t.add(card,title,3);
  TextView date=t.label("",12,t.muted,false);date.setVisibility(View.GONE);t.add(card,date,1);
  View divider=new View(a);divider.setBackgroundColor(t.line);
  LinearLayout.LayoutParams rule=new LinearLayout.LayoutParams(-1,t.dp(1));rule.topMargin=t.dp(5);card.addView(divider,rule);
  t.add(card,t.label("查看行程  ›",13,t.accent,true),4);
  card.setContentDescription("旅行行程，点击查看");
  card.setFocusable(true);card.setOnClickListener(v->{
   TravelNative trip=new TravelNative(a);
   final View previous=chat.actionsRoot(); final String thread=chat.actionsThread();
   if(previous!=null&&previous.isAttachedToWindow()){
    a.hideKeyboard();
    trip.chatBack=()->{
     if(trip.activeAccount()&&previous==chat.actionsRoot()&&sameThread(thread,chat.actionsThread()))a.showDetail(previous);
     else a.closeDetail();
    };
   }
   trip.open(id);
  });
  java.lang.ref.WeakReference<LinearLayout> cardRef=new java.lang.ref.WeakReference<>(card);
  java.lang.ref.WeakReference<TextView> titleRef=new java.lang.ref.WeakReference<>(title),dateRef=new java.lang.ref.WeakReference<>(date);
  t.chatMetadata(id,m->{
   LinearLayout c=cardRef.get();TextView name=titleRef.get(),when=dateRef.get();
   if(c==null||name==null||when==null)return;
   name.setText(m.title.isEmpty()?"共享行程":m.title);
   when.setText(m.date);when.setVisibility(m.date.isEmpty()?View.GONE:View.VISIBLE);
   c.setContentDescription(m.title.isEmpty()?"旅行行程，点击查看":"旅行行程，"+m.title+"，点击查看");
  });
  return card;
 }
 static void categorize(MainActivity a,LinearLayout parent,String text){
  TravelNative t=new TravelNative(a);
  TextView title=t.label(text,15,t.accent,true);
  title.setPadding(t.dp(2),t.dp(15),0,t.dp(7));
  parent.addView(title,new LinearLayout.LayoutParams(-1,-2));
 }
 static void addDiscover(MainActivity a,LinearLayout parent){
  boolean signed=a.api.signedIn();
  categorize(a,parent,"生活");
  TravelNative t=new TravelNative(a);
  LinearLayout row=t.horizontal();row.setGravity(Gravity.CENTER_VERTICAL);
  row.setBackground(t.ripple(t.surface,t.line,18));t.pad(row,14,12);
  View icon=t.plane(t.accent,23);icon.setBackground(t.shape(t.light,0,13));
  row.addView(icon,new LinearLayout.LayoutParams(t.dp(45),t.dp(45)));
  LinearLayout desc=t.column();LinearLayout.LayoutParams descLp=new LinearLayout.LayoutParams(0,-2,1);
  descLp.leftMargin=t.dp(12);row.addView(desc,descLp);
  desc.addView(t.label("旅行行程",17,t.ink,true));
  t.add(desc,t.label(signed?"安排时间、查看地图、和好友一起出发":"登录后创建、分享或加入行程",13,t.muted,false),3);
  row.addView(t.label("›",21,t.accent,true));row.setOnClickListener(v->open(a));row.setFocusable(true);
  parent.addView(row,new LinearLayout.LayoutParams(-1,-2));
 }
 private void open(String id){
  if(!activeAccount()){toast("请先登录，再查看旅行行程");return;}
  TravelCache.schedule(a);load(id,true);
 }
 private boolean activeAccount(){return owner!=null&&HANDLE.matcher(owner).matches()&&!a.isDestroyed()&&a.api.signedIn()&&owner.equals(a.api.username())&&epoch==a.api.subtitleCloudSession();}
 private boolean shown(int g){return g==generation&&root!=null&&root.isAttachedToWindow()&&activeAccount();}
 private String scope(String id){return owner+":"+(id.isEmpty()?"list":id);}
 static boolean uuid(String s){return s!=null&&ID.matcher(s).matches();}
 static JSONObject j(Object... kv){
  JSONObject o=new JSONObject();
  try{for(int i=0;i<kv.length;i+=2)o.put((String)kv[i],kv[i+1]);}catch(JSONException e){throw new IllegalArgumentException(e);}
  return o;
 }
 private static JSONArray arr(JSONObject o,String key){JSONArray x=o.optJSONArray(key);return x==null?new JSONArray():x;}
 private JSONObject call(String op,JSONObject payload)throws Exception {
  return a.api.travelNative(owner,epoch,j("action","travel","args",j("op",op,"p",payload)));
 }
 static String status(JSONObject o){return o==null?"network":o.optString("status","network");}
 static String status(Exception e){if(e instanceof Api.Failure){int h=((Api.Failure)e).status;
  if(h==401)return "login";if(h==403)return "denied";if(h==404||h==410)return "missing";if(h==409)return "conflict";if(h==429)return "limited";}
  return "network";
 }
 static boolean inaccessible(String s){return "denied".equals(s)||"missing".equals(s)||"login".equals(s);}
 private static String error(String s){
  switch(s){case "login":return "请重新登录后再试。";case "denied":return "你没有权限进行这个操作。";case "missing":return "行程不存在、不可访问，或邀请码已失效。";case "conflict":return "安排已被修改，刷新后再试。";case "limited":return "操作次数已达上限，请稍后再试。";case "invalid":return "请检查填写内容。";default:return "网络暂时不可用，请稍后重试。";}
 }
 private void load(String id,boolean reset) {
  if(!id.isEmpty()&&!uuid(id))return;
  if(reset)day="";
  if(popup!=null){popup.dismiss();popup=null;}
  pending=false;current=id;int g=++generation;
  screen(id,"正在加载行程…");
  WORK.execute(()->{
   if(!activeAccount())return;
   JSONObject stored=cache.read(scope(id));
   if(stored!=null)a.runOnUiThread(()->{if(shown(g))draw(id,stored,"正在刷新 · 当前显示本机缓存",false);});
   JSONObject data=null;String code;
   try{data=call(id.isEmpty()?"list":"get",id.isEmpty()?j():j("id",id));code=status(data);}catch(Exception e){code=status(e);}
   if(!activeAccount())return;
   if("ok".equals(code))cache.put(scope(id),data);
   else if(inaccessible(code)){
    cache.remove(scope(id));cache.remove(scope(""));
    if(id.isEmpty()||"login".equals(code))cache.trim(owner,null);
   }
   JSONObject result=data;String outcome=code;
   a.runOnUiThread(()->{
    if(!shown(g))return;
    if("ok".equals(outcome))draw(id,result,"",true);
    else if(stored!=null&&!inaccessible(outcome)&&cacheStillFresh(id,stored))draw(id,stored,"刷新失败 · 显示本机缓存",false);
    else screen(id,error(outcome));
   });
  });
 }
 // A cached preview is read-only. When the app stays open across its expiry, remove it
 // from view too (not only from persistent storage).
 private boolean cacheStillFresh(String id,JSONObject data){
  return cachedBorn>0&&TravelCache.fresh(System.currentTimeMillis(),cachedBorn)&&id.equals(current);
 }
 private long cachedBorn; private void setBorn(String id){
  cachedBorn=cache.writtenTime(scope(id));
 }
 private void draw(String id,JSONObject o,String note,boolean live){
  if(!live){
   setBorn(id);long remaining=cachedBorn+TravelCache.TTL-System.currentTimeMillis();
   if(remaining<=0)return;
   int g=generation;long expected=cachedBorn;
   root.postDelayed(()->{if(shown(g)&&cachedBorn==expected){cachedBorn=0;screen(id,"本机缓存已到期，请重新刷新。");}},remaining);
  } else cachedBorn=0;
  LinearLayout body=screen(id,note);if(id.isEmpty())list(body,o,live);else detail(body,o,live);
 }
 private void mutate(String op,JSONObject p,Consumer<JSONObject> success,Consumer<String> failed){
  if(pending||!activeAccount())return;
  pending=true;int g=generation;String id=p.optString("id");
  WORK.execute(()->{
   JSONObject data=null;String code;
   try{data=call(op,p);code=status(data);}catch(Exception e){code=status(e);}
   if(!activeAccount())return;
   if(("ok".equals(code)&&!op.equals("code")&&!op.equals("link_create"))||inaccessible(code)){
    cache.remove(scope(""));if(uuid(id))cache.remove(scope(id));
    if("login".equals(code))cache.trim(owner,null);
   }
   JSONObject result=data;String outcome=code;
   a.runOnUiThread(()->{
    if(!shown(g))return;pending=false;
    if("ok".equals(outcome))success.accept(result);
    else if((inaccessible(outcome)&&uuid(id)&&current.equals(id)&&!op.equals("role")&&!op.equals("share"))||"login".equals(outcome)){
     if(popup!=null)popup.dismiss();screen(current,error(outcome));
    }else failed.accept(outcome);
   });
  });
 }
 private int dp(int n){return Math.round(a.getResources().getDisplayMetrics().density*n);}
 private LinearLayout column(){LinearLayout v=new LinearLayout(a);v.setOrientation(1);return v;}
 private LinearLayout horizontal(){LinearLayout v=new LinearLayout(a);v.setOrientation(0);return v;}
 private void pad(View v,int x,int y){v.setPadding(dp(x),dp(y),dp(x),dp(y));}
 private void add(LinearLayout p,View v,int gap){LinearLayout.LayoutParams l=new LinearLayout.LayoutParams(-1,-2);l.topMargin=dp(gap);p.addView(v,l);}
 private GradientDrawable shape(int color,int stroke,int radius){
  GradientDrawable g=new GradientDrawable();g.setColor(color);g.setCornerRadius(dp(radius));if(stroke!=0)g.setStroke(dp(1),stroke);return g;
 }
 private RippleDrawable ripple(int color,int stroke,int radius){
  return new RippleDrawable(ColorStateList.valueOf(0x277f53bb),shape(color,stroke,radius),shape(-1,0,radius));
 }
 private TextView label(String text,int size,int color,boolean bold){
  TextView v=new TextView(a);v.setText(text);v.setTextColor(color);v.setTextSize(size);if(bold)v.setTypeface(Typeface.DEFAULT,Typeface.BOLD);return v;
 }
 private TextView button(String text,boolean gold,Runnable run){
  TextView v=label(text,14,gold?0xff321d3b:accent,true);pad(v,11,8);v.setMinHeight(dp(45));v.setGravity(Gravity.CENTER);
  v.setBackground(ripple(gold?GOLD:light,0,13));v.setOnClickListener(x->run.run());v.setFocusable(true);return v;
 }
 private void controls(LinearLayout p,View... vs){
  LinearLayout row=horizontal();
  for(int i=0;i<vs.length;i++){LinearLayout.LayoutParams l=new LinearLayout.LayoutParams(0,-2,1);if(i>0)l.leftMargin=dp(8);row.addView(vs[i],l);}
  add(p,row,12);
 }
 private LinearLayout box(int color){
  LinearLayout x=column();pad(x,15,13);x.setBackground(shape(color,line,18));return x;
 }
 private void toast(String s){Toast.makeText(a,s,Toast.LENGTH_SHORT).show();}
 static boolean sameThread(String original,String current){return original!=null&&!original.isEmpty()&&original.equals(current);}
 private void leave(String id){
  if(chatBack==null&&!id.isEmpty()){load("",true);return;}
  ++generation;
  if(popup!=null){popup.dismiss();popup=null;}
  if(chatBack!=null){Runnable back=chatBack;chatBack=null;back.run();}
  else a.closeDetail();
 }
 private View plane(int color,int size){
  return new View(a){
   final Paint paint=new Paint(Paint.ANTI_ALIAS_FLAG);
   final android.graphics.Path outline=new android.graphics.Path();
   {paint.setColor(color);paint.setStyle(Paint.Style.STROKE);paint.setStrokeWidth(1.65f);paint.setStrokeJoin(Paint.Join.ROUND);paint.setStrokeCap(Paint.Cap.ROUND);
    outline.moveTo(2.8f,10.3f);outline.lineTo(21f,3.2f);outline.lineTo(16.2f,21);outline.lineTo(11.6f,14.2f);outline.close();
    outline.moveTo(11.6f,14.2f);outline.lineTo(21f,3.2f);
    outline.moveTo(11.6f,14.2f);outline.lineTo(10.7f,19f);outline.lineTo(13.1f,16.4f);
   }
   @Override protected void onDraw(Canvas c){
    super.onDraw(c);float span=Math.min(dp(size),Math.min(getWidth(),getHeight()));if(span<=0)return;
    c.save();c.translate((getWidth()-span)/2f,(getHeight()-span)/2f);c.scale(span/24f,span/24f);
    c.drawPath(outline,paint);c.restore();
   }
  };
 }
 private View travelHeading(String name,int size,int color){
  LinearLayout heading=horizontal();heading.setGravity(Gravity.CENTER_VERTICAL);
  heading.addView(plane(accent,16),new LinearLayout.LayoutParams(dp(20),dp(20)));
  LinearLayout.LayoutParams labelParams=new LinearLayout.LayoutParams(-2,-2);labelParams.leftMargin=dp(5);
  heading.addView(label(name,size,color,true),labelParams);
  return heading;
 }
 private LinearLayout screen(String id,String status){
  LinearLayout fresh=column();fresh.setBackgroundColor(canvas);
  LinearLayout top=horizontal();top.setGravity(Gravity.CENTER_VERTICAL);pad(top,12,5);top.setBackgroundColor(light);
  Runnable backAction=()->leave(id);
  TextView back=button("‹",false,backAction);
  back.setTextSize(25);back.setContentDescription("返回");top.addView(back,new LinearLayout.LayoutParams(dp(48),dp(48)));
  TextView title=label("旅行行程",19,ink,true);
  LinearLayout.LayoutParams tl=new LinearLayout.LayoutParams(0,-2,1);tl.leftMargin=dp(6);top.addView(title,tl);
  top.addView(button("刷新",false,()->load(id,false)));
  fresh.addView(top,new LinearLayout.LayoutParams(-1,-2));
  scroll=new ScrollView(a);scroll.setFillViewport(false);scroll.setClipToPadding(false);scroll.setVerticalScrollBarEnabled(false);
  fresh.addView(scroll,new LinearLayout.LayoutParams(-1,0,1));
  LinearLayout body=column();pad(body,15,14);scroll.addView(body,new ScrollView.LayoutParams(-1,-2));
  if(!status.isEmpty()){TextView s=label(status,13,muted,false);pad(s,3,3);add(body,s,0);}
  root=fresh;
  a.v205Detail(root,backAction);
  return body;
 }
 private void list(LinearLayout p,JSONObject o,boolean live){
  LinearLayout hero=box(light);
  hero.addView(travelHeading("和好友一起出发",13,accent));
  add(hero,label("我的旅行",27,ink,true),5);
  if(live)controls(hero,button("输入邀请码",false,this::join),button("＋ 新建行程",true,this::create));
  add(p,hero,8);
  JSONArray items=arr(o,"items");
  if(items.length()==0)add(p,label("还没有行程。创建一个，或输入好友的邀请码。",15,muted,false),17);
  boolean hasOwned=false;
  for(int i=0;i<items.length();i++){
   JSONObject item=items.optJSONObject(i);if(item==null)continue;
   String id=item.optString("id");if(!uuid(id))continue;
   LinearLayout card=box(surface);card.setBackground(ripple(surface,line,18));
   card.addView(label(item.optString("title"),19,ink,true));
   String role=item.optString("role");
   add(card,label(item.optString("start")+"  至  "+item.optString("end")+"  ·  "+roleName(role),13,muted,false),4);
   if(live&&"owner".equals(role)){
    hasOwned=true;
    controls(card,button("⌯ 分享",false,()->share(item)),button("查看行程 ›",false,()->load(id,true)));
    card.setOnLongClickListener(v->{ownerMenu(item);return true;});
    // Buttons retain the same long-press action as the card itself.
    LinearLayout actions=(LinearLayout)card.getChildAt(card.getChildCount()-1);
    for(int k=0;k<actions.getChildCount();k++)actions.getChildAt(k).setOnLongClickListener(v->{ownerMenu(item);return true;});
   }
   card.setOnClickListener(v->load(id,true));card.setFocusable(true);
   add(p,card,10);
  }
  if(hasOwned)add(p,label("长按自己创建的行程，可删除。",12,muted,false),13);
 }
 private static String roleName(String role){return "owner".equals(role)?"创建者":"editor".equals(role)?"可编辑":"仅查看";}
 private void detail(LinearLayout parent,JSONObject o,boolean live){
  String id=o.optString("id");if(!uuid(id))return;
  boolean owns="owner".equals(o.optString("role")),edit=owns||"editor".equals(o.optString("role"));
  LinearLayout hero=box(light);hero.addView(travelHeading("旅行行程 · "+roleName(o.optString("role")),13,accent));
  add(hero,label(o.optString("title"),25,ink,true),5);
  add(hero,label(o.optString("start")+"  至  "+o.optString("end"),13,muted,false),4);
  if(live&&owns)controls(hero,button("⌯ 分享",false,()->share(o)),button("＋ 添加安排",true,()->event(o,null)));
  else if(live&&edit)add(hero,button("＋ 添加安排",true,()->event(o,null)),12);
  add(parent,hero,7);
  CivilDate first,end;try{first=CivilDate.parse(o.optString("start"));end=CivilDate.parse(o.optString("end"));}catch(Exception e){return;}
  if(day.isEmpty()||day.compareTo(first.toString())<0||day.compareTo(end.toString())>0)day=first.toString();
  HorizontalScrollView days=new HorizontalScrollView(a);days.setHorizontalScrollBarEnabled(false);
  LinearLayout dates=horizontal();days.addView(dates);
  int k=1;
  for(CivilDate dt=first;!dt.isAfter(end)&&k<=90;dt=dt.plusDays(1),k++){
   String value=dt.toString();TextView b=button("第"+k+"天 · "+dt.getMonthValue()+"月"+dt.getDayOfMonth()+"日",false,()->{
    day=value; draw(id,o,"",live);
   });b.setBackground(ripple(day.equals(value)?light:surface,day.equals(value)?accent:line,12));b.setSelected(day.equals(value));b.setTextSize(13);
   LinearLayout.LayoutParams l=new LinearLayout.LayoutParams(-2,-2);l.rightMargin=dp(6);dates.addView(b,l);
   if(day.equals(value))b.post(()->days.scrollTo(Math.max(0,b.getLeft()-dp(5)),0));
  }
  add(parent,days,12);
  JSONArray all=arr(o,"events");List<JSONObject> events=new ArrayList<>();
  for(int n=0;n<all.length();n++){JSONObject e=all.optJSONObject(n);if(e!=null&&day.equals(e.optString("day")))events.add(e);}
  events.sort(Comparator.comparing(e->e.optString("at")));
  if(events.isEmpty()){
   add(parent,label("这一天还没有安排。",15,muted,false),20);return;
  }
  Timeline timeline=new Timeline();
  for(JSONObject e:events){
   LinearLayout row=horizontal();
   TextView time=label(e.optString("at"),17,accent,true);time.setPadding(0,dp(14),0,0);
   row.addView(time,new LinearLayout.LayoutParams(dp(53),-2));
   Rail dot=new Rail();
   row.addView(dot,new LinearLayout.LayoutParams(dp(19),-1));
   LinearLayout content=column();LinearLayout.LayoutParams lp=new LinearLayout.LayoutParams(0,-2,1);lp.leftMargin=dp(7);
   content.setPadding(0,dp(10),0,dp(14));row.addView(content,lp);
   LinearLayout headline=horizontal();headline.setGravity(Gravity.CENTER_VERTICAL);
   TextView title=label(e.optString("place"),18,ink,true);headline.addView(title,new LinearLayout.LayoutParams(0,-2,1));
   if(live&&edit){TextView more=button("⋯",false,()->eventMenu(o,e));more.setContentDescription("安排选项");headline.addView(more,new LinearLayout.LayoutParams(dp(43),dp(42)));}
   content.addView(headline);
   String note=e.optString("note");if(!note.isEmpty())add(content,label(note,14,muted,false),3);
   String map=e.optString("map");String provider=mapProvider(map);
   if(provider!=null)add(content,button("⌖  打开"+provider+"   ↗",false,()->openMap(map)),7);
   // Reserve room below the last circle, even when it has no note/map.
   if(e==events.get(events.size()-1))row.setMinimumHeight(dp(DOT_CENTER_DP)+dp(TIMELINE_TAIL_DP)+dp(7));
   timeline.addRow(row,dot);
  }
  add(parent,timeline,0);
 }
 private static final int DOT_CENTER_DP=23, TIMELINE_TAIL_DP=48;
 static float timelineEndY(float lastDotY,int tailPx){return lastDotY+tailPx;}
 private final class Timeline extends LinearLayout {
  private final Paint connector=new Paint(Paint.ANTI_ALIAS_FLAG);
  private Rail first,last;
  Timeline(){
   super(a);setOrientation(LinearLayout.VERTICAL);
   connector.setColor(accent);connector.setAlpha(175);connector.setStrokeWidth(dp(2));connector.setStrokeCap(Paint.Cap.ROUND);
  }
  void addRow(LinearLayout row,Rail dot){
   if(first==null)first=dot;
   last=dot;
   add(this,row,0);
  }
  private float centerY(Rail dot){
   return ((View)dot.getParent()).getTop()+dot.getTop()+dot.dotY();
  }
  @Override protected void dispatchDraw(Canvas c){
   if(first!=null){
    float x=((View)first.getParent()).getLeft()+first.getLeft()+first.getWidth()/2f;
    // Draw one connector below the row children. Row height (e.g. notes/maps)
    // affects the anchor positions but can never clip or split the connector.
    c.drawLine(x,centerY(first),x,timelineEndY(centerY(last),dp(TIMELINE_TAIL_DP)),connector);
   }
   super.dispatchDraw(c);
  }
 }
 private final class Rail extends View {
  private final Paint brush=new Paint(Paint.ANTI_ALIAS_FLAG);
  Rail(){super(a);}
  float dotY(){return dp(DOT_CENTER_DP);}
  @Override protected void onDraw(Canvas c){
   float x=getWidth()/2f,y=dotY();
   brush.setColor(accent);c.drawCircle(x,y,dp(6),brush);
   brush.setColor(canvas);c.drawCircle(x,y,dp(4),brush);
  }
 }
 static String mapProvider(String value){
  try{if(value==null||value.length()>2048||value.contains("\\"))return null;
   URI u=new URI(value);String h=u.getHost();if(!"https".equalsIgnoreCase(u.getScheme())||h==null||u.getUserInfo()!=null||u.getPort()!=-1)return null;
   h=h.toLowerCase(Locale.ROOT);
   if(host(h,"amap.com")||host(h,"gaode.com"))return "高德地图";
   if(host(h,"map.baidu.com")||host(h,"maps.baidu.com")||host(h,"lbsyun.baidu.com"))return "百度地图";
   if(host(h,"map.qq.com")||host(h,"mapapi.qq.com"))return "腾讯地图";
   if(host(h,"maps.apple.com"))return "Apple 地图";
   if(host(h,"maps.app.goo.gl")||host(h,"maps.google.com")||((h.equals("google.com")||h.equals("www.google.com"))&&(u.getPath().equals("/maps")||u.getPath().startsWith("/maps/"))))return "Google 地图";
  }catch(Exception ignored){}return null;
 }
 private static boolean host(String h,String v){return h.equals(v)||h.endsWith("."+v);}
 private void openMap(String s){
  if(mapProvider(s)==null)return;
  try{Intent intent=new Intent(Intent.ACTION_VIEW,Uri.parse(s));intent.addCategory(Intent.CATEGORY_BROWSABLE);a.startActivity(intent);}
  catch(Exception ex){toast("当前设备没有可以打开这条地图链接的应用。");}
 }
 private interface DialogBody { void draw(LinearLayout body,Dialog dlg); }
 private void modal(String title,DialogBody contents){
  if(!activeAccount())return;
  if(popup!=null)popup.dismiss();
  Dialog d=new Dialog(a);d.requestWindowFeature(Window.FEATURE_NO_TITLE);
  LinearLayout card=box(surface);LinearLayout header=horizontal();header.setGravity(Gravity.CENTER_VERTICAL);
  header.addView(label(title,20,ink,true),new LinearLayout.LayoutParams(0,-2,1));
  TextView quit=button("×",false,d::dismiss);quit.setContentDescription("关闭");header.addView(quit,new LinearLayout.LayoutParams(dp(45),-2));
  card.addView(header);
  ScrollView sc=new ScrollView(a);sc.setVerticalScrollBarEnabled(false);
  LinearLayout body=column();sc.addView(body);card.addView(sc);
  d.setContentView(card);contents.draw(body,d);
  Window w=d.getWindow();if(w!=null){w.setBackgroundDrawableResource(android.R.color.transparent);w.setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE);
   w.addFlags(WindowManager.LayoutParams.FLAG_DIM_BEHIND);card.setFocusableInTouchMode(true);card.requestFocus();}
  popup=d;d.show();
  if(w!=null)w.setLayout(Math.min(a.getResources().getDisplayMetrics().widthPixels-dp(28),dp(530)),-2);
 }
 private void field(LinearLayout p,String name,View control){
  add(p,label(name,13,accent,true),12);add(p,control,5);
 }
 private EditText input(String hint,String value,int max,int type,boolean multi){
  EditText e=new EditText(a);e.setTextColor(ink);e.setHintTextColor(muted);e.setTextSize(15);
  e.setInputType(type|(multi?InputType.TYPE_TEXT_FLAG_MULTI_LINE:0));
  e.setSingleLine(!multi);if(multi){e.setMinLines(2);e.setMaxLines(5);e.setGravity(Gravity.TOP);}
  e.setFilters(new InputFilter[]{new InputFilter.LengthFilter(max)});e.setText(value);e.setHint(hint);
  pad(e,12,11);e.setBackground(shape(canvas,line,12));return e;
 }
 private String val(EditText t){return t.getText().toString().trim();}
 private void fail(TextView errors,String code){errors.setText(error(code));}
 private TextView issue(LinearLayout p){TextView e=label("",13,DANGER,false);add(p,e,7);return e;}
 private TextView pick(String value,Runnable run){
  TextView e=button(value,false,run);
  e.setGravity(Gravity.CENTER_VERTICAL|Gravity.START);e.setBackground(ripple(canvas,line,12));return e;
 }
 private interface DateResult {void accept(CivilDate value);}
 private void calendar(CivilDate selected,CivilDate min,CivilDate max,DateResult accepted){
  Dialog parent=popup;
  if(parent!=null){popup=null;}
  modal("选择日期",(p,d)->{
   CalendarView cal=new CalendarView(a);
   cal.setFirstDayOfWeek(Calendar.MONDAY);
   if(min!=null)cal.setMinDate(localTime(min));
   if(max!=null)cal.setMaxDate(localTime(max.plusDays(1))-1);
   long initial=localTime(selected);
   if(min!=null&&initial<localTime(min))initial=localTime(min);
   if(max!=null&&initial>localTime(max))initial=localTime(max);
   cal.setDate(initial,false,true);add(p,cal,4);
   cal.setOnDateChangeListener((v,y,m,day)->{accepted.accept(CivilDate.of(y,m+1,day));d.dismiss();});
   add(p,button("取消",false,d::dismiss),8);
   d.setOnDismissListener(ignored->{if(popup==d)popup=parent;});
  });
 }
 private static long localTime(CivilDate date){Calendar c=Calendar.getInstance();c.clear();c.set(date.getYear(),date.getMonthValue()-1,date.getDayOfMonth(),0,0,0);return c.getTimeInMillis();}
 private NumberPicker wheel(int max,int value){
  NumberPicker n=new NumberPicker(a);n.setMinValue(0);n.setMaxValue(max);n.setValue(value);
  n.setFormatter(i->String.format(Locale.ROOT,"%02d",i));n.setWrapSelectorWheel(true);n.setDescendantFocusability(NumberPicker.FOCUS_BLOCK_DESCENDANTS);
  if(android.os.Build.VERSION.SDK_INT>=29)n.setTextColor(ink);
  return n;
 }
 private void timePicker(String value,Consumer<String> accepted){
  Dialog parent=popup;popup=null;
  modal("选择时间",(p,d)->{
   int h=9,m=30;
   try{h=Integer.parseInt(value.substring(0,2));m=Integer.parseInt(value.substring(3,5));}catch(Exception ignored){}
   NumberPicker hours=wheel(23,h),mins=wheel(59,m);hours.setContentDescription("小时");mins.setContentDescription("分钟");
   LinearLayout wheels=horizontal();wheels.setGravity(Gravity.CENTER);
   wheels.addView(hours,new LinearLayout.LayoutParams(dp(92),-2));wheels.addView(label(":",24,accent,true));
   wheels.addView(mins,new LinearLayout.LayoutParams(dp(92),-2));add(p,wheels,3);
   controls(p,button("取消",false,d::dismiss),button("确定",true,()->{accepted.accept(String.format(Locale.ROOT,"%02d:%02d",hours.getValue(),mins.getValue()));d.dismiss();}));
   d.setOnDismissListener(ignored->{if(popup==d)popup=parent;});
  });
 }
 private void create(){
  modal("新建旅行行程",(p,d)->{
   EditText title=input("例如：深圳周末两日游","",60,InputType.TYPE_CLASS_TEXT,false);field(p,"行程名称",title);
   CivilDate[] dates={CivilDate.now(),CivilDate.now()};
   TextView[] controls=new TextView[2];
   controls[0]=pick("▦   "+dates[0],()->calendar(dates[0],null,null,v->{dates[0]=v;controls[0].setText("▦   "+v);
    if(dates[1].isBefore(v)||v.daysUntil(dates[1])>89){dates[1]=v;controls[1].setText("▦   "+v);}
   }));
   controls[1]=pick("▦   "+dates[1],()->calendar(dates[1],dates[0],dates[0].plusDays(89),v->{dates[1]=v;controls[1].setText("▦   "+v);}));
   field(p,"开始日期",controls[0]);field(p,"结束日期",controls[1]);TextView errors=issue(p);
   controls(p,button("取消",false,d::dismiss),button("创建行程",true,()->{
    if(val(title).isEmpty()){errors.setText("请输入行程名称。");return;}
    mutate("create",j("title",val(title),"start",dates[0].toString(),"end",dates[1].toString()),
     r->{d.dismiss();load(r.optString("id"),true);},s->fail(errors,s));
   }));
  });
 }
 private void join(){
  modal("输入邀请码",(p,d)->{
   add(p,label("输入好友分享的 6 位数字邀请码。",14,muted,false),6);
   EditText code=input("6 位数字","",6,InputType.TYPE_CLASS_NUMBER,false);field(p,"邀请码",code);
   TextView errors=issue(p);
   controls(p,button("取消",false,d::dismiss),button("加入行程",true,()->{
    if(!val(code).matches("[0-9]{6}")){errors.setText("请输入 6 位数字。");return;}
    mutate("join",j("code",val(code)),r->{d.dismiss();load(r.optString("id"),true);},s->fail(errors,s));
   }));
  });
 }
 private void event(JSONObject trip,JSONObject before){
  modal(before==null?"添加安排":"编辑安排",(p,d)->{
   String[] date={before==null?day:before.optString("day")};String[] at={before==null?"09:30":before.optString("at")};
   TextView[] pickers=new TextView[2];
   pickers[0]=pick("▦   "+date[0],()->calendar(CivilDate.parse(date[0]),CivilDate.parse(trip.optString("start")),CivilDate.parse(trip.optString("end")),v->{date[0]=v.toString();pickers[0].setText("▦   "+v);}));
   pickers[1]=pick("◷   "+at[0],()->timePicker(at[0],v->{at[0]=v;pickers[1].setText("◷   "+v);}));
   field(p,"日期",pickers[0]);field(p,"时间",pickers[1]);
   EditText place=input("例如：深圳湾公园",before==null?"":before.optString("place"),100,InputType.TYPE_CLASS_TEXT,false);
   EditText map=input("从地图应用复制分享链接",before==null?"":before.optString("map"),2048,InputType.TYPE_CLASS_TEXT|InputType.TYPE_TEXT_VARIATION_URI,false);
   EditText note=input("例如：从哪个入口集合",before==null?"":before.optString("note"),500,InputType.TYPE_CLASS_TEXT,true);
   field(p,"目的地名称",place);field(p,"地图分享链接（选填）",map);field(p,"备注（选填）",note);TextView errors=issue(p);
   controls(p,button("取消",false,d::dismiss),button("保存安排",true,()->{
    if(val(place).isEmpty()){errors.setText("请输入目的地名称。");return;}
    if(!val(map).isEmpty()&&mapProvider(val(map))==null){errors.setText("请粘贴支持的地图 HTTPS 分享链接。");return;}
    JSONObject body=j("id",trip.optString("id"),"day",date[0],"at",at[0],"place",val(place),"map",val(map),"note",val(note));
    if(before!=null)try{body.put("event",before.optString("id")).put("rev",before.optInt("rev"));}catch(JSONException e){return;}
    mutate("save",body,r->{d.dismiss();day=date[0];load(trip.optString("id"),false);},s->fail(errors,s));
   }));
  });
 }
 private void eventMenu(JSONObject trip,JSONObject event){
  modal("安排选项",(p,d)->{
   add(p,button("编辑安排",false,()->event(trip,event)),10);
   TextView delete=button("删除这项安排",false,()->confirm("删除安排","删除后这项安排将从行程中移除。","删除安排","delete",
    j("id",trip.optString("id"),"event",event.optString("id"),"rev",event.optInt("rev")),()->load(trip.optString("id"),false)));
   delete.setTextColor(DANGER);add(p,delete,7);
  });
 }
 private void ownerMenu(JSONObject trip){
  modal(trip.optString("title"),(p,d)->{
   add(p,label("行程选项",13,muted,false),6);
   add(p,button("⌯  分享行程",false,()->share(trip)),7);
   TextView delete=button("删除行程",false,()->confirm("删除行程",
     "删除后，所有安排和好友访问权限都会一并移除。此操作不可撤销。","删除行程","remove_trip",j("id",trip.optString("id")),()->load("",true)));
   delete.setTextColor(DANGER);add(p,delete,7);
  });
 }
 private void confirm(String title,String text,String confirm,String op,JSONObject payload,Runnable done){
  modal(title,(p,d)->{
   add(p,label(text,15,muted,false),9);TextView errors=issue(p);
   TextView yes=button(confirm,false,()->mutate(op,payload,r->{d.dismiss();done.run();},s->fail(errors,s)));yes.setTextColor(DANGER);
   controls(p,button("取消",false,d::dismiss),yes);
  });
 }
 private void share(JSONObject trip){
  String id=trip.optString("id");
  modal("分享行程",(p,d)->{
   LinearLayout card=box(light);card.addView(travelHeading(trip.optString("title"),18,ink));add(card,label("查看行程  ›",13,accent,true),4);add(p,card,10);
   TextView errors=issue(p);
   controls(p,button("▣  发送到聊天",true,()->chatTargets(trip)),button("▦  生成邀请码",false,()->
    mutate("code",j("id",id),r->showCode(trip,r.optString("code")),s->fail(errors,s))));
   add(p,button("↗  生成链接",false,()->confirmPublicLink(trip)),8);
   add(p,label("加入后默认仅可查看。你可以单独让某位好友编辑。",13,muted,false),11);
   TextView members=button("管理编辑权限  ›",false,()->memberOptions(trip));add(p,members,8);
  });
 }
 static boolean externalToken(String token){return token!=null&&token.matches("[A-Za-z0-9_-]{32}");}
 private void confirmPublicLink(JSONObject trip){
  modal("生成公开链接",(p,d)->{
   add(p,label("任何拿到链接的人都可以查看行程，无需登录，但不能编辑。链接 7 天内有效；重新生成会使旧链接失效。",14,muted,false),8);
   TextView errors=issue(p);
   controls(p,button("返回",false,()->share(trip)),button("生成链接",true,()->mutate("link_create",
    j("id",trip.optString("id")),r->showLink(trip,r),s->fail(errors,s))));
  });
 }
 private void showLink(JSONObject trip,JSONObject response){
  String token=response.optString("token");if(!externalToken(token)){toast("没有收到有效的分享链接。");return;}
  String link="https://duyuetong.com/travel.html#share="+token;
  modal("公开分享链接",(p,d)->{
   TextView value=label(link,14,accent,false);pad(value,10,12);value.setTextIsSelectable(true);value.setBackground(shape(light,0,12));add(p,value,7);
   add(p,label("7 天内有效 · 持有链接的人均可查看",13,muted,false),8);
   controls(p,button("返回",false,()->share(trip)),button("复制链接",true,()->{
    ClipboardManager clipboard=(ClipboardManager)a.getSystemService(Context.CLIPBOARD_SERVICE);
    if(clipboard!=null){clipboard.setPrimaryClip(ClipData.newPlainText("旅行行程分享链接",link));toast("已复制链接");}
   }));
  });
 }
 private void showCode(JSONObject trip,String code){
  if(!code.matches("[0-9]{6}"))return;
  modal("旅行邀请码",(p,d)->{
   TextView num=label(code,30,accent,true);num.setLetterSpacing(.2f);num.setGravity(Gravity.CENTER);pad(num,10,11);num.setBackground(shape(light,0,14));add(p,num,8);
   add(p,label("24 小时内有效。生成新码后，旧码将失效。",13,muted,false),8);
   controls(p,button("返回",false,()->share(trip)),button("复制邀请码",true,()->{
    ClipboardManager clip=(ClipboardManager)a.getSystemService(Context.CLIPBOARD_SERVICE);if(clip!=null)clip.setPrimaryClip(ClipData.newPlainText("旅行邀请码",code));toast("邀请码已复制");
   }));
  });
 }
 private void memberOptions(JSONObject trip){
  modal("编辑权限",(p,d)->{
   TextView notice=label("正在读取好友权限…",14,muted,false);add(p,notice,8);
   String id=trip.optString("id");int g=generation;
   WORK.execute(()->{
    JSONObject data=null;String st;try{data=call("get",j("id",id));st=status(data);}catch(Exception e){st=status(e);}
    JSONObject found=data;String result=st;
    a.runOnUiThread(()->{
     if(!shown(g)||popup!=d||!d.isShowing())return;
     if(!"ok".equals(result)){notice.setText(error(result));return;}
     JSONObject members=found.optJSONObject("members");
     if(members==null||members.length()==0){notice.setText("还没有好友加入这个行程。");return;}
     notice.setText("好友的权限可以单独调整。");Iterator<String> it=members.keys();
     while(it.hasNext()){
      String handle=it.next();if(!HANDLE.matcher(handle).matches())continue;
      boolean editor="editor".equals(members.optString(handle));
      add(p,button("@"+handle+" · "+(editor?"可编辑":"仅查看")+"  ›",false,()->setRole(trip,handle,editor)),7);
     }
    });
   });
   add(p,button("返回分享",false,()->share(trip)),10);
  });
 }
 private void setRole(JSONObject trip,String user,boolean wasEditor){
  modal("修改好友权限",(p,d)->{
   add(p,label("@"+user+" 当前"+(wasEditor?"可编辑":"仅查看"),15,muted,false),8);
   TextView errors=issue(p);
   controls(p,button("返回",false,()->memberOptions(trip)),button(wasEditor?"改为仅查看":"允许编辑",true,()->
    mutate("role",j("id",trip.optString("id"),"recipient",user,"role",wasEditor?"viewer":"editor"),
     r->{toast("权限已更新");memberOptions(trip);},s->fail(errors,s))));
  });
 }
 private void chatTargets(JSONObject trip){
  modal("发送到聊天",(p,d)->{
   TextView notice=label("正在读取可发送的聊天…",14,muted,false);add(p,notice,7);
   LinearLayout targets=column();add(p,targets,8);
   add(p,button("返回分享",false,()->share(trip)),8);
   appendChatTargets(trip,d,notice,targets,"");
  });
 }
 private void appendChatTargets(JSONObject trip,Dialog d,TextView notice,LinearLayout targets,String query){
  int g=generation;notice.setText("正在读取可发送的聊天…");
  WORK.execute(()->{
   JSONObject result=null;String failure="";
   try{if(activeAccount())result=a.api.get("/api/direct-messages?list=1"+query);}catch(Exception e){failure=error(status(e));}
   JSONObject data=result;String message=failure;
   a.runOnUiThread(()->{
    if(!shown(g)||popup!=d||!d.isShowing())return;
    if(data==null){notice.setText(message.isEmpty()?"未能读取聊天。":message);return;}
    JSONArray chats=arr(data,"items");
     for(int i=0;i<chats.length();i++){
     JSONObject chat=chats.optJSONObject(i);if(chat==null)continue;
     String id=chat.optString("id"),recipient=chat.optString("username");
     if(!chat.optBoolean("can_send")||!"accepted".equals(chat.optString("status"))||!uuid(id)||!HANDLE.matcher(recipient).matches())continue;
     String name=chat.optString("nickname",recipient);
     add(targets,button(name+"  @"+recipient+"  ›",false,()->sendConfirm(trip,id,recipient,name)),7);
    }
    notice.setText(targets.getChildCount()==0?"还没有可发送的聊天。":"选择一个已建立的聊天。");
    if(data.optBoolean("has_more")&&chats.length()>0){
     JSONObject last=chats.optJSONObject(chats.length()-1);
     if(last!=null){String prior=last.optString("id"),before=last.optString("updated_at");
      if(uuid(prior)&&!before.isEmpty()) {
       TextView[] more=new TextView[1];more[0]=button("加载更多聊天",false,()->{
        targets.removeView(more[0]);appendChatTargets(trip,d,notice,targets,"&before="+Uri.encode(before)+"&prior="+Uri.encode(prior));
       });add(targets,more[0],8);
      }
     }
    }
   });
  });
 }
 private void sendConfirm(JSONObject trip,String thread,String recipient,String name){
  // Keep one UUID across manual retry from this sheet, covering ambiguous timeouts.
  String msg=UUID.randomUUID().toString();
  modal("发送行程",(p,d)->{
   add(p,label("发送「"+trip.optString("title")+"」到 "+name+" 的聊天？对方可以查看此行程。",15,ink,false),8);
   TextView errors=issue(p);
   controls(p,button("取消",false,()->chatTargets(trip)),button("发送",true,()->mutate("share",
    j("id",trip.optString("id"),"thread",thread,"recipient",recipient,"message",msg),
    r->{toast("行程已发送到聊天");share(trip);},s->fail(errors,s))));
  });
 }
}
