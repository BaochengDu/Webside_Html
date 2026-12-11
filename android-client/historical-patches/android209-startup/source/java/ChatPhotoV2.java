package com.dubaocheng.toolkit;

import android.util.AtomicFile;
import android.util.Base64;
import org.json.JSONObject;
import javax.net.ssl.HttpsURLConnection;
import java.io.*;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ArrayBlockingQueue;
import java.util.concurrent.ThreadPoolExecutor;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.RejectedExecutionException;

/** Account-based private JPEG protocol. Requests use the existing same-site session; no key registration or ACK. */
final class ChatPhotoV2 {
    static final String FORMAT="account-private-jpeg-v2";
    private static final String SITE="https://dubaocheng.com",PATH="/api/direct-messages?photo_relay=2";
    private static final int JPEG_MAX=1048576, JSON_MAX=1450000, FLAGS=Base64.URL_SAFE|Base64.NO_WRAP|Base64.NO_PADDING;
    private static final long LIFETIME=86400000L;
    private static final ThreadPoolExecutor IO=new ThreadPoolExecutor(1,2,30L,TimeUnit.SECONDS,
        new ArrayBlockingQueue<>(16));
    private static final Map<String,Long> NEXT=new LinkedHashMap<>();
    private static final Map<String,Integer> NEGATIVE=new LinkedHashMap<String,Integer>(){
        @Override protected boolean removeEldestEntry(Map.Entry<String,Integer> x){return size()>80;}
    };
    private ChatPhotoV2(){}
    interface Done {void finish(String id,String error);}
    private static final class Failure extends IOException {
        final int status;final String kind;
        Failure(int status,String kind){super("Photo request not completed");this.status=status;this.kind=kind;}
    }
    static boolean uuid(String id){return id!=null&&id.matches("(?i)[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}");}
    static byte[] read(InputStream in,int lim)throws IOException{
        byte[] block=new byte[8192];
        try(ByteArrayOutputStream out=new ByteArrayOutputStream()){
            for(int n;(n=in.read(block))!=-1;){
                if(n<1||out.size()+n>lim)throw new IOException("Invalid photo size");
                out.write(block,0,n);
            }
            return out.toByteArray();
        }
    }
    static void requireJpeg(byte[] b)throws IOException{
        if(b.length<4||b.length>JPEG_MAX||(b[0]&255)!=255||(b[1]&255)!=216
           ||(b[b.length-2]&255)!=255||(b[b.length-1]&255)!=217)throw new IOException("Invalid JPEG");
    }
    static boolean receipt(JSONObject r,String id){
        return id.equals(r.optString("attachment"))
            &&("stored".equals(r.optString("relay_status"))||"already_anchored".equals(r.optString("relay_status")));
    }
    private static boolean sameAccount(Api api,String owner,long epoch){
        return api!=null&&owner!=null&&owner.equals(api.username())&&api.subtitleCloudSession()==epoch;
    }
    private static JSONObject call(Api api,String owner,long epoch,String action,JSONObject values)throws Exception{
        if(!sameAccount(api,owner,epoch))throw new Failure(401,"login");
        String token=api.subtitleCloudCookie(owner,epoch);
        byte[] body=new JSONObject().put("action",action).put("args",values).toString().getBytes(StandardCharsets.UTF_8);
        if(body.length>JSON_MAX)throw new Failure(413,"size");
        HttpsURLConnection c=(HttpsURLConnection)URI.create(SITE+PATH).toURL().openConnection();
        try{
            c.setInstanceFollowRedirects(false);c.setConnectTimeout(9000);c.setReadTimeout(14000);c.setUseCaches(false);
            c.setRequestMethod("POST");c.setDoOutput(true);
            c.setRequestProperty("Cookie","__Host-bowen-cloud="+token);c.setRequestProperty("Origin",SITE);
            c.setRequestProperty("Content-Type","application/json");c.setFixedLengthStreamingMode(body.length);
            if(!sameAccount(api,owner,epoch))throw new Failure(401,"login");
            try(OutputStream out=c.getOutputStream()){out.write(body);}
            int status=c.getResponseCode();
            if(status<200||status>=300){
                String code="";
                try(InputStream in=c.getErrorStream()){if(in!=null)code=new JSONObject(new String(read(in,4096),StandardCharsets.UTF_8)).optString("code");}
                catch(Exception ignored){}
                throw new Failure(status,code);
            }
            if(c.getContentLength()>JSON_MAX)throw new Failure(502,"large");
            JSONObject result;
            try(InputStream in=c.getInputStream()){result=new JSONObject(new String(read(in,JSON_MAX),StandardCharsets.UTF_8));}
            if(!sameAccount(api,owner,epoch))throw new Failure(401,"login");
            if(!"ok".equals(result.optString("status")))throw new Failure(502,"wire");
            return result;
        }finally{c.disconnect();}
    }
    private static void cap(Api api,String owner,long epoch)throws Exception{
        JSONObject r=call(api,owner,epoch,"capabilities",new JSONObject());
        if(!Boolean.TRUE.equals(r.opt("enabled"))||r.optInt("version",-1)!=2||!FORMAT.equals(r.optString("protocol")))
            throw new Failure(503,"disabled");
    }
    private static String problem(Exception e){
        if(e instanceof Failure){
            Failure x=(Failure)e;
            if(x.status==401)return "登录已失效，请重新登录。";
            if(x.status==403)return "当前会话不允许传照片。";
            if(x.status==413)return "照片太大，未发送。";
            if(x.status==429)return "发送太频繁或暂存已满，请稍后重试。";
            if("disabled".equals(x.kind))return "多设备聊天照片暂未开放。";
            if(x.status==409)return "发送记录有冲突，请勿重复发送；可在聊天中查看。";
        }
        return "未能确认发送，不要重复选图，可点「＋ → 重试发图」。";
    }
    private static boolean launch(Runnable job){try{IO.execute(job);return true;}catch(RejectedExecutionException e){return false;}}
    private static void reply(MainActivity a,ChatPhotoLocal.Guard g,Done cb,String id,String problem){
        a.runOnUiThread(()->{if(g.active())cb.finish(id,problem);});
    }
    private static boolean activeOnUi(MainActivity a,ChatPhotoLocal.Guard guard){
        java.util.concurrent.FutureTask<Boolean> f=new java.util.concurrent.FutureTask<>(guard::active);
        a.runOnUiThread(f);
        try{return f.get(3,TimeUnit.SECONDS);}catch(Exception e){f.cancel(false);return false;}
    }
    private static File pending(MainActivity a,String owner,String thread)throws IOException{
        File all=LocalPhotoScope.child(a.getNoBackupFilesDir(),"chat-photo-v2");
        File scope=LocalPhotoScope.path(all,owner,thread);
        return LocalPhotoScope.child(scope,"upload.pending");
    }
    private static final Object JOURNAL=new Object();
    private static void prune(File all,long now){
        File[] owners=all.listFiles();if(owners==null)return;
        for(File owner:owners){
            if(!owner.getName().matches("[0-9a-f]{64}"))continue;
            File[] dirs=owner.listFiles();if(dirs==null)continue;
            for(File dir:dirs){
                if(!dir.getName().matches("[0-9a-f]{64}"))continue;
                try{
                    File f=LocalPhotoScope.child(dir,"upload.pending");
                    if(f.exists()&&now-f.lastModified()>=LIFETIME)new AtomicFile(f).delete();
                }catch(IOException ignored){}
            }
        }
    }
    private static int pendingCount(File root){
        int n=0;File[] owners=root.listFiles();if(owners==null)return n;
        for(File o:owners){
            File[] ds=o.listFiles();if(ds==null)continue;
            for(File d:ds)if(new File(d,"upload.pending").isFile()&&++n>=12)return n;
        }return n;
    }
    private static final class Packet {
        final String id;final byte[] img;
        Packet(String id,byte[] img){this.id=id;this.img=img;}
    }
    private static Packet load(File path)throws IOException{
        if(!path.isFile()||System.currentTimeMillis()-path.lastModified()>=LIFETIME)return null;
        try(InputStream in=new AtomicFile(path).openRead()){
            byte[] raw=read(in,JPEG_MAX+36);if(raw.length<=36)throw new IOException("Empty pending photo");
            String id=new String(raw,0,36,StandardCharsets.US_ASCII);if(!uuid(id))throw new IOException("Invalid ID");
            byte[] img=java.util.Arrays.copyOfRange(raw,36,raw.length);requireJpeg(img);return new Packet(id,img);
        }
    }
    private static void stage(File path,Packet packet)throws IOException{
        requireJpeg(packet.img);
        File dir=path.getParentFile();if(!dir.isDirectory()&&!dir.mkdirs())throw new IOException("Private photo folder unavailable");
        AtomicFile target=new AtomicFile(path);
        FileOutputStream stream=target.startWrite();
        try{
            stream.write(packet.id.getBytes(StandardCharsets.US_ASCII));stream.write(packet.img);
            stream.getFD().sync();target.finishWrite(stream);stream=null;
        }finally{if(stream!=null)target.failWrite(stream);}
    }
    static void preflight(MainActivity a,String owner,long epoch,ChatPhotoLocal.Guard g,Done cb){
        if(!launch(()->{try{cap(a.api,owner,epoch);reply(a,g,cb,"ok",null);}catch(Exception e){reply(a,g,cb,null,problem(e));}}))
            reply(a,g,cb,null,"照片服务正忙，请稍后重试。");
    }
    static void send(MainActivity a,String owner,long epoch,String thread,byte[] jpeg,ChatPhotoLocal.Guard g,Done cb){
        final byte[] image=jpeg==null?null:jpeg.clone();
        if(!launch(()->{
            synchronized(JOURNAL){
                try{
                    if(!activeOnUi(a,g)||!sameAccount(a.api,owner,epoch))return;
                    File p=pending(a,owner,thread),all=p.getParentFile().getParentFile().getParentFile();
                    prune(all,System.currentTimeMillis());
                    Packet packet=load(p);
                    if(image!=null){
                        if(packet!=null){reply(a,g,cb,null,"本会话还有一张未确认的图片，请先重试。");return;}
                        if(pendingCount(all)>=12){reply(a,g,cb,null,"本机待确认照片太多，请先完成之前的发送。");return;}
                        packet=new Packet(UUID.randomUUID().toString(),image);
                        stage(p,packet); // This exact UUID and these exact bytes survive a process restart.
                    }
                    if(packet==null){reply(a,g,cb,null,"本会话没有待重试的照片。");return;}
                    if(!activeOnUi(a,g))return;
                    cap(a.api,owner,epoch);
                    if(!activeOnUi(a,g))return;
                    JSONObject r=call(a.api,owner,epoch,"send",new JSONObject().put("thread",thread).put("attachment",packet.id)
                         .put("data",Base64.encodeToString(packet.img,FLAGS)));
                    if(!receipt(r,packet.id))throw new Failure(502,"wire");
                    final Packet done=packet;
                    final byte[] canonical;
                    // V2 strips metadata and re-encodes on the server. Cache only canonical bytes
                    // so a concurrent GET and the send confirmation never bind different JPEGs.
                    if(!activeOnUi(a,g))return;
                    try{canonical=get(a.api,owner,epoch,thread,done.id);}
                    catch(Failure getError){
                        if(getError.status==404&&"already_anchored".equals(r.optString("relay_status"))){
                            forget(p,done.id);
                            reply(a,g,cb,done.id,"服务器已确认原发送记录，照片已不可取回。");return;
                        }
                        reply(a,g,cb,done.id,"照片已发出；本机副本可用「重试发图」补取。");return;
                    }catch(Exception getError){
                        reply(a,g,cb,done.id,"照片已发出；本机副本可用「重试发图」补取。");return;
                    }
                    a.runOnUiThread(()->{
                        if(!g.active())return;
                        ChatPhotoLocal.storeReceived(a,owner,thread,done.id,canonical,g,(stored,problem)->{
                            if(stored==null){cb.finish(done.id,"照片已发出，本机副本未能保存；可重试保存原记录。");return;}
                            launch(()->{synchronized(JOURNAL){forget(p,done.id);}});
                            cb.finish(done.id,null);
                        });
                    });
                }catch(Exception e){reply(a,g,cb,null,problem(e));}
            }
        }))reply(a,g,cb,null,"照片服务正忙，请稍后重试。");
    }
    private static byte[] get(Api api,String owner,long epoch,String thread,String id)throws Exception{
        JSONObject r=call(api,owner,epoch,"get",new JSONObject().put("thread",thread).put("attachment",id));
        if(!id.equals(r.optString("attachment"))||!thread.equals(r.optString("thread"))
             ||!FORMAT.equals(r.optString("protocol"))||!"image/jpeg".equals(r.optString("mime")))throw new IOException("Invalid attachment response");
        String encoded=r.optString("data");if(encoded.length()>1398102||!encoded.matches("[A-Za-z0-9_-]+"))throw new IOException("Invalid photo");
        byte[] b=Base64.decode(encoded,FLAGS);
        if(!encoded.equals(Base64.encodeToString(b,FLAGS)))throw new IOException("Invalid photo encoding");
        requireJpeg(b);
        return b;
    }
    private static void forget(File p,String id){
        try{Packet check=load(p);if(check!=null&&id.equals(check.id))new AtomicFile(p).delete();}
        catch(IOException ignored){}
    }
    static void fetch(MainActivity a,String owner,long epoch,String thread,String id,ChatPhotoLocal.Guard g,Runnable ready){
        if(!uuid(id)||!uuid(thread)||!g.active())return;
        String k=owner+":"+epoch+":"+thread+":"+id;
        long now=android.os.SystemClock.elapsedRealtime();
        synchronized(NEXT){
            if(NEGATIVE.containsKey(k)||NEXT.getOrDefault(k,0L)>now)return;
            if(NEXT.size()>=80){String first=NEXT.keySet().iterator().next();NEXT.remove(first);}
            NEXT.put(k,now+60000L);
        }
        if(!launch(()->{
            try{
                if(!activeOnUi(a,g))return;
                byte[] b=get(a.api,owner,epoch,thread,id);
                a.runOnUiThread(()->{if(g.active())ChatPhotoLocal.storeReceived(a,owner,thread,id,b,g,(saved,error)->{if(saved!=null)ready.run();});});
            }catch(Failure e){if(e.status==404)synchronized(NEXT){NEGATIVE.put(k,e.status);}}
            catch(Exception ignored){}
        }))synchronized(NEXT){NEXT.remove(k);}
    }
}
