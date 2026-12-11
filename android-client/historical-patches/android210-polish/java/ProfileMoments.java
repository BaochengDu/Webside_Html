package com.dubaocheng.toolkit;

import android.app.AlertDialog;
import android.content.res.Configuration;
import android.graphics.drawable.GradientDrawable;
import android.net.Uri;
import android.text.TextUtils;
import android.view.Gravity;
import android.view.View;
import android.widget.*;
import org.json.JSONArray;
import org.json.JSONObject;
import java.util.HashSet;
import java.util.Locale;
import java.util.Objects;

/** Native profiles and account-scoped local previews for your own Moments. */
final class ProfileMoments {
 private static final int FILL=0xfffffdff, BORDER=0xffe2d6ee, TEXT=0xff241935, MUTED=0xff655777, PURPLE=0xff5330b8, AMBER=0xffffec97, BASE=0xfff7f2fc;
 private ProfileMoments(){}
 private static final long REFRESH_AFTER = 60_000L;
 private static final int CACHE_LIMIT = 196608;
 private static android.content.SharedPreferences ownCache(Scope scope) {
   return scope.a.getSharedPreferences("bowen.personal_moments_v1",android.content.Context.MODE_PRIVATE);
 }
 private static boolean stale(JSONObject entry,long now) {
   long at=entry==null?0:entry.optLong("at",0);
   return at<=0||now<at||now-at>=REFRESH_AFTER;
 }
 private static JSONObject cached(Scope scope,String part) {
   if(!handle(scope.viewer)||!scope.valid())return null;
   try {
     String raw=ownCache(scope).getString(scope.viewer+":"+part,"");
     return raw.isEmpty()||raw.length()>CACHE_LIMIT?null:new JSONObject(raw);
   } catch (Exception e) {return null;}
 }
 private static void save(Scope scope,String part,JSONArray rows,boolean more) {
   if(!handle(scope.viewer)||!scope.valid()||rows==null)return;
   try {
     JSONObject root=new JSONObject().put("at",System.currentTimeMillis()).put("items",rows).put("has_more",more);
     String value=root.toString();
     if(value.length()<=CACHE_LIMIT)ownCache(scope).edit().putString(scope.viewer+":"+part,value).apply();
   } catch (Exception ignored) { }
 }
 private static JSONArray cachedRows(JSONObject entry){return entry==null?null:entry.optJSONArray("items");}
 private static JSONObject first(JSONArray rows){return rows==null?null:rows.optJSONObject(0);}
 static void showReplies(MainActivity a,View detail,Moments feed) {
   a.v205Detail(detail,feed::open);
 }
 private static int tone(MainActivity a,int light){
   if((a.getResources().getConfiguration().uiMode&Configuration.UI_MODE_NIGHT_MASK)!=Configuration.UI_MODE_NIGHT_YES)return light;
   if(light==FILL)return 0xff292337;if(light==BORDER)return 0xff484059;if(light==TEXT)return 0xfff9f1ff;
   if(light==MUTED)return 0xffc8b9d5;if(light==PURPLE)return 0xffcfbbff;if(light==AMBER)return 0xff5a4b32;return 0xff221c2e;
 }
 private static String end(String value){return value==null?"":value.trim();}
 private static boolean handle(String name){return name!=null&&name.matches("[a-z0-9_]{3,32}");}
 private static boolean photoId(String value){return value.matches("(?i)^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$");}
 private static String url(String user,int size,String before,String prior){
   return "/api/friend-media?mode=person&user="+Uri.encode(user)+"&limit="+size+
       (before.isEmpty()?"":"&before="+Uri.encode(before)+"&prior="+Uri.encode(prior));
 }
 private static TextView text(MainActivity a,String value,int sz,int color,boolean strong){
   return a.label(value,sz,tone(a,color),strong);
 }
 private static GradientDrawable surface(MainActivity a){return a.card(tone(a,FILL),15,tone(a,BORDER));}
 private static void pad(MainActivity a,View v,int edge){int size=a.dp(edge);v.setPadding(size,size,size,size);}
 private static LinearLayout.LayoutParams fill(){return new LinearLayout.LayoutParams(-1,-2);}
 private static ImageView image(MainActivity a,int edge){
   ImageView result=new ImageView(a);result.setScaleType(ImageView.ScaleType.CENTER_CROP);
   result.setBackground(a.card(tone(a,AMBER),10,0));result.setClipToOutline(true);
   result.setMinimumHeight(a.dp(edge));return result;
 }
 private static final class Scope{
   final MainActivity a;final String viewer;final long generation;
   Scope(MainActivity owner){a=owner;viewer=a.api.username();generation=a.api.subtitleCloudSession();}
   boolean valid(){return !a.isFinishing()&&!a.isDestroyed()&&a.loggedIn()&&Objects.equals(viewer,a.api.username())&&generation==a.api.subtitleCloudSession();}
 }
 static void fillMe(MainActivity a,LinearLayout panel) {
   Scope scope=new Scope(a);String who=scope.viewer;if(!handle(who))return;
   JSONObject cache=a.v205CachedProfile();String nick=display(cache,who);
   LinearLayout hero=a.row();pad(a,hero,12);
   boolean dark=tone(a,FILL)!=FILL;
   GradientDrawable banner=new GradientDrawable(GradientDrawable.Orientation.LEFT_RIGHT,
      dark?new int[]{0xff44394c,0xff312844}:new int[]{0xfffff5cf,0xffefe3ff});
   banner.setCornerRadius(a.dp(15));hero.setBackground(banner);
   ImageView portrait=image(a,60);portrait.setContentDescription(nick+"的头像");
   hero.addView(portrait,new LinearLayout.LayoutParams(a.dp(60),a.dp(60)));a.api.avatar(portrait,who);
   LinearLayout copy=a.column();LinearLayout.LayoutParams left=new LinearLayout.LayoutParams(0,-2,1);
   left.leftMargin=a.dp(10);left.rightMargin=a.dp(6);hero.addView(copy,left);
   TextView title=text(a,nick,21,TEXT,true);title.setMaxLines(2);title.setEllipsize(TextUtils.TruncateAt.END);copy.addView(title,fill());
   TextView id=text(a,"@"+who,13,PURPLE,true);id.setMaxLines(1);id.setEllipsize(TextUtils.TruncateAt.END);copy.addView(id,fill());
   TextView edit=a.button("修改信息",tone(a,FILL),()->{
     if(!scope.valid())return;
     new AlertDialog.Builder(a).setTitle("修改信息").setItems(new CharSequence[]{"修改头像","修改昵称"},(d,n)->{
       if(!scope.valid())return;
       if(n==0)a.v205ProfileAvatar();else a.v205ProfileNickname(title.getText().toString());
     }).setNegativeButton("取消",null).show();
   });
   edit.setTextSize(13);edit.setMinWidth(0);edit.setPadding(a.dp(8),a.dp(6),a.dp(8),a.dp(6));
   TextView wallet=a.button("钱包",tone(a,AMBER),()->{if(scope.valid())AccountNext.wallet(a);});
   wallet.setTextSize(13);wallet.setMinWidth(a.dp(48));wallet.setMinHeight(a.dp(44));
   wallet.setSingleLine();wallet.setPadding(a.dp(7),0,a.dp(7),0);
   LinearLayout.LayoutParams walletPos=new LinearLayout.LayoutParams(-2,-2);walletPos.rightMargin=a.dp(6);
   hero.addView(wallet,walletPos);
   edit.setSingleLine();edit.setMinHeight(a.dp(44));
   hero.addView(edit,new LinearLayout.LayoutParams(-2,-2));a.add(panel,hero,0);
   LinearLayout counts=a.row();counts.setBackground(surface(a));
   TextView following=tile(a,counts,"关注"), followers=tile(a,counts,"粉丝"), moments=tile(a,counts,"动态"), likes=tile(a,counts,"获赞");
   a.add(panel,counts,10);
   a.api.get("/api/social-profile?user="+Uri.encode(who),(result,error)->{
     if(error!=null||result==null||!scope.valid())return;
     title.setText(display(result,nick));
     count(moments,result,"posts");count(likes,result,"likes");
   });
   a.api.get("/api/social-profile?network=1&user="+Uri.encode(who),(result,error)->{
     if(error!=null||result==null||!scope.valid())return;
     count(following,result,"following_count");count(followers,result,"follower_count");
   });
   attachPreview(a,panel,who,nick,true);
   a.add(panel,a.v205ProfileSettingsRow(),10);
 }
 private static String display(JSONObject info,String fallback){
   String value=info==null?"":end(info.optString("nickname"));return value.isEmpty()?fallback:value;
 }
 private static TextView tile(MainActivity a,LinearLayout counts,String name){
   LinearLayout box=a.column();box.setGravity(Gravity.CENTER);pad(a,box,8);
   TextView out=text(a,"—",18,TEXT,true);out.setGravity(Gravity.CENTER);box.addView(out,fill());
   TextView label=text(a,name,12,MUTED,false);label.setGravity(Gravity.CENTER);box.addView(label,fill());
   counts.addView(box,new LinearLayout.LayoutParams(0,-2,1));return out;
 }
 private static void count(TextView out,JSONObject value,String key){
   if(value.has(key)&&!value.isNull(key))out.setText(Long.toString(Math.max(0,value.optLong(key))));
 }
 static void attachPreview(MainActivity a,LinearLayout panel,String who,String nick,boolean own){
   if(!handle(who))return;
   Scope scope=new Scope(a);LinearLayout slot=a.column();slot.setVisibility(View.GONE);panel.addView(slot,fill());
   JSONObject local=own?cached(scope,"preview"):null;
   JSONArray saved=cachedRows(local);JSONObject previous=first(saved);
   if(own)preview(scope,slot,who,nick,true,previous,saved==null?"正在加载…":"还没有动态");
   if(own&&saved!=null&&!stale(local,System.currentTimeMillis()))return;
   a.api.get(url(who,1,"",""),(result,error)->{
     if(!scope.valid()||slot.getParent()!=panel)return;
     JSONArray rows=result==null?null:result.optJSONArray("items");
     if(error!=null||rows==null){
       if(own&&saved==null)preview(scope,slot,who,nick,true,null,"暂时无法读取，点开重试");
       return;
     }
     JSONObject post=first(rows);
     if(own)save(scope,"preview",rows,false);
     if(post==null&&!own)return;
     if(saved==null||!Objects.equals(previous==null?null:previous.toString(),post==null?null:post.toString()))
       preview(scope,slot,who,nick,own,post,post!=null?"":"还没有动态");
   });
 }
 private static String summary(JSONObject post){
   if(post==null)return "";
   String value=end(post.optString("body"));
   return value.isEmpty()?"照片动态":value;
 }
 private static String status(JSONObject post){
   switch(post.optString("status")){
    case "pending":return "待审核";
    case "hidden":return "已隐藏";
    case "rejected":return "未通过审核";
    default:return "";
   }
 }
 private static String date(JSONObject post){
   String stamp=post.optString("created_at");return stamp.length()>=16?stamp.substring(0,16).replace('T',' '):"";
 }
 private static void preview(Scope scope,LinearLayout slot,String who,String nick,boolean own,JSONObject post,String placeholder){
   MainActivity a=scope.a;slot.removeAllViews();slot.setVisibility(View.VISIBLE);
   LinearLayout tile=a.row();tile.setBackground(surface(a));pad(a,tile,12);
   LinearLayout copy=a.column();tile.addView(copy,new LinearLayout.LayoutParams(0,-2,1));
   String title=own?"我的朋友圈":"TA的朋友圈";
   copy.addView(text(a,title,15,TEXT,true),fill());
   TextView snippet=text(a,post==null?placeholder:summary(post),13,MUTED,false);
   snippet.setMaxLines(2);snippet.setEllipsize(TextUtils.TruncateAt.END);copy.addView(snippet,fill());
   if(post!=null){
     String badge=own?status(post):"";
     copy.addView(text(a,date(post)+(badge.isEmpty()?"":" · "+badge),11,MUTED,false),fill());
     JSONArray all=post.optJSONArray("photos");JSONObject first=all==null?null:all.optJSONObject(0);String id=first==null?"":first.optString("id");
     if(photoId(id)){ImageView pic=image(a,44);pic.setContentDescription("最近动态照片");
       LinearLayout.LayoutParams p=new LinearLayout.LayoutParams(a.dp(44),a.dp(44));p.leftMargin=a.dp(8);tile.addView(pic,p);a.api.photo(pic,id);}
   }
   TextView chevron=text(a,"›",23,PURPLE,true);chevron.setPadding(a.dp(8),0,0,0);tile.addView(chevron);
   tile.setFocusable(true);tile.setOnClickListener(v->{if(scope.valid())new Timeline(scope,who,nick,own).open();});
   LinearLayout.LayoutParams space=fill();space.topMargin=a.dp(10);slot.addView(tile,space);
 }
 private static final class Timeline {
   final Scope scope;final MainActivity a;final String who,nick;final boolean own;
   final HashSet<String> ids=new HashSet<>();
   LinearLayout rows;ScrollView scroll;View wrapper;TextView note, older;
   String before="",prior="";boolean more, busy, loaded;int sequence;
   Timeline(Scope session,String subject,String name,boolean mine){scope=session;a=scope.a;who=subject;nick=name;own=mine;}
   void open(){
     LinearLayout page=a.column();page.setBackgroundColor(tone(a,BASE));
     page.addView(a.titled(own?"我的朋友圈":nick+"的朋友圈",null,null));
     LinearLayout list=a.scrollContent(page);
     TextView refresh=a.button("刷新",tone(a,FILL),()->load(false));list.addView(refresh,fill());
     rows=a.column();list.addView(rows,fill());note=text(a,"",13,MUTED,false);pad(a,note,7);list.addView(note,fill());
     older=a.button("查看更多",tone(a,FILL),()->load(true));older.setVisibility(View.GONE);list.addView(older,fill());
     wrapper=MomentsPullRefresh.wrap(page,list,refresh);
     if(list.getParent() instanceof ScrollView){
       scroll=(ScrollView)list.getParent();scroll.setFillViewport(true);
       scroll.setOnScrollChangeListener((v,x,y,ox,oy)->{
         if(y>oy&&more&&!busy&&list.getBottom()-y-scroll.getHeight()<a.dp(160))load(true);
       });
     }
     a.v205Detail(wrapper,()->{++sequence;if(own||!scope.valid())a.closeDetail();else a.openPerson(who);});
     JSONObject local=own?cached(scope,"history"):null;
     JSONArray saved=cachedRows(local);
     if(saved!=null)paint(saved,local.optBoolean("has_more"),false);
     else if(own) {
       JSONArray previewRows=cachedRows(cached(scope,"preview"));
       if(previewRows!=null)paint(previewRows,false,false);
     }
     if(saved==null||stale(local,System.currentTimeMillis()))wrapper.post(()->load(false));
   }
   void load(boolean next){
     if(!scope.valid()||!wrapper.isAttachedToWindow()||busy||(next&&(!more||before.isEmpty())))return;
     busy=true;older.setEnabled(false);if(!loaded)note.setText("正在加载…");int key=++sequence;
     a.api.get(url(who,12,next?before:"",next?prior:""),(out,error)->{
       if(key!=sequence||!scope.valid()||!wrapper.isAttachedToWindow())return;
       busy=false;older.setEnabled(true);
       JSONArray data=out==null?null:out.optJSONArray("items");
       if(error!=null||data==null){
         note.setText("暂时无法读取动态，下拉刷新重试。");note.setVisibility(View.VISIBLE);return;
       }
       if(own&&!next){
         save(scope,"history",data,out.optBoolean("has_more"));
         JSONArray latest=new JSONArray();if(data.optJSONObject(0)!=null)latest.put(data.optJSONObject(0));
         save(scope,"preview",latest,false);
       }
       paint(data,out.optBoolean("has_more"),next);
     });
   }
   void paint(JSONArray data,boolean hasMore,boolean next){
     if(!next){ids.clear();rows.removeAllViews();before="";prior="";}
     loaded=true;more=hasMore&&data.length()>0;
     for(int i=0;i<data.length();i++){
       JSONObject item=data.optJSONObject(i);if(item==null)continue;
       String uid=item.optString("id"),stamp=item.optString("created_at");
       if(!photoId(uid)||stamp.isEmpty())continue;
       before=stamp;prior=uid;
       if(ids.add(uid))a.add(rows,post(item),8);
     }
     if(before.isEmpty())more=false;
     older.setVisibility(more?View.VISIBLE:View.GONE);note.setText(ids.isEmpty()?"还没有动态。":"");note.setVisibility(ids.isEmpty()?View.VISIBLE:View.GONE);
   }
   View post(JSONObject post){
     LinearLayout card=a.column();pad(a,card,13);card.setBackground(surface(a));
     LinearLayout line=a.row();ImageView portrait=image(a,35);portrait.setContentDescription(nick+"的头像");
     line.addView(portrait,new LinearLayout.LayoutParams(a.dp(35),a.dp(35)));a.api.avatar(portrait,who);
     LinearLayout labels=a.column();labels.setPadding(a.dp(8),0,0,0);line.addView(labels,new LinearLayout.LayoutParams(-1,-2));
     labels.addView(text(a,display(post,nick)+"  @"+who,14,PURPLE,true),fill());
     String when=date(post),state=own?status(post):"";labels.addView(text(a,when+(state.isEmpty()?"":" · "+state),11,MUTED,false),fill());card.addView(line,fill());
     String body=end(post.optString("body"));if(!body.isEmpty())a.add(card,text(a,body,16,TEXT,false),7);
     JSONArray pics=post.optJSONArray("photos");if(pics!=null&&pics.length()>0){
       LinearLayout tiles=a.row();
       for(int i=0;i<Math.min(3,pics.length());i++){
         JSONObject x=pics.optJSONObject(i);String id=x==null?"":x.optString("id");if(!photoId(id))continue;
         ImageView photo=image(a,94);photo.setContentDescription("查看朋友圈照片 "+(i+1));a.api.photo(photo,id);
         LinearLayout.LayoutParams pos=new LinearLayout.LayoutParams(0,a.dp(94),1);pos.rightMargin=a.dp(4);
         tiles.addView(photo,pos);photo.setOnClickListener(v->{
           if(!scope.valid())return;
           ImageView large=new ImageView(a);large.setAdjustViewBounds(true);large.setMinimumHeight(a.dp(200));a.api.photo(large,id,false);
           new AlertDialog.Builder(a).setView(large).setPositiveButton("关闭",null).show();
         });
       }
       if(tiles.getChildCount()>0)a.add(card,tiles,8);
     }
     TextView stats=text(a,(post.optBoolean("liked")?"♥ ":"♡ ")+post.optInt("likes")+"  ·  回复 "+post.optInt("replies"),12,MUTED,false);
     a.add(card,stats,8);return card;
   }
 }
}
