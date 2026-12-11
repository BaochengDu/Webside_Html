package com.dubaocheng.toolkit;
import android.app.*;
import android.content.*;
import android.graphics.*;
import android.net.Uri;
import android.os.*;
import android.provider.MediaStore;
import android.util.AtomicFile;
import android.util.Base64;
import android.view.*;
import android.widget.*;
import java.io.*;
import java.net.*;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.*;
import org.json.JSONObject;
import javax.net.ssl.HttpsURLConnection;

final class PhotoV3 {
    private static final String ORIGIN="https://dubaocheng.com";
    private static final String PATH="/api/direct-messages?photo_relay=2";
    private static final int FLAGS=Base64.URL_SAFE|Base64.NO_PADDING|Base64.NO_WRAP;
    private static final ThreadPoolExecutor IO=new ThreadPoolExecutor(2,3,30L,TimeUnit.SECONDS,
        new ArrayBlockingQueue<>(40));
    interface Thumb {void done(Bitmap b,String err);}
    interface Reply {void done(byte[] b,String err);}
    private static boolean uuid(String s){return s!=null&&s.matches("(?i)[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}");}
    private static void run(MainActivity a,Runnable op,Runnable rejected){try{IO.execute(op);}
        catch(RejectedExecutionException e){a.runOnUiThread(rejected);}}
    private static boolean same(MainActivity a,String owner,long epoch){
        return !a.isDestroyed()&&!a.isFinishing()&&a.loggedIn()&&owner.equals(a.api.username())&&epoch==a.api.subtitleCloudSession();
    }
    private static byte[] read(InputStream in,int cap)throws IOException{
        ByteArrayOutputStream out=new ByteArrayOutputStream();byte[] chunk=new byte[8192];
        for(int n;(n=in.read(chunk))!=-1;){if(out.size()+n>cap)throw new IOException();out.write(chunk,0,n);}
        return out.toByteArray();
    }
    static boolean isJpeg(byte[] b,int cap){
        return b!=null&&b.length>=4&&b.length<=cap&&(b[0]&255)==255&&(b[1]&255)==216
            &&(b[b.length-2]&255)==255&&(b[b.length-1]&255)==217;
    }
    private static File record(MainActivity a,String own,String thread,String id,boolean thumb)throws IOException{
        if(!own.matches("[a-z0-9_]{2,40}")||!uuid(thread)||!uuid(id))throw new IOException();
        File dir=new File(a.getNoBackupFilesDir(),"chat-photo-preview/"+own+"/"+thread);
        if(!dir.isDirectory()&&!dir.mkdirs()&&!dir.isDirectory())throw new IOException();
        return new File(dir,id+(thumb?".thumb.jpg":".jpg"));
    }
    private static byte[] request(MainActivity a,String own,long epoch,String thread,String id,boolean thumb)throws Exception{
        int cap=thumb?9999:1048576;
        AtomicFile store=new AtomicFile(record(a,own,thread,id,thumb));
        try(InputStream local=store.openRead()){
            byte[] b=read(local,cap);if(isJpeg(b,cap))return b;
        }catch(IOException ignored){}
        if(!same(a,own,epoch))throw new IOException();
        final String token=a.api.subtitleCloudCookie(own,epoch);
        if(token==null||token.isEmpty())throw new IOException();
        byte[] request=new JSONObject().put("action",thumb?"thumb":"get")
             .put("args",new JSONObject().put("thread",thread).put("attachment",id)).toString().getBytes(StandardCharsets.UTF_8);
        HttpsURLConnection c=(HttpsURLConnection)URI.create(ORIGIN+PATH).toURL().openConnection();
        try{
            c.setInstanceFollowRedirects(false);c.setConnectTimeout(8000);c.setReadTimeout(12000);c.setUseCaches(false);
            c.setDoOutput(true);c.setRequestMethod("POST");c.setRequestProperty("Origin",ORIGIN);
            c.setRequestProperty("Cookie","__Host-bowen-cloud="+token);
            c.setRequestProperty("Content-Type","application/json");c.setFixedLengthStreamingMode(request.length);
            if(!same(a,own,epoch))throw new IOException();
            try(OutputStream out=c.getOutputStream()){out.write(request);}
            if(c.getResponseCode()!=200)throw new AttachmentError(c.getResponseCode());
            JSONObject r;
            try(InputStream in=c.getInputStream()){r=new JSONObject(new String(read(in,(cap*4+2)/3+2048),StandardCharsets.UTF_8));}
            if(!"ok".equals(r.optString("status"))||!"account-private-jpeg-v2".equals(r.optString("protocol"))
                ||!"image/jpeg".equals(r.optString("mime"))||!thread.equals(r.optString("thread"))
                ||!id.equals(r.optString("attachment"))||(thumb&&!"thumb".equals(r.optString("variant"))))throw new IOException();
            String coded=r.optString("data");
            byte[] answer=Base64.decode(coded,FLAGS);
            if(!isJpeg(answer,cap)||!coded.equals(Base64.encodeToString(answer,FLAGS))||!same(a,own,epoch))throw new IOException();
            FileOutputStream f=null;
            try{f=store.startWrite();f.write(answer);store.finishWrite(f);f=null;}
            finally{if(f!=null)store.failWrite(f);}
            return answer;
        }finally{c.disconnect();}
    }
    private static final class AttachmentError extends IOException {final int status;AttachmentError(int status){this.status=status;}}
    private static void image(MainActivity a,String own,long epoch,String thread,String id,boolean thumb,boolean mine,ChatPhotoLocal.Guard guard,Reply cb){
        if(!guard.active()||!same(a,own,epoch))return;
        run(a,()->{
            byte[] out=null;String e=null;
            try{
                if(!thumb&&same(a,own,epoch))try{
                    byte[] old=ChatPhotoLocal.v3LocalBytes(a,own,thread,id,mine);
                    if(isJpeg(old,1048576))out=old;
                }catch(Exception ignored){}
                if(out==null)out=request(a,own,epoch,thread,id,thumb);
            }catch(Exception|OutOfMemoryError err){
                e=err instanceof AttachmentError&&((AttachmentError)err).status==404?"原图已过期":"暂时不能加载照片";
            }
            final byte[] payload=out;final String problem=e;
            a.runOnUiThread(()->{if(guard.active()&&same(a,own,epoch))cb.done(payload,problem);});
        },()->{if(guard.active())cb.done(null,"照片服务正忙");});
    }
    private static Bitmap decode(byte[] raw,int max){
        try{
            BitmapFactory.Options bounds=new BitmapFactory.Options();bounds.inJustDecodeBounds=true;
            BitmapFactory.decodeByteArray(raw,0,raw.length,bounds);
            if(bounds.outWidth<1||bounds.outHeight<1||bounds.outWidth>max||bounds.outHeight>max)return null;
            return BitmapFactory.decodeByteArray(raw,0,raw.length);
        }catch(OutOfMemoryError failure){return null;}
    }
    private static final class ZoomImage extends ImageView {
        final ScaleGestureDetector scale;
        final GestureDetector gestures;
        float value=1;
        ZoomImage(Context c){
            super(c);
            scale=new ScaleGestureDetector(c,new ScaleGestureDetector.SimpleOnScaleGestureListener(){
                @Override public boolean onScale(ScaleGestureDetector d){
                    size(Math.min(4,Math.max(1,value*d.getScaleFactor())));return true;
                }
            });
            gestures=new GestureDetector(c,new GestureDetector.SimpleOnGestureListener(){
                @Override public boolean onDown(MotionEvent e){return true;}
                @Override public boolean onDoubleTap(MotionEvent e){size(value>1?1:2.5f);return true;}
                @Override public boolean onScroll(MotionEvent a,MotionEvent b,float dx,float dy){
                    if(value<=1||scale.isInProgress())return false;
                    float wid=(value-1)*getWidth()/2,ht=(value-1)*getHeight()/2;
                    setTranslationX(Math.max(-wid,Math.min(wid,getTranslationX()-dx)));
                    setTranslationY(Math.max(-ht,Math.min(ht,getTranslationY()-dy)));
                    return true;
                }
            });
        }
        void size(float n){value=n;setScaleX(n);setScaleY(n);if(n==1){setTranslationX(0);setTranslationY(0);}}
        @Override public boolean onTouchEvent(MotionEvent e){scale.onTouchEvent(e);gestures.onTouchEvent(e);super.onTouchEvent(e);return true;}
    }
    static void thumbnail(MainActivity a,String owner,long epoch,String thread,String id,ChatPhotoLocal.Guard g,Thumb cb){
        image(a,owner,epoch,thread,id,true,false,g,(b,e)->cb.done(b==null?null:decode(b,512),e));
    }
    static void preview(MainActivity a,String owner,long epoch,String thread,String id,boolean mine,Bitmap first,ChatPhotoLocal.Guard g,boolean saveWhenReady){
        if(!g.active())return;
        Dialog d=new Dialog(a);LinearLayout col=new LinearLayout(a);col.setOrientation(1);
        FrameLayout img=new FrameLayout(a);img.setBackgroundColor(0xff18151b);
        ImageView iv=new ZoomImage(a);iv.setScaleType(ImageView.ScaleType.FIT_CENTER);iv.setImageBitmap(first);
        img.addView(iv,new FrameLayout.LayoutParams(-1,-1));
        ProgressBar spin=new ProgressBar(a);img.addView(spin,new FrameLayout.LayoutParams(a.dp(43),a.dp(43),Gravity.CENTER));
        col.addView(img,new LinearLayout.LayoutParams(-1,0,1));TextView status=new TextView(a);status.setPadding(a.dp(14),a.dp(5),a.dp(14),a.dp(5));
        status.setText("正在加载原图…");col.addView(status);
        Button save=new Button(a);save.setText("保存照片");save.setEnabled(false);col.addView(save);
        byte[][] loaded=new byte[1][];
        Runnable export=()->{
            if(!g.active()||loaded[0]==null)return;
            if(Build.VERSION.SDK_INT<29){status.setText("请用 Android 10 或以上版本保存到相册。");return;}
            save.setEnabled(false);byte[] payload=loaded[0];
            run(a,()->{
                Uri uri=null;boolean finished=false;ContentResolver cr=a.getContentResolver();
                try{
                    ContentValues v=new ContentValues();v.put(MediaStore.Images.Media.DISPLAY_NAME,"潼Chat_"+System.currentTimeMillis()+".jpg");
                    v.put(MediaStore.Images.Media.MIME_TYPE,"image/jpeg");
                    v.put(MediaStore.Images.Media.RELATIVE_PATH,"Pictures/TongChat");v.put(MediaStore.Images.Media.IS_PENDING,1);
                    uri=cr.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI,v);
                    if(uri==null)throw new IOException();
                    try(OutputStream out=cr.openOutputStream(uri,"w")){if(out==null)throw new IOException();out.write(payload);}
                    ContentValues done=new ContentValues();done.put(MediaStore.Images.Media.IS_PENDING,0);cr.update(uri,done,null,null);finished=true;
                }catch(Exception ignored){if(uri!=null)try{cr.delete(uri,null,null);}catch(Exception ignored2){}}
                final boolean ok=finished;a.runOnUiThread(()->{if(d.isShowing()){save.setEnabled(true);status.setText(ok?"已保存到相册":"保存失败，请重试");}});
            },()->{save.setEnabled(true);status.setText("暂时无法保存，请重试。");});
        };
        save.setOnClickListener(v->export.run());
        iv.setOnLongClickListener(v->{if(loaded[0]==null)return false;new AlertDialog.Builder(a).setItems(new String[]{"保存照片"},(x,i)->export.run()).show();return true;});
        Button close=new Button(a);close.setText("关闭");close.setOnClickListener(v->d.dismiss());col.addView(close);
        d.setContentView(col);d.show();if(d.getWindow()!=null)d.getWindow().setLayout(-1,Math.max(a.dp(320),(int)(a.getResources().getDisplayMetrics().heightPixels*.82)));
        image(a,owner,epoch,thread,id,false,mine,()->d.isShowing()&&g.active(),(b,e)->{
            spin.setVisibility(View.GONE);
            if(b==null){status.setText(e);return;}
            Bitmap bm=decode(b,4096);
            if(bm==null){status.setText("原图无法打开。");return;}
            iv.setImageBitmap(bm);loaded[0]=b;save.setEnabled(true);status.setText("");if(saveWhenReady)save.performClick();
        });
    }
}
