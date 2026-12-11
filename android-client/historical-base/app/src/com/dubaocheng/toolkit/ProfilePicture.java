package com.dubaocheng.toolkit;

import android.app.AlertDialog;
import android.content.Intent;
import android.graphics.*;
import android.net.Uri;
import android.os.Build;
import android.provider.MediaStore;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.View;
import android.widget.*;
import java.io.ByteArrayOutputStream;
import java.io.InputStream;

final class ProfilePicture {
    static final int PICK=619;
    private final MainActivity a;
    ProfilePicture(MainActivity owner){a=owner;}
    void open(){
        if(!a.loggedIn())return;
        if(Build.VERSION.SDK_INT>=33)try{
            a.startActivityForResult(new Intent(MediaStore.ACTION_PICK_IMAGES).setType("image/*"),PICK);return;
        }catch(RuntimeException ignored){}
        try{a.startActivityForResult(new Intent(Intent.ACTION_GET_CONTENT).addCategory(Intent.CATEGORY_OPENABLE).setType("image/*"),PICK);}
        catch(RuntimeException e){a.toast("找不到照片选择器");}
    }
    boolean result(int request,int code,Intent data){
        if(request!=PICK)return false;
        if(code!=android.app.Activity.RESULT_OK||data==null||data.getData()==null||!a.loggedIn())return true;
        Uri uri=data.getData();String user=a.api.username();if(!"content".equals(uri.getScheme()))return true;
        new Thread(()->{
            Bitmap b=null;
            try{
                if(Build.VERSION.SDK_INT>=28){
                    b=ImageDecoder.decodeBitmap(ImageDecoder.createSource(a.getContentResolver(),uri),(decoder,info,source)->{
                        int w=info.getSize().getWidth(),h=info.getSize().getHeight(),dim=Math.max(w,h);
                        if(dim>2200)decoder.setTargetSize(Math.max(1,(int)((long)w*2200/dim)),Math.max(1,(int)((long)h*2200/dim)));
                        decoder.setAllocator(ImageDecoder.ALLOCATOR_SOFTWARE);
                    });
                }else{
                    BitmapFactory.Options opts=new BitmapFactory.Options();opts.inJustDecodeBounds=true;
                    try(InputStream in=a.getContentResolver().openInputStream(uri)){BitmapFactory.decodeStream(in,null,opts);}
                    opts.inSampleSize=1;while(Math.max(opts.outWidth,opts.outHeight)/opts.inSampleSize>2200)opts.inSampleSize*=2;
                    opts.inJustDecodeBounds=false;try(InputStream in=a.getContentResolver().openInputStream(uri)){b=BitmapFactory.decodeStream(in,null,opts);}
                }
            }catch(Exception|OutOfMemoryError ignored){}
            Bitmap result=b;a.runOnUiThread(()->{
                if(a.isFinishing()||a.isDestroyed()||!a.loggedIn()||!java.util.Objects.equals(user,a.api.username())){if(result!=null)result.recycle();return;}
                if(result==null){a.toast("没能读取这张照片，请换一张");return;}
                crop(result,user);
            });
        },"bowen-avatar-image").start();return true;
    }
    private void crop(Bitmap image,String user){
        Crop display=new Crop(image);
        LinearLayout form=a.column();form.setPadding(a.dp(16),a.dp(8),a.dp(16),0);
        int size=Math.min(a.dp(268),a.getResources().getDisplayMetrics().widthPixels-a.dp(70));
        LinearLayout.LayoutParams square=new LinearLayout.LayoutParams(size,size);square.gravity=Gravity.CENTER_HORIZONTAL;form.addView(display,square);
        form.addView(a.label("拖动调整位置，滑动下方滑杆缩放。",13,MainActivity.MUTED,false));
        SeekBar zoom=new SeekBar(a);zoom.setMax(300);zoom.setContentDescription("缩放头像");form.addView(zoom);
        zoom.setOnSeekBarChangeListener(new SeekBar.OnSeekBarChangeListener(){
            public void onStartTrackingTouch(SeekBar b){} public void onStopTrackingTouch(SeekBar b){}
            public void onProgressChanged(SeekBar b,int p,boolean fromUser){display.zoom=1+p/100f;display.invalidate();}
        });
        Switch round=new Switch(a);round.setText("圆形预览");round.setChecked(true);round.setOnCheckedChangeListener((b,on)->{display.round=on;display.invalidate();});form.addView(round);
        AlertDialog dialog=new AlertDialog.Builder(a).setTitle("裁剪头像").setView(form).setNegativeButton("取消",null).setPositiveButton("确定更换",(d,n)->{
            if(!a.loggedIn()||!java.util.Objects.equals(user,a.api.username()))return;
            try{
                Bitmap crop=Bitmap.createBitmap(384,384,Bitmap.Config.ARGB_8888);Canvas c=new Canvas(crop);c.drawColor(Color.WHITE);display.render(c,384);ByteArrayOutputStream out=new ByteArrayOutputStream();
                crop.compress(Bitmap.CompressFormat.JPEG,87,out);crop.recycle();
                String encoded=android.util.Base64.encodeToString(out.toByteArray(),android.util.Base64.NO_WRAP);
                a.api.post("/api/user-avatar",MainActivity.json("image",encoded),(result,error)->{
                    if(error!=null){a.toast(error);return;}a.avatarChanged();a.toast("头像已更新");
                });
            }catch(RuntimeException|OutOfMemoryError e){a.toast("这张照片暂时无法保存");}
        }).create();
        dialog.setOnDismissListener(d->image.recycle());dialog.show();
    }
    private final class Crop extends View {
        final Bitmap image;
        float zoom=1,cx,cy,x,y;boolean round=true;
        final Paint paint=new Paint(Paint.ANTI_ALIAS_FLAG|Paint.FILTER_BITMAP_FLAG);
        Crop(Bitmap b){super(a);image=b;cx=b.getWidth()/2f;cy=b.getHeight()/2f;setContentDescription("头像裁剪预览，拖动调整位置");}
        float edge(){return Math.min(image.getWidth(),image.getHeight())/zoom;}
        private float keep(float value,float upper){float half=edge()/2;return Math.max(half,Math.min(upper-half,value));}
        void render(Canvas c,int w){
            float half=edge()/2;cx=keep(cx,image.getWidth());cy=keep(cy,image.getHeight());
            Matrix m=new Matrix();float scale=w/(2*half);
            m.setScale(scale,scale);m.postTranslate((half-cx)*scale,(half-cy)*scale);c.drawBitmap(image,m,paint);
        }
        @Override protected void onDraw(Canvas c){
            if(image.isRecycled())return;float w=getWidth();c.save();
            if(round){Path p=new Path();p.addCircle(w/2,w/2,w/2,Path.Direction.CW);c.clipPath(p);}render(c,getWidth());c.restore();
        }
        @Override public boolean onTouchEvent(MotionEvent ev){
            if(ev.getAction()==MotionEvent.ACTION_DOWN){getParent().requestDisallowInterceptTouchEvent(true);x=ev.getX();y=ev.getY();return true;}
            if(ev.getAction()==MotionEvent.ACTION_MOVE){float scale=edge()/Math.max(1,getWidth());cx-=(ev.getX()-x)*scale;cy-=(ev.getY()-y)*scale;x=ev.getX();y=ev.getY();invalidate();return true;}
            if(ev.getAction()==MotionEvent.ACTION_UP){performClick();return true;}return ev.getAction()==MotionEvent.ACTION_CANCEL;
        }
        @Override public boolean performClick(){super.performClick();return true;}
    }
}
