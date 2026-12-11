package com.dubaocheng.toolkit;
import android.app.AlertDialog;
import android.content.ClipData;
import android.content.Intent;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.ImageDecoder;
import android.net.Uri;
import android.os.Build;
import android.provider.MediaStore;
import android.view.Gravity;
import android.view.View;
import android.widget.*;
import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.net.URLEncoder;
import java.util.ArrayList;
import java.util.UUID;
import org.json.JSONArray;
import org.json.JSONObject;

final class Moments {
    private static final int PICK=623;
    private final MainActivity a;
    private LinearLayout page,list;
    private EditText draft;
    private String text="";
    private final ArrayList<String> photos=new ArrayList<>();
    private int serial,photoSerial;
    Moments(MainActivity a){this.a=a;}
    void open(){
        page=a.column();page.addView(a.titled("朋友圈","发表",()->compose(null)));
        list=a.scrollContent(page);a.showDetail(page);feed(null);
    }
    private void feed(JSONObject thread){
        int request=++serial;
        list.removeAllViews();a.add(list,a.label("正在加载…",14,MainActivity.MUTED,false),0);
        a.api.get("/api/friends"+(thread==null?"":"?parent="+thread.optString("id")),(out,error)->{
            if(request!=serial||!page.isAttachedToWindow()||!a.loggedIn())return;
            list.removeAllViews();
            if(error!=null){a.add(list,a.label(error,14,MainActivity.MUTED,false),0);a.add(list,a.button("重试",MainActivity.YELLOW,()->feed(thread)),10);return;}
            JSONArray items=out.optJSONArray("items");
            if(thread!=null){a.add(list,card(thread,null,false),0);a.add(list,a.button("写回复",MainActivity.YELLOW,()->compose(thread)),7);}
            if(items==null||items.length()==0){a.add(list,a.label(thread==null?"还没有动态。":"还没有回复。",14,MainActivity.MUTED,false),12);return;}
            for(int i=0;i<items.length();i++){
                JSONObject item=items.optJSONObject(i);if(item!=null)a.add(list,card(item,thread,thread==null),8);
            }
        });
    }
    private View card(JSONObject post,JSONObject thread,boolean canOpen){
        LinearLayout card=a.column();card.setPadding(a.dp(13),a.dp(12),a.dp(13),a.dp(10));card.setBackground(a.card(MainActivity.WHITE,15,MainActivity.LINE));
        LinearLayout identity=a.row();String person=post.optString("username"),nick=post.optString("nickname",person);
        ImageView avatar=new ImageView(a);avatar.setBackground(a.card(MainActivity.YELLOW,10,0));avatar.setScaleType(ImageView.ScaleType.CENTER_CROP);avatar.setClipToOutline(true);
        identity.addView(avatar,new LinearLayout.LayoutParams(a.dp(36),a.dp(36)));
        if(!person.isEmpty())a.api.avatar(avatar,person);
        LinearLayout who=a.column();who.setPadding(a.dp(8),0,0,0);
        who.addView(a.label(nick+"  @"+person,14,MainActivity.PURPLE,true));
        String when=post.optString("created_at").replace('T',' ');if(when.length()>=16)when=when.substring(0,16);
        who.addView(a.label(when,11,MainActivity.MUTED,false));identity.addView(who);
        identity.setFocusable(true);identity.setOnClickListener(v->{if(!person.isEmpty())a.openPerson(person);});
        card.addView(identity);String body=post.optString("body");if(!body.isEmpty())a.add(card,a.label(body,16,MainActivity.INK,false),7);
        JSONArray images=post.optJSONArray("photos");
        if(images!=null&&images.length()>0){
            LinearLayout strip=a.row();for(int i=0;i<Math.min(3,images.length());i++){
                JSONObject p=images.optJSONObject(i);if(p==null)continue;
                String id=p.optString("id");ImageView photo=new ImageView(a);photo.setScaleType(ImageView.ScaleType.CENTER_CROP);
                photo.setContentDescription("朋友圈照片 "+(i+1));photo.setBackground(a.card(MainActivity.BG,9,0));photo.setClipToOutline(true);
                a.api.photo(photo,id);
                LinearLayout.LayoutParams size=new LinearLayout.LayoutParams(0,a.dp(94),1);size.rightMargin=a.dp(4);strip.addView(photo,size);
                photo.setOnClickListener(v->{ImageView full=new ImageView(a);full.setAdjustViewBounds(true);full.setMinimumHeight(a.dp(200));a.api.photo(full,id,false);
                    new AlertDialog.Builder(a).setView(full).setPositiveButton("关闭",null).show();});
            }
            a.add(card,strip,8);
        }
        LinearLayout actions=a.row();boolean liked=post.optBoolean("liked");
        String like=(liked?"♥":"♡")+"  "+post.optInt("likes");TextView action=a.button(like,0xfff5edff,()->{
            a.api.post("/api/friends",MainActivity.json("action","like","id",post.optString("id"),"on",!liked),(out,error)->{if(error!=null)a.toast(error);else feed(thread);});
        });actions.addView(action,new LinearLayout.LayoutParams(0,-2,1));
        if(canOpen){
            TextView replies=a.button("回复  "+post.optInt("replies"),0xfffff3c3,()->openThread(post));
            LinearLayout.LayoutParams b=new LinearLayout.LayoutParams(0,-2,1);b.leftMargin=a.dp(7);actions.addView(replies,b);
        }
        a.add(card,actions,8);return card;
    }
    private void openThread(JSONObject post){
        page=a.column();page.addView(a.titled("动态与回复","回复",()->compose(post)));list=a.scrollContent(page);a.showDetail(page);feed(post);
    }
    private void compose(JSONObject reply){
        if(!a.loggedIn())return;
        final LinearLayout controls=a.column();controls.setPadding(a.dp(17),0,a.dp(17),a.dp(2));
        EditText entry=new EditText(a);entry.setGravity(Gravity.TOP);entry.setMinLines(3);entry.setHint(reply==null?"分享点什么？":"写一条回复");entry.setFilters(new android.text.InputFilter[]{new android.text.InputFilter.LengthFilter(1000)});
        entry.setText(reply==null?text:"");controls.addView(entry);
        TextView photoButton=null;
        if(reply==null){
            draft=entry;
            photoButton=a.button(photos.isEmpty()?"选择照片":"已选 "+photos.size()+" 张，重新选择",0xfff2e5ff,()->pick(entry));a.add(controls,photoButton,6);
            if(!photos.isEmpty())a.add(controls,a.button("移除照片",MainActivity.WHITE,()->{photos.clear();toastReopen();}),5);
        }
        TextView note=a.label("",13,MainActivity.MUTED,false);a.add(controls,note,7);
        AlertDialog d=new AlertDialog.Builder(a).setTitle(reply==null?"发表动态":"回复动态").setView(controls).setNegativeButton("取消",(x,y)->{if(reply==null){text="";photos.clear();}}).setPositiveButton("发送",null).create();
        d.show();
        if(photoButton!=null){TextView b=photoButton;b.setOnClickListener(v->{text=entry.getText().toString();draft=null;d.dismiss();pick(entry);});}
        d.getButton(AlertDialog.BUTTON_POSITIVE).setOnClickListener(v->{
            String body=entry.getText().toString().trim();boolean withPhotos=reply==null&&!photos.isEmpty();
            if(body.isEmpty()&&!withPhotos){note.setText("请填内容或选照片");return;}
            if(!a.loggedIn()){note.setText("请重新登录");return;}
            d.getButton(AlertDialog.BUTTON_POSITIVE).setEnabled(false);
            JSONObject args=MainActivity.json("action","post","id",UUID.randomUUID().toString(),"body",body);
            try{
                if(withPhotos)args.put("photos",new JSONArray(photos));
                else if(reply!=null)args.put("parent",reply.optString("id"));
            }catch(Exception e){throw new IllegalStateException(e);}
            a.api.post(withPhotos?"/api/friend-media":"/api/friends",args,(result,error)->{
                if(!d.isShowing())return;
                if(error!=null){note.setText(error);d.getButton(AlertDialog.BUTTON_POSITIVE).setEnabled(true);return;}
                if("pending".equals(result.optString("status")))a.toast("已提交照片，审核后会公开");
                if(reply==null){text="";photos.clear();}
                d.dismiss();feed(reply);
            });
        });
    }
    private void toastReopen(){a.toast("照片已移除");}
    private void pick(EditText entry){
        try{
            if(Build.VERSION.SDK_INT>=33){
                Intent system=new Intent(MediaStore.ACTION_PICK_IMAGES).setType("image/*");system.putExtra(MediaStore.EXTRA_PICK_IMAGES_MAX,3);a.startActivityForResult(system,PICK);return;
            }
        }catch(RuntimeException ignored){}
        try{Intent fallback=new Intent(Intent.ACTION_GET_CONTENT).addCategory(Intent.CATEGORY_OPENABLE).setType("image/*");fallback.putExtra(Intent.EXTRA_ALLOW_MULTIPLE,true);a.startActivityForResult(fallback,PICK);}
        catch(RuntimeException ignored){a.toast("无法打开照片选择器");compose(null);}
    }
    boolean result(int request,int code,Intent data){
        if(request!=PICK)return false;
        if(code!=android.app.Activity.RESULT_OK||data==null){if(page.isAttachedToWindow()&&a.loggedIn())compose(null);return true;}
        ArrayList<Uri> pick=new ArrayList<>();ClipData clip=data.getClipData();
        if(clip!=null)for(int i=0;i<Math.min(3,clip.getItemCount());i++)pick.add(clip.getItemAt(i).getUri());
        else if(data.getData()!=null)pick.add(data.getData());
        int id=++photoSerial;String owner=a.api.username();
        new Thread(()->{
            ArrayList<String> processed=new ArrayList<>();
            for(Uri u:pick)try{String jpeg=encode(u);if(jpeg!=null)processed.add(jpeg);}catch(Exception|OutOfMemoryError ignored){}
            a.runOnUiThread(()->{
                if(id!=photoSerial||a.isDestroyed()||!page.isAttachedToWindow()||!owner.equals(a.api.username()))return;
                if(processed.isEmpty())a.toast("无法读取选中的照片");else{photos.clear();photos.addAll(processed);}
                compose(null);
            });
        },"bowen-photo-encode").start();return true;
    }
    private String encode(Uri u)throws Exception{
        if(u==null||!"content".equals(u.getScheme()))return null;
        Bitmap b;
        if(Build.VERSION.SDK_INT>=28)b=ImageDecoder.decodeBitmap(ImageDecoder.createSource(a.getContentResolver(),u),(decoder,info,source)->{
            int w=info.getSize().getWidth(),h=info.getSize().getHeight(),max=Math.max(w,h);
            if(max>1500)decoder.setTargetSize(Math.max(1,(int)((long)w*1500/max)),Math.max(1,(int)((long)h*1500/max)));
            decoder.setAllocator(ImageDecoder.ALLOCATOR_SOFTWARE);
        });else{
            BitmapFactory.Options o=new BitmapFactory.Options();o.inJustDecodeBounds=true;
            try(InputStream in=a.getContentResolver().openInputStream(u)){BitmapFactory.decodeStream(in,null,o);}
            o.inSampleSize=1;while(Math.max(o.outWidth,o.outHeight)/o.inSampleSize>1500)o.inSampleSize*=2;o.inJustDecodeBounds=false;
            try(InputStream in=a.getContentResolver().openInputStream(u)){b=BitmapFactory.decodeStream(in,null,o);}
        }
        if(b==null)return null;
        try{
            ByteArrayOutputStream out=new ByteArrayOutputStream();
            if(!b.compress(Bitmap.CompressFormat.JPEG,76,out)||out.size()>345000)return null;
            return android.util.Base64.encodeToString(out.toByteArray(),android.util.Base64.NO_WRAP);
        }finally{b.recycle();}
    }
}
