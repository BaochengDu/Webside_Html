package com.dubaocheng.toolkit;

import android.app.Activity;
import android.app.AlertDialog;
import android.app.Application;
import android.content.ContentResolver;
import android.content.Intent;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Matrix;
import android.graphics.Paint;
import android.media.ExifInterface;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Looper;
import android.provider.MediaStore;
import android.system.Os;
import android.system.OsConstants;
import android.widget.Toast;

import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.FileInputStream;
import java.io.FileDescriptor;
import java.io.IOException;
import java.io.InputStream;
import java.lang.ref.WeakReference;
import java.security.MessageDigest;
import java.util.Locale;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.FutureTask;
import java.util.concurrent.TimeUnit;

final class ChatPhotoLocal {
    static final int REQUEST=21473;
    private static final int INPUT_MAX=15*1024*1024, SIDE=1600, EXPORT_MAX=3*1024*1024;
    private static final int RELAY_MAX=786400;
    private static final String RX="received-v1", TX="sent-v1";
    private static final long COUNT_MAX=160, TOTAL_MAX=100L*1024*1024;
    private static final ExecutorService IO=Executors.newSingleThreadExecutor();
    private static Pending pending;
    private ChatPhotoLocal() {}

    interface Guard { boolean active(); }
    interface Listener { void onPhoto(String photoId,String error); }
    interface ThumbListener { void onThumb(Bitmap image); }
    interface PayloadListener { void onPayload(byte[] jpeg,String error); }
    interface ListListener { void onPhotos(List<Photo> photos,String error); }
    static final class Photo {
        public final String id;
        public final long savedAt;
        Photo(String id,long savedAt){this.id=id;this.savedAt=savedAt;}
    }
    private static final class Pending implements Application.ActivityLifecycleCallbacks {
        final WeakReference<Activity> owner;
        final String account,thread;
        final Guard guard;
        final Listener callback;
        Pending(Activity a,String account,String thread,Guard guard,Listener callback){
            this.owner=new WeakReference<>(a);this.account=account;this.thread=thread;this.guard=guard;this.callback=callback;
            a.getApplication().registerActivityLifecycleCallbacks(this);
        }
        boolean active(Activity a){
            if(owner.get()!=a||!ready(a))return false;
            try{return guard.active();}catch(RuntimeException e){return false;}
        }
        void detach(Activity a){a.getApplication().unregisterActivityLifecycleCallbacks(this);}
        @Override public void onActivityDestroyed(Activity a){
            if(owner.get()!=a)return;
            detach(a);
            if(pending==this)pending=null;
        }
        @Override public void onActivityCreated(Activity a,Bundle b){}
        @Override public void onActivityStarted(Activity a){}
        @Override public void onActivityResumed(Activity a){}
        @Override public void onActivityPaused(Activity a){}
        @Override public void onActivityStopped(Activity a){}
        @Override public void onActivitySaveInstanceState(Activity a,Bundle b){}
    }
    private static boolean ready(Activity a){return a!=null&&!a.isDestroyed()&&!a.isFinishing();}
    private static void main(){if(Looper.myLooper()!=Looper.getMainLooper())throw new IllegalStateException("Use main UI thread");}
    private static boolean current(Activity a,Guard guard){
        if(!ready(a))return false;
        try{return guard!=null&&guard.active();}catch(RuntimeException e){return false;}
    }

    /** Opens an explicit user-driven gallery picker; caller must supply a current-chat guard. */
    static void choose(Activity a,String account,String thread,Guard guard,Listener callback){
        main();
        if(!current(a,guard)||!LocalPhotoScope.valid(account,thread)){callback.onPhoto(null,"当前会话不能保存本机照片。");return;}
        if(pending!=null&&ready(pending.owner.get())){callback.onPhoto(null,"请先关闭当前照片选择。");return;}
        final Pending item=new Pending(a,account,thread,guard,callback);pending=item;
        if(Build.VERSION.SDK_INT>=33){
            Intent photos=new Intent(MediaStore.ACTION_PICK_IMAGES).setType("image/*").addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
            try{a.startActivityForResult(photos,REQUEST);return;}catch(RuntimeException ignored){}
        }
        Intent images=new Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("image/*").addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
        try{a.startActivityForResult(images,REQUEST);}
        catch(RuntimeException e){item.detach(a);pending=null;callback.onPhoto(null,"没有找到系统照片选择器。");}
    }
    static boolean onActivityResult(Activity a,int request,int result,Intent data){
        main();
        if(request!=REQUEST)return false;
        Pending item=pending;
        if(item==null||item.owner.get()!=a)return true;
        item.detach(a);pending=null;
        if(!item.active(a))return true;
        Uri uri=result==Activity.RESULT_OK&&data!=null?data.getData():null;
        if(uri==null){item.callback.onPhoto(null,null);return true;}
        if(!ContentResolver.SCHEME_CONTENT.equals(uri.getScheme())){item.callback.onPhoto(null,"请选择相册中的图片。");return true;}
        importUri(a,item.account,item.thread,uri,()->item.active(a),null,item.callback);
        return true;
    }

    static void importUri(Activity a,String account,String thread,Uri uri,Guard guard,Runnable cleanup,Listener callback){
        main();
        if(!current(a,guard)){clean(cleanup);return;}
        if(!LocalPhotoScope.valid(account,thread)||uri==null||!ContentResolver.SCHEME_CONTENT.equals(uri.getScheme())){
            clean(cleanup);callback.onPhoto(null,"请选择本机会话中的图片。");return;
        }
        IO.execute(()->{
            try{save(a,account,thread,guard,callback,uri);}finally{clean(cleanup);}
        });
    }
    private static void clean(Runnable cleanup){
        if(cleanup!=null)try{cleanup.run();}catch(RuntimeException ignored){}
    }

    static void list(Activity a,String account,String thread,ListListener callback){
        list(a,account,thread,()->true,callback);
    }
    static void list(Activity a,String account,String thread,Guard guard,ListListener callback){
        main();if(!current(a,guard))return;
        IO.execute(()->{
            List<Photo> result=new ArrayList<>();
            String problem=null;
            try{
                File dir=LocalPhotoScope.path(root(a),account,thread);
                File[] files=dir.listFiles();
                if(files!=null)for(File f:files){
                    String name=f.getName(),id=name.endsWith(".jpg")?name.substring(0,name.length()-4):"";
                    if(LocalPhotoScope.photoKey(id)&&LocalPhotoScope.child(dir,name).isFile())result.add(new Photo(id,f.lastModified()));
                }
                result.sort(Comparator.comparingLong((Photo p)->p.savedAt).reversed().thenComparing(p->p.id));
            }catch(IOException|RuntimeException e){result.clear();problem="无法读取本机照片。";}
            List<Photo> photos=Collections.unmodifiableList(result);String error=problem;
            a.runOnUiThread(()->{if(current(a,guard))callback.onPhotos(photos,error);});
        });
    }
    static void show(Activity a,String account,String thread,String id){
        show(a,account,thread,id,()->true);
    }
    static void show(Activity a,String account,String thread,String id,Guard guard){
        main();
        if(!current(a,guard)||!LocalPhotoScope.valid(account,thread)||(!LocalPhotoScope.photoKey(id)&&!isReceivedId(id)))return;
        IO.execute(()->{
            Bitmap image=null;
            try{
                File p=findPhoto(root(a),account,thread,id);
                if(p!=null&&p.isFile()&&p.length()>0&&p.length()<=EXPORT_MAX){
                    BitmapFactory.Options bounds=new BitmapFactory.Options();bounds.inJustDecodeBounds=true;
                    BitmapFactory.decodeFile(p.getPath(),bounds);
                    if(bounds.outWidth>0&&bounds.outHeight>0&&bounds.outWidth<=SIDE&&bounds.outHeight<=SIDE)
                        image=BitmapFactory.decodeFile(p.getPath());
                }
            }catch(Exception|OutOfMemoryError ignored){}
            Bitmap shown=image;
            a.runOnUiThread(()->{
                if(!current(a,guard)){if(shown!=null)shown.recycle();return;}
                if(shown==null){Toast.makeText(a,"这张本机照片打不开。",Toast.LENGTH_SHORT).show();return;}
                LocalPhotoViewer.show(a,shown,()->{
                    if(!current(a,guard))return;
                    new AlertDialog.Builder(a).setTitle("删除这张本机照片？")
                        .setMessage("只删除潼Chat中的本机副本，不会删除手机相册里的原图。")
                        .setNegativeButton("取消",null).setPositiveButton("删除",(d,w)->{
                            if(!current(a,guard))return;
                            IO.execute(()->{
                                boolean deleted=false;
                                try{File file=findPhoto(root(a),account,thread,id);deleted=file!=null&&file.delete();}
                                catch(Exception ignored){}
                                boolean ok=deleted;a.runOnUiThread(()->{if(current(a,guard))Toast.makeText(a,ok?"本机副本已删除。":"未能删除本机副本。",Toast.LENGTH_SHORT).show();});
                            });
                        }).show();
                });
            });
        });
    }
    static void showDraftPreview(Activity a,String account,String thread,String id,Guard guard,
                                 java.util.function.Consumer<android.app.Dialog> displayed,Runnable confirm,Runnable cancel){
        main();
        if(!current(a,guard)||!LocalPhotoScope.valid(account,thread)||!LocalPhotoScope.photoKey(id))return;
        IO.execute(()->{
            Bitmap image=null;
            try{
                if(!activeFromWorker(a,()->current(a,guard)))return;
                File draft=LocalPhotoScope.child(LocalPhotoScope.path(root(a),account,thread),id+".jpg");
                image=decodeJpeg(fileBytes(draft,EXPORT_MAX),EXPORT_MAX);
            }catch(Exception|OutOfMemoryError ignored){}
            Bitmap shown=image;
            a.runOnUiThread(()->{
                if(!current(a,guard)){if(shown!=null)shown.recycle();discardDraft(a,account,thread,id);return;}
                if(shown==null){Toast.makeText(a,"没能打开这张照片，未发送。",Toast.LENGTH_SHORT).show();cancel.run();return;}
                displayed.accept(LocalPhotoViewer.preview(a,shown,confirm,cancel));
            });
        });
    }
    static void discardDraft(Activity a,String account,String thread,String id){
        if(!LocalPhotoScope.valid(account,thread)||!LocalPhotoScope.photoKey(id))return;
        IO.execute(()->{
            try{LocalPhotoScope.child(LocalPhotoScope.path(root(a),account,thread),id+".jpg").delete();}
            catch(IOException ignored){}
        });
    }
    private static File root(Activity a) throws IOException {return LocalPhotoScope.child(a.getNoBackupFilesDir(),"chat-photo-local-v1");}
    private static final class PhotoError extends IOException {
        private static final long serialVersionUID=1L;
        PhotoError(String message){super(message);}
    }
    private static final class SourceBytes extends ByteArrayOutputStream {
        SourceBytes(){super(64*1024);}
        ByteArrayInputStream open(){return new ByteArrayInputStream(buf,0,count);}
    }
    private static SourceBytes read(ContentResolver cr,Uri uri) throws IOException{
        SourceBytes out=new SourceBytes();
        try(InputStream stream=cr.openInputStream(uri)){
            if(stream==null)throw new PhotoError("没能读取手机相册里的照片。");
            byte[] block=new byte[16*1024];
            for(int n;(n=stream.read(block))!=-1;){
                if(n==0)throw new PhotoError("没能完整读取照片。");
                if(n>INPUT_MAX-out.size())throw new PhotoError("请选择不超过 15 MB 的照片。");
                out.write(block,0,n);
            }
        }
        if(out.size()==0)throw new PhotoError("这张照片是空的。");
        return out;
    }
    private static Bitmap normalized(SourceBytes source) throws IOException {
        BitmapFactory.Options bounds=new BitmapFactory.Options();bounds.inJustDecodeBounds=true;
        BitmapFactory.decodeStream(source.open(),null,bounds);
        int w=bounds.outWidth,h=bounds.outHeight;
        if(w<1||h<1||w>65535||h>65535||((long)w*h)>120000000L)
            throw new PhotoError("这张图片格式不支持或尺寸太大，请换一张。");
        int rotation=ExifInterface.ORIENTATION_NORMAL;
        try{
            rotation=new ExifInterface(source.open()).getAttributeInt(ExifInterface.TAG_ORIENTATION,ExifInterface.ORIENTATION_NORMAL);
        }catch(IOException|RuntimeException ignored){}
        BitmapFactory.Options opts=new BitmapFactory.Options();opts.inSampleSize=1;opts.inPreferredConfig=Bitmap.Config.ARGB_8888;
        while(Math.max(w,h)/(opts.inSampleSize*2)>=SIDE)opts.inSampleSize*=2;
        Bitmap sourceImage=BitmapFactory.decodeStream(source.open(),null,opts);
        if(sourceImage==null)throw new PhotoError("这张图片打不开，请换一张。");
        try{
            Matrix orientation=new Matrix();
            switch(rotation){
                case 2: orientation.setScale(-1f,1f); break;
                case 3: orientation.setRotate(180f); break;
                case 4: orientation.setScale(1f,-1f); break;
                case 5: orientation.setRotate(90f); orientation.postScale(-1f,1f); break;
                case 6: orientation.setRotate(90f); break;
                case 7: orientation.setRotate(270f); orientation.postScale(-1f,1f); break;
                case 8: orientation.setRotate(270f); break;
                default: break;
            }
            android.graphics.RectF crop=new android.graphics.RectF(0,0,sourceImage.getWidth(),sourceImage.getHeight());
            orientation.mapRect(crop);
            float scale=Math.min(1f,SIDE/Math.max(crop.width(),crop.height()));
            orientation.postTranslate(-crop.left,-crop.top);orientation.postScale(scale,scale);
            Bitmap output=Bitmap.createBitmap(Math.max(1,Math.round(crop.width()*scale)),Math.max(1,Math.round(crop.height()*scale)),Bitmap.Config.ARGB_8888);
            Canvas c=new Canvas(output);c.drawColor(Color.WHITE);c.drawBitmap(sourceImage,orientation,new Paint(Paint.FILTER_BITMAP_FLAG));return output;
        }finally{sourceImage.recycle();}
    }
    // Only regular JPEGs from this version's exact hashed folder layout count.
    private static long[] usage(File base) throws IOException {
        long[] sum={0,0};
        File[] users=base.listFiles();
        if(users==null)return sum;
        for(File u:users){
            String account=u.getName();
            if(!account.matches("[0-9a-f]{64}"))continue;
            File[] threads=LocalPhotoScope.child(base,account).listFiles();
            if(threads==null)continue;
            for(File t:threads){
                String thread=t.getName();
                if(!thread.matches("[0-9a-f]{64}"))continue;
                File[] images=LocalPhotoScope.child(u,thread).listFiles();
                if(images==null)continue;
                for(File f:images){
                    String name=f.getName();
                    File safe=LocalPhotoScope.child(t,name);
                    if(name.matches("[0-9a-f]{32}\\.tmp")){safe.delete();continue;}
                    if(name.matches("[0-9a-f]{32}\\.jpg")&&safe.isFile()){sum[0]++;sum[1]+=safe.length();}
                    if(RX.equals(name)){
                        File[] received=safe.listFiles();
                        if(received==null)continue;
                        for(File r:received){
                            String fn=r.getName();
                            if(!rxName(fn)&&!fn.matches("[0-9a-f]{32}\\.tmp"))continue;
                            File item=LocalPhotoScope.child(safe,fn);
                            if(fn.endsWith(".tmp")){item.delete();continue;}
                            if(item.isFile()){sum[0]++;sum[1]+=item.length();}
                        }
                    }
                }
            }
        }
        return sum;
    }
    // Relay helpers only prepare or store bytes. A separate reviewed layer owns
    // authenticated delivery and must never acknowledge receipt before this callback.
    static String receivedId(String attachmentId){
        if(!LocalPhotoScope.threadKey(attachmentId))return null;
        return "rx-"+attachmentId.toLowerCase(Locale.ROOT).replace("-","");
    }
    private static boolean isReceivedId(String id){
        return id!=null&&id.startsWith("rx-")&&LocalPhotoScope.photoKey(id.substring(3));
    }
    private static boolean rxName(String name){return name.matches("[0-9a-f]{32}-[0-9a-f]{64}-[0-9a-f]{64}\\.jpg");}
    private static File receivedFile(File dir,String compact) throws IOException{
        File[] matches=dir.listFiles((d,name)->name.startsWith(compact+"-")&&rxName(name));
        if(matches==null){if(dir.exists())throw new IOException("Cannot read received directory");return null;}
        if(matches.length==0)return null;
        if(matches.length!=1)throw new IOException("Ambiguous received photo");
        File file=LocalPhotoScope.child(dir,matches[0].getName());
        if(!file.isFile())throw new IOException("Invalid received photo file");
        return file;
    }
    private static File findPhoto(File base,String account,String thread,String id) throws Exception{
        File scope=LocalPhotoScope.path(base,account,thread);
        if(LocalPhotoScope.photoKey(id))return LocalPhotoScope.child(scope,id+".jpg");
        if(!isReceivedId(id))return null;
        File file=receivedFile(LocalPhotoScope.child(scope,RX),id.substring(3));
        if(file!=null){
            String recorded=file.getName().substring(98,162);
            if(!recorded.equals(sha256(fileBytes(file,RELAY_MAX))))return null;
        }
        return file;
    }
    private static final int BIND_BYTES=97;
    private static final int BIND_MAX=1024;
    static String sentId(String attachmentId){
        String rx=receivedId(attachmentId);return rx==null?null:"tx-"+rx.substring(3);
    }
    private static File refPath(File dir,String key,boolean confirmed) throws IOException{
        if(!LocalPhotoScope.photoKey(key))throw new IOException("Invalid attachment binding");
        return LocalPhotoScope.child(dir,key+(confirmed?".ok":".pending"));
    }
    private static String readRef(File file) throws IOException{
        String value=new String(fileBytes(file,BIND_BYTES),java.nio.charset.StandardCharsets.US_ASCII);
        if(!value.matches("[0-9a-f]{32}:[0-9a-f]{64}"))throw new IOException("Invalid outgoing photo binding");
        return value;
    }
    private static int bindingCount(File base) throws IOException{
        int n=0;
        File[] accounts=base.listFiles();
        if(accounts==null)return 0;
        for(File a:accounts){
            if(!a.getName().matches("[0-9a-f]{64}"))continue;
            File safe=LocalPhotoScope.child(base,a.getName());
            File[] scopes=safe.listFiles();
            if(scopes==null)continue;
            for(File scope:scopes){
                if(!scope.getName().matches("[0-9a-f]{64}"))continue;
                File dir=LocalPhotoScope.child(LocalPhotoScope.child(safe,scope.getName()),TX);
                File[] refs=dir.listFiles((x,name)->name.matches("[0-9a-f]{32}\\.(ok|pending)"));
                if(refs==null)continue;
                n+=refs.length;
                if(n>=BIND_MAX)return n;
            }
        }
        return n;
    }
    private static File canonicalPhoto(File base,String account,String thread,String attachment,boolean mine) throws Exception{
        String alias=mine?sentId(attachment):receivedId(attachment);
        if(alias==null)return null;
        if(!mine)return findPhoto(base,account,thread,alias);
        File scope=LocalPhotoScope.path(base,account,thread);
        File ref=refPath(LocalPhotoScope.child(scope,TX),alias.substring(3),true);
        if(!ref.exists())return findPhoto(base,account,thread,receivedId(attachment));
        String value=readRef(ref),local=value.substring(0,32),digest=value.substring(33);
        File target=LocalPhotoScope.child(scope,local+".jpg");
        return target.isFile()&&digest.equals(sha256(fileBytes(target,EXPORT_MAX)))?target:null;
    }
    static void prepareOutgoing(Activity a,String account,String thread,String attachment,String localId,Guard guard,Listener cb){
        main();if(!current(a,guard))return;
        String alias=sentId(attachment);
        if(alias==null||!LocalPhotoScope.valid(account,thread)||!LocalPhotoScope.photoKey(localId)){
            cb.onPhoto(null,"照片无法绑定到当前会话。");return;
        }
        IO.execute(()->{
            File tmp=null;String result=null,error=null;
            try{
                if(!activeFromWorker(a,()->current(a,guard)))return;
                File base=root(a),scope=LocalPhotoScope.path(base,account,thread),dir=LocalPhotoScope.child(scope,TX);
                File source=LocalPhotoScope.child(scope,localId+".jpg");
                String ref=localId+":"+sha256(fileBytes(source,EXPORT_MAX));
                String key=alias.substring(3);
                File pendingRef=refPath(dir,key,false),doneRef=refPath(dir,key,true);
                if(doneRef.exists()||pendingRef.exists()){
                    if(!ref.equals(readRef(doneRef.exists()?doneRef:pendingRef)))throw new IOException("Outgoing photo ID already bound");
                }else{
                    if(bindingCount(base)>=BIND_MAX)throw new PhotoError("本机发送记录已达上限，暂不能发送更多照片。");
                    if(!dir.isDirectory()&&!dir.mkdirs())throw new IOException("Unable to create send binding folder");
                    tmp=LocalPhotoScope.child(dir,key+".tmp");
                    if(tmp.exists()&&!tmp.delete())throw new IOException("Stale temp binding busy");
                    if(!tmp.createNewFile())throw new IOException("Unable to create binding");
                    try(FileOutputStream out=new FileOutputStream(tmp)){
                        out.write(ref.getBytes(java.nio.charset.StandardCharsets.US_ASCII));out.getFD().sync();
                    }
                    if(!activeFromWorker(a,()->current(a,guard)))return;
                    if(pendingRef.exists()||!tmp.renameTo(pendingRef))throw new IOException("Unable to commit prepared binding");
                }
                syncReceivePath(base,scope,dir);
                result=alias;
            }catch(PhotoError e){error=e.getMessage();}
            catch(Exception|OutOfMemoryError e){error="无法保存本机发送记录，未发送照片。";}
            finally{if(tmp!=null)tmp.delete();}
            final String value=result,problem=error;
            a.runOnUiThread(()->{if(current(a,guard))cb.onPhoto(value,problem);});
        });
    }
    /** The caller must already have checked the signed-in relay response's exact attachment UUID. */
    static void confirmOutgoing(Activity a,String account,String thread,String attachment,Guard guard,Listener cb){
        main();if(!current(a,guard))return;
        String alias=sentId(attachment);
        if(alias==null||!LocalPhotoScope.valid(account,thread)){
            cb.onPhoto(null,"照片发送编号无效。");return;
        }
        IO.execute(()->{
            String result=null,error=null;
            try{
                if(!activeFromWorker(a,()->current(a,guard)))return;
                File base=root(a),scope=LocalPhotoScope.path(base,account,thread),dir=LocalPhotoScope.child(scope,TX);
                File pendingRef=refPath(dir,alias.substring(3),false),doneRef=refPath(dir,alias.substring(3),true);
                if(!doneRef.exists()){
                    String ref=readRef(pendingRef);
                    if(!ref.substring(33).equals(sha256(fileBytes(LocalPhotoScope.child(scope,ref.substring(0,32)+".jpg"),EXPORT_MAX))))
                        throw new IOException("Outgoing photo copy no longer matches");
                    if(!activeFromWorker(a,()->current(a,guard)))return;
                    if(!pendingRef.renameTo(doneRef))throw new IOException("Unable to promote outgoing binding");
                }
                if(canonicalPhoto(base,account,thread,attachment,true)==null)throw new IOException("Outgoing photo not durable");
                syncReceivePath(base,scope,dir);
                result=alias;
            }catch(Exception|OutOfMemoryError e){error="服务器已确认，未能保存本机照片关联；可重试原请求。";}
            final String value=result,problem=error;
            a.runOnUiThread(()->{if(current(a,guard))cb.onPhoto(value,problem);});
        });
    }
    static void thumbnail(Activity a,String account,String thread,String attachment,boolean mine,Guard guard,ThumbListener cb){
        main();if(!current(a,guard))return;
        IO.execute(()->{
            Bitmap thumbnail=null;
            try{
                if(!activeFromWorker(a,()->current(a,guard)))return;
                File f=canonicalPhoto(root(a),account,thread,attachment,mine);
                if(f!=null){
                    byte[] data=fileBytes(f,EXPORT_MAX);
                    Bitmap decoded=decodeJpeg(data,EXPORT_MAX);
                    try{
                        float scale=Math.min(1,320f/Math.max(decoded.getWidth(),decoded.getHeight()));
                        thumbnail=Bitmap.createScaledBitmap(decoded,Math.max(1,Math.round(decoded.getWidth()*scale)),
                                Math.max(1,Math.round(decoded.getHeight()*scale)),true);
                    }finally{if(thumbnail!=decoded)decoded.recycle();}
                }
            }catch(Exception|OutOfMemoryError ignored){}
            Bitmap shown=thumbnail;
            a.runOnUiThread(()->{
                if(current(a,guard))cb.onThumb(shown);else if(shown!=null)shown.recycle();
            });
        });
    }
    static void showAttachment(Activity a,String account,String thread,String attachment,boolean mine,Guard guard){
        main();if(!current(a,guard))return;
        // Resolve independently of the thumbnail, and again remain in the same signed-in thread.
        IO.execute(()->{
            Bitmap image=null;
            try{
                if(!activeFromWorker(a,()->current(a,guard)))return;
                File f=canonicalPhoto(root(a),account,thread,attachment,mine);
                if(f!=null)image=decodeJpeg(fileBytes(f,EXPORT_MAX),EXPORT_MAX);
            }catch(Exception|OutOfMemoryError ignored){}
            Bitmap shown=image;
            a.runOnUiThread(()->{
                if(!current(a,guard)){if(shown!=null)shown.recycle();return;}
                if(shown==null){Toast.makeText(a,"这张照片的本机副本不可用。",Toast.LENGTH_SHORT).show();return;}
                LocalPhotoViewer.show(a,shown,null);
            });
        });
    }
    private static byte[] fileBytes(File file,int limit) throws IOException{
        if(!file.isFile()||file.length()<=0||file.length()>limit)throw new IOException("Missing or oversized local photo");
        try(InputStream in=new FileInputStream(file);ByteArrayOutputStream out=new ByteArrayOutputStream((int)file.length())){
            byte[] buf=new byte[8192];
            for(int n;(n=in.read(buf))!=-1;){
                if(n==0||n>limit-out.size())throw new IOException("Photo exceeds limit");
                out.write(buf,0,n);
            }
            if(out.size()==0)throw new IOException("Empty local photo");
            return out.toByteArray();
        }
    }
    private static String sha256(byte[] bytes) throws Exception{
        byte[] digest=MessageDigest.getInstance("SHA-256").digest(bytes);
        StringBuilder out=new StringBuilder(64);
        for(byte b:digest)out.append("0123456789abcdef".charAt((b&255)>>>4)).append("0123456789abcdef".charAt(b&15));
        return out.toString();
    }
    private static Bitmap decodeJpeg(byte[] bytes,int maxBytes) throws IOException{
        int n=bytes.length;
        if(n<4||n>maxBytes||(bytes[0]&255)!=255||(bytes[1]&255)!=216||(bytes[n-2]&255)!=255||(bytes[n-1]&255)!=217)
            throw new PhotoError("聊天照片格式或大小不受支持。");
        BitmapFactory.Options bounds=new BitmapFactory.Options();
        bounds.inJustDecodeBounds=true;
        BitmapFactory.decodeByteArray(bytes,0,n,bounds);
        if(!"image/jpeg".equals(bounds.outMimeType)||bounds.outWidth<1||bounds.outHeight<1||bounds.outWidth>SIDE||bounds.outHeight>SIDE)
            throw new PhotoError("聊天照片尺寸不受支持。");
        BitmapFactory.Options opts=new BitmapFactory.Options();
        opts.inPreferredConfig=Bitmap.Config.ARGB_8888;
        Bitmap image=BitmapFactory.decodeByteArray(bytes,0,n,opts);
        if(image==null)throw new PhotoError("聊天照片无法读取。");
        if(image.getWidth()!=bounds.outWidth||image.getHeight()!=bounds.outHeight){image.recycle();throw new PhotoError("聊天照片尺寸校验失败。");}
        return image;
    }
    private static byte[] relayEncode(Bitmap input) throws IOException{
        // New bitmap contains only pixels. Do not carry through input EXIF/APP metadata.
        Bitmap pixels=Bitmap.createBitmap(input.getWidth(),input.getHeight(),Bitmap.Config.ARGB_8888);
        try{
            new Canvas(pixels).drawBitmap(input,0f,0f,new Paint(Paint.FILTER_BITMAP_FLAG));
            for(int attempt=0;attempt<5;attempt++){
                for(int quality:new int[]{85,75,65,54}){
                    ByteArrayOutputStream out=new ByteArrayOutputStream(64*1024);
                    if(!pixels.compress(Bitmap.CompressFormat.JPEG,quality,out))throw new IOException("JPEG encode failed");
                    if(out.size()>0&&out.size()<=RELAY_MAX)return out.toByteArray();
                }
                int w=Math.max(1,Math.round(pixels.getWidth()*.8f)),h=Math.max(1,Math.round(pixels.getHeight()*.8f));
                Bitmap scaled=Bitmap.createScaledBitmap(pixels,w,h,true);
                if(scaled==pixels)break;
                pixels.recycle();pixels=scaled;
            }
            throw new PhotoError("照片压缩后仍太大，请换一张。");
        }finally{pixels.recycle();}
    }
    static void exportForRelay(Activity a,String account,String thread,String localId,Guard guard,PayloadListener callback){
        main();if(!current(a,guard))return;
        if(!LocalPhotoScope.valid(account,thread)||!LocalPhotoScope.photoKey(localId)){
            callback.onPayload(null,"这张照片不属于当前会话。");return;
        }
        IO.execute(()->{
            byte[] result=null;String problem=null;
            try{
                if(!activeFromWorker(a,()->current(a,guard)))return;
                File file=LocalPhotoScope.child(LocalPhotoScope.path(root(a),account,thread),localId+".jpg");
                Bitmap photo=decodeJpeg(fileBytes(file,EXPORT_MAX),EXPORT_MAX);
                try{result=relayEncode(photo);}finally{photo.recycle();}
            }catch(PhotoError e){problem=e.getMessage();}
            catch(Exception|OutOfMemoryError e){problem="未能准备聊天照片。";}
            final byte[] jpeg=result;final String error=problem;
            a.runOnUiThread(()->{if(current(a,guard))callback.onPayload(jpeg,error);});
        });
    }
    private static void fsyncDirectory(File dir) throws Exception{
        FileDescriptor fd=Os.open(dir.getPath(),OsConstants.O_RDONLY|OsConstants.O_CLOEXEC,0);
        try{
            if(!OsConstants.S_ISDIR(Os.fstat(fd).st_mode))throw new IOException("Expected receive directory");
            Os.fsync(fd);
        }finally{Os.close(fd);}
    }
    private static void syncReceivePath(File base,File scope,File dir) throws Exception{
        fsyncDirectory(dir);fsyncDirectory(scope);fsyncDirectory(scope.getParentFile());
        fsyncDirectory(base);fsyncDirectory(base.getParentFile());
    }
    static void storeReceived(Activity a,String account,String thread,String attachmentId,byte[] jpeg,Guard guard,Listener callback){
        main();if(!current(a,guard))return;
        String id=receivedId(attachmentId);
        if(id==null||!LocalPhotoScope.valid(account,thread)||jpeg==null||jpeg.length<4||jpeg.length>1048576){
            callback.onPhoto(null,"聊天照片编号或大小不受支持。");return;
        }
        byte[] bytes=jpeg.clone();
        IO.execute(()->{
            File temp=null;String saved=null,error=null;
            try{
                if(!activeFromWorker(a,()->current(a,guard)))return;
                String stable=id.substring(3),incoming=sha256(bytes);
                File base=root(a),scope=LocalPhotoScope.path(base,account,thread),dir=LocalPhotoScope.child(scope,RX);
                File previous=receivedFile(dir,stable);
                if(previous!=null){
                    String name=previous.getName();
                    if(!incoming.equals(name.substring(33,97))||!sha256(fileBytes(previous,RELAY_MAX)).equals(name.substring(98,162)))
                        throw new PhotoError("收到的照片与本机记录不一致，未覆盖原照片。");
                    syncReceivePath(base,scope,dir);
                }else{
                    Bitmap decoded=decodeJpeg(bytes,1048576);
                    byte[] stored;
                    try{stored=relayEncode(decoded);}finally{decoded.recycle();}
                    long[] space=usage(base);
                    if(space[0]>=COUNT_MAX||space[1]+stored.length>TOTAL_MAX)
                        throw new PhotoError("本机照片空间不足，暂未接收。");
                    if(!activeFromWorker(a,()->current(a,guard)))return;
                    if(!dir.isDirectory()&&!dir.mkdirs())throw new IOException("Cannot create receive directory");
                    temp=LocalPhotoScope.child(dir,UUID.randomUUID().toString().replace("-","")+".tmp");
                    if(!temp.createNewFile())throw new IOException("Duplicate temp photo ID");
                    try(FileOutputStream out=new FileOutputStream(temp)){
                        out.write(stored);out.getFD().sync();
                    }
                    if(!activeFromWorker(a,()->current(a,guard)))return;
                    File file=LocalPhotoScope.child(dir,stable+"-"+incoming+"-"+sha256(stored)+".jpg");
                    if(file.exists()||!temp.renameTo(file))throw new IOException("Cannot move received photo into place");
                    syncReceivePath(base,scope,dir);
                }
                saved=id;
            }catch(PhotoError e){error=e.getMessage();}
            catch(Exception|OutOfMemoryError e){error="未能可靠保存聊天照片，暂未确认接收。";}
            finally{if(temp!=null)temp.delete();}
            String value=saved,failure=error;
            a.runOnUiThread(()->{if(current(a,guard))callback.onPhoto(value,failure);});
        });
    }
    private static boolean activeFromWorker(Activity a,Guard job) throws Exception{
        FutureTask<Boolean> check=new FutureTask<>(job::active);
        a.runOnUiThread(check);
        return check.get(4,TimeUnit.SECONDS);
    }
    private static void save(Activity a,String account,String thread,Guard guard,Listener callback,Uri uri){
        File temp=null;String savedId=null,error=null;
        try{
            if(!activeFromWorker(a,()->current(a,guard)))return;
            File base=root(a);
            long[] space=usage(base);
            if(space[0]>=COUNT_MAX||space[1]>=TOTAL_MAX)throw new PhotoError("本机照片已达上限，请先删除一些本机副本。");
            Bitmap image=normalized(read(a.getContentResolver(),uri));
            try{
                if(!activeFromWorker(a,()->current(a,guard)))return;
                File dir=LocalPhotoScope.path(base,account,thread);
                if(!dir.isDirectory()&&!dir.mkdirs())throw new PhotoError("无法创建本机会话照片目录。");
                String id=UUID.randomUUID().toString().replace("-","");
                temp=LocalPhotoScope.child(dir,id+".tmp");
                if(!temp.createNewFile())throw new IOException("Duplicate photo ID");
                try(FileOutputStream out=new FileOutputStream(temp)){
                    if(!image.compress(Bitmap.CompressFormat.JPEG,86,out))throw new PhotoError("保存照片失败，请换一张。");
                    out.getFD().sync();
                }
                if(temp.length()<=0||temp.length()>EXPORT_MAX||space[1]+temp.length()>TOTAL_MAX)
                    throw new PhotoError("本机照片空间不足，请先删除一些本机副本。");
                if(!activeFromWorker(a,()->current(a,guard)))return;
                File target=LocalPhotoScope.child(dir,id+".jpg");
                if(target.exists()||!temp.renameTo(target))throw new PhotoError("未能保存本机照片。");
                savedId=id;
            }finally{image.recycle();}
        }catch(PhotoError e){error=e.getMessage();}
        catch(Exception|OutOfMemoryError e){error="未能保存本机照片，请换一张再试。";}
        finally{if(temp!=null)temp.delete();}
        final String id=savedId,reason=error;
        a.runOnUiThread(()->{if(current(a,guard))callback.onPhoto(id,reason);});
    }
}
