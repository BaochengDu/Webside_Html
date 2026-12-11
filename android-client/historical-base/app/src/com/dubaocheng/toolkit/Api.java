package com.dubaocheng.toolkit;

import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.os.Handler;
import android.os.Looper;
import android.util.LruCache;
import android.widget.ImageView;
import java.io.*;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.util.*;
import java.util.concurrent.*;
import javax.net.ssl.HttpsURLConnection;
import org.json.JSONObject;

/** Native HTTPS client. Session tokens never go to the UI, files, caller-provided hosts or logs. */
final class Api {
    static final String SITE="https://dubaocheng.com";
    private static final String AUTH="https://eipesbcwqhprcrgffbih.supabase.co";
    private static final String COOKIE="__Host-bowen-cloud";
    private static final long HOUR=3600000, OFFLINE_MAX=7L*24*HOUR, AVATAR_TTL=24*HOUR;
    private static final int MAX_JSON=1500000, MAX_AVATAR=75000, MAX_AVATARS=320;
    interface Reply { void done(JSONObject data,String error); }
    private interface Task { JSONObject run() throws Exception; }
    static final class Failure extends IOException {
        private static final long serialVersionUID=1L;
        final int status;
        Failure(int status,String message){super(message);this.status=status;}
    }
    private static final class Response {
        final int status;final byte[] bytes;final Map<String,List<String>> headers;
        Response(int status,byte[] bytes,Map<String,List<String>> headers){this.status=status;this.bytes=bytes;this.headers=headers;}
        JSONObject json() throws Exception {
            if(bytes.length==0)return new JSONObject();
            return new JSONObject(new String(bytes,StandardCharsets.UTF_8));
        }
    }
    private static final class Session {
        final String token, refresh, handle;final long until, lastVerified;final JSONObject account;
        Session(String token,String refresh,long until,long lastVerified, JSONObject account){
            this.token=token;this.refresh=refresh;this.until=until;this.lastVerified=lastVerified;this.account=account;
            this.handle=account==null?"":account.optString("username","");
        }
        boolean available(){long now=System.currentTimeMillis();return !handle.isEmpty()&&(until>now||(!refresh.isEmpty()&&lastVerified>now-OFFLINE_MAX));}
    }
    private final ApiVault vault;
    private final Handler main=new Handler(Looper.getMainLooper());
    private final ExecutorService net=Executors.newSingleThreadExecutor();
    private final ExecutorService pictures=Executors.newFixedThreadPool(2);
    private final File avatarRoot;
    private final Map<ImageView,String> bindings=new WeakHashMap<>();
    private final Map<String,Long> tried=new HashMap<>();
    private final LruCache<String,Bitmap> portraits=new LruCache<>(48);
    private volatile Session session;
    private final Object refreshLock=new Object();
    private volatile String publicKey;
    private volatile long generation;
    Api(Context context){
        vault=new ApiVault(context.getApplicationContext());
        avatarRoot=new File(context.getNoBackupFilesDir(),"bowen_v2_avatars");
        JSONObject saved=vault.read();
        if(saved!=null)try{
            JSONObject a=saved.getJSONObject("account");
            Session restored=new Session(checkToken(saved.getString("token")),checkRefresh(saved.optString("refresh","")),
                saved.getLong("until"),saved.getLong("verified"),cleanAccount(a));
            if(restored.available())session=restored;else vault.clear();
        }catch(Exception error){vault.clear();}
    }
    private static String loginError(Exception error){
        if(error instanceof Failure)return error.getMessage();
        return "暂时无法连接，请检查网络后重试。";
    }
    private void submit(Task task,Reply callback){
        net.execute(()->{
            JSONObject data=null;String error=null;
            try{data=task.run();}catch(Exception e){error=loginError(e);}
            if(callback!=null){JSONObject result=data;String problem=error;main.post(()->callback.done(result,problem));}
        });
    }
    void get(String path,Reply done){submit(()->get(path),done);}
    void post(String path,JSONObject payload,Reply done){submit(()->post(path,payload),done);}
    void put(String path,JSONObject payload,Reply done){submit(()->put(path,payload),done);}
    void me(Reply done){submit(this::me,done);}
    void restore(Reply done){
        submit(()->{
            if(!signedIn())return new JSONObject();
            try{return me();}
            catch(Failure e){if(e.status<500)throw e;JSONObject cached=cachedAccount();if(cached!=null)return cached;throw e;}
            catch(IOException e){JSONObject cached=cachedAccount();if(cached!=null)return cached;throw e;}
        },done);
    }
    void login(String account,String password,Reply done){submit(()->login(account,password),done);}
    void logout(Reply done){
        Session prev;
        synchronized(this){prev=session;clearSession();}
        submit(()->{
            if(prev!=null){
                try{site("DELETE","/api/cloud-session",null,prev.token,null,MAX_JSON);}catch(IOException ignored){}
                // Files already isolated by owner; do not erase a newer login of the same account.
                if(!prev.handle.equals(username()))prune(new File(avatarRoot,prev.handle),true);
            }
            return new JSONObject();
        },done);
    }
    JSONObject get(String path) throws Exception{return request("GET",path,null);}
    JSONObject post(String path,JSONObject payload) throws Exception{return request("POST",path,payload);}
    JSONObject put(String path,JSONObject payload) throws Exception{return request("PUT",path,payload);}
    JSONObject cachedAccount(){
        Session s=session;
        if(s==null||!s.available())return null;
        try{return new JSONObject(s.account.toString());}catch(Exception error){return null;}
    }
    String username(){Session s=session;return s!=null&&s.available()?s.handle:"";}
    boolean signedIn(){return !username().isEmpty();}
    JSONObject me() throws Exception {
        Session original=session;
        JSONObject data=request("PUT","/api/cloud-session",new JSONObject().put("action","bowen_account").put("args",new JSONObject()));
        JSONObject profile=cleanAccount(data);
        synchronized(this){
            Session active=session;
            if(original!=null&&active!=null&&active.handle.equals(original.handle)&&active.handle.equals(profile.optString("username")))
                save(new Session(active.token,active.refresh,active.until,System.currentTimeMillis(),profile));
        }
        return profile;
    }
    JSONObject login(String identifier,String password) throws Exception {
        if(identifier==null||password==null||password.isEmpty()||password.getBytes(StandardCharsets.UTF_8).length>256)
            throw new Failure(400,"请填写账号和密码。");
        String id=identifier.trim();
        long start=generation;
        Session incoming;
        if(id.contains("@")&&!id.startsWith("@")){
            if(id.length()>254||!id.matches("[^@\\s]+@[^@\\s]+"))throw new Failure(400,"请输入有效的邮箱。");
            Response result=auth("POST","/auth/v1/token?grant_type=password",new JSONObject().put("email",id).put("password",password),null);
            if(result.status==400||result.status==401)throw new Failure(401,"邮箱或密码不正确，或邮箱尚未验证。");
            if(result.status==429)throw new Failure(429,"尝试次数过多，请稍后再试。");
            checked(result);
            JSONObject auth=result.json();
            JSONObject user=auth.optJSONObject("user");
            if(user==null||user.isNull("email_confirmed_at")||user.optString("email_confirmed_at").isEmpty())throw new Failure(401,"请先完成邮箱验证。");
            String token=checkToken(auth.optString("access_token"));
            String refresh=checkRefresh(auth.optString("refresh_token"));
            exchange(token);
            incoming=new Session(token,refresh,expiry(auth.optLong("expires_in",3600)),0,null);
        }else{
            id=id.replaceFirst("^@","").toLowerCase(Locale.ROOT);
            if(!handle(id))throw new Failure(400,"请填写账号 ID 或邮箱。");
            Response result=site("POST","/api/account-login",new JSONObject().put("username",id).put("password",password),null,null,MAX_JSON);
            checked(result);
            incoming=cookieSession(result);
        }
        JSONObject data=readAccount(incoming.token);
        long now=System.currentTimeMillis();
        synchronized(this){
            if(start!=generation)throw new Failure(409,"登录已取消，请重新操作。");
            generation++;
            save(new Session(incoming.token,incoming.refresh,incoming.until,now,data));
        }
        return data;
    }
    private JSONObject readAccount(String token) throws Exception{
        Response r=site("PUT","/api/cloud-session",new JSONObject().put("action","bowen_account").put("args",new JSONObject()),token,null,MAX_JSON);
        checked(r);return cleanAccount(r.json());
    }
    private void exchange(String token) throws Exception{
        checked(site("POST","/api/cloud-session",null,null,token,MAX_JSON));
    }
    private static JSONObject cleanAccount(JSONObject raw) throws Exception {
        String user=raw.optString("username"), name=raw.optString("nickname");
        if(!handle(user)||name.isEmpty()||name.length()>200)throw new Failure(503,"账号资料暂时无法读取。");
        return new JSONObject().put("username",user).put("nickname",name).put("role",raw.optString("role","user"))
            .put("member",raw.optBoolean("member")).put("permanent_member",raw.optBoolean("permanent_member"))
            .put("balance_cents",raw.optLong("balance_cents"));
    }
    private synchronized void save(Session s){
        session=s;
        try{vault.write(new JSONObject().put("account",s.account).put("token",s.token).put("refresh",s.refresh)
            .put("until",s.until).put("verified",s.lastVerified));}
        catch(Exception e){vault.clear();}
    }
    private synchronized void clearSession(){generation++;session=null;vault.clear();portraits.evictAll();}
    private Session current(boolean force) throws Exception{
        synchronized(refreshLock){
            Session s=session;
            if(s==null)return null;
            long now=System.currentTimeMillis();
            if(!force&&s.until>now+(s.refresh.isEmpty()?0:30000))return s;
            if(s.refresh.isEmpty()||!s.available()){
                synchronized(this){if(session==s)clearSession();}
                throw new Failure(401,"登录已过期，请重新登录。");
            }
            Response refreshed=auth("POST","/auth/v1/token?grant_type=refresh_token",new JSONObject().put("refresh_token",s.refresh),null);
            if(refreshed.status==400||refreshed.status==401||refreshed.status==403){
                synchronized(this){if(session==s)clearSession();}
                throw new Failure(401,"登录已过期，请重新登录。");
            }
            checked(refreshed);
            JSONObject data=refreshed.json();
            String token=checkToken(data.optString("access_token"));
            String refresh=checkRefresh(data.optString("refresh_token",s.refresh));
            // Save rotated token before any further network operation.
            Session next=new Session(token,refresh,expiry(data.optLong("expires_in",3600)),now,s.account);
            synchronized(this){
                if(session!=s)throw new Failure(401,"账号已切换，请重试。");
                save(next);
            }
            return next;
        }
    }
    private JSONObject request(String method,String path,JSONObject payload) throws Exception{
        requirePath(path);
        long requestGeneration=generation;
        Session s=current(false);
        Response r=site(method,path,payload,s==null?null:s.token,null,MAX_JSON);
        if(r.status==401&&s!=null&&needsAuth(path)){
            synchronized(this){if(requestGeneration!=generation)throw new Failure(401,"账号已切换，请重试。");}
            // A verified auth 401 means the server rejected this request before applying it.
            s=current(true);
            if(s!=null)r=site(method,path,payload,s.token,null,MAX_JSON);
            if(r.status==401)synchronized(this){if(requestGeneration==generation)clearSession();}
        }
        if(requestGeneration!=generation)throw new Failure(401,"账号已切换，请重试。");
        checked(r);return r.json();
    }
    private static boolean needsAuth(String path){
        return path.startsWith("/api/cloud-session")||path.startsWith("/api/direct-messages")||path.startsWith("/api/social-profile")||path.startsWith("/api/user-avatar");
    }
    private static boolean handle(String value){return value!=null&&value.matches("[a-z0-9_]{3,32}");}
    private static String checkToken(String raw) throws Failure{
        if(raw==null||raw.length()>3800||!raw.matches("[-.A-Za-z0-9_]+"))throw new Failure(503,"登录响应不完整，请稍后重试。");
        return raw;
    }
    private static String checkRefresh(String raw) throws Failure{
        if(raw==null||raw.length()>2048||(!raw.isEmpty()&&!raw.matches("[-.A-Za-z0-9_]+")))throw new Failure(503,"登录响应不完整，请稍后重试。");
        return raw;
    }
    private static long expiry(long seconds){return System.currentTimeMillis()+1000*Math.max(1,Math.min(3600,seconds));}
    private static Session cookieSession(Response r) throws Exception{
        for(Map.Entry<String,List<String>> h:r.headers.entrySet())if("set-cookie".equalsIgnoreCase(h.getKey()))for(String v:h.getValue()){
            String[] sections=v.split(";");
            if(sections.length==0||!sections[0].startsWith(COOKIE+"="))continue;
            int age=3600;boolean secure=false,root=false,domain=false;
            for(String raw:sections){String t=raw.trim();
                if("secure".equalsIgnoreCase(t))secure=true;
                if("path=/".equalsIgnoreCase(t))root=true;
                if(t.regionMatches(true,0,"domain=",0,7))domain=true;
                if(t.regionMatches(true,0,"max-age=",0,8))age=Integer.parseInt(t.substring(8));
            }
            if(!secure||!root||domain||age<=0)break;
            return new Session(checkToken(sections[0].substring(COOKIE.length()+1)),"",expiry(age),0,null);
        }
        throw new Failure(503,"没有收到登录会话，请稍后重试。");
    }
    private String key() throws Exception{
        String cached=publicKey;if(cached!=null)return cached;
        Response r=site("GET","/api/account-config",null,null,null,MAX_JSON);
        checked(r);JSONObject c=r.json();
        String key=c.optString("key");
        if(!AUTH.equals(c.optString("host"))||!key.matches("[-.A-Za-z0-9_]{1,3800}"))
            throw new Failure(503,"邮箱登录暂不可用。");
        publicKey=key;return key;
    }
    private Response auth(String method,String path,JSONObject body,String token) throws Exception{
        Map<String,String> headers=new HashMap<>();
        headers.put("apikey",key());
        if(token!=null)headers.put("Authorization","Bearer "+token);
        return fetch(method,AUTH,path,body,headers,MAX_JSON);
    }
    private Response site(String method,String path,JSONObject body,String cookieToken,String bearer,int max) throws IOException{
        Map<String,String> headers=new HashMap<>();
        if(cookieToken!=null)headers.put("Cookie",COOKIE+"="+cookieToken);
        if(bearer!=null)headers.put("Authorization","Bearer "+bearer);
        if(!"GET".equals(method))headers.put("Origin",SITE);
        return fetch(method,SITE,path,body,headers,max);
    }
    private static void requirePath(String p) throws Failure{
        if(p==null||p.length()>1700||!p.matches("/api/[A-Za-z0-9_-]+(?:\\?[^#\\p{Cntrl} ]+)?"))
            throw new Failure(400,"请求地址无效。");
    }
    private static Response fetch(String method,String base,String path,JSONObject body,Map<String,String> headers,int max) throws IOException{
        if(SITE.equals(base))requirePath(path);
        try{
            URI uri=URI.create(base+path);
            if(!"https".equals(uri.getScheme())||uri.getUserInfo()!=null||uri.getPort()!=-1||
                !base.equals("https://"+uri.getHost())||uri.getFragment()!=null)throw new Failure(400,"请求地址无效。");
            HttpsURLConnection c=(HttpsURLConnection)uri.toURL().openConnection();
            c.setInstanceFollowRedirects(false);c.setConnectTimeout(9500);c.setReadTimeout(26000);c.setUseCaches(false);
            c.setRequestMethod(method);
            c.setRequestProperty("Cache-Control","no-store");
            for(Map.Entry<String,String> h:headers.entrySet())c.setRequestProperty(h.getKey(),h.getValue());
            try{
                if(body!=null){
                    byte[] data=body.toString().getBytes(StandardCharsets.UTF_8);
                    if(data.length>MAX_JSON)throw new Failure(413,"数据太大，无法发送。");
                    c.setDoOutput(true);c.setFixedLengthStreamingMode(data.length);
                    c.setRequestProperty("Content-Type","application/json; charset=utf-8");
                    try(OutputStream out=c.getOutputStream()){out.write(data);}
                }
                int code=c.getResponseCode();
                // Do not follow any Location, including redirects to a different host.
                if(code>=300&&code<400)throw new Failure(503,"服务器地址返回了跳转，未继续请求。");
                int declared=c.getContentLength();
                if(declared>max)throw new Failure(503,"服务器响应超出大小限制。");
                InputStream opened=code>=400?c.getErrorStream():c.getInputStream();
                byte[] result=new byte[0];
                if(opened!=null)try(InputStream in=opened; ByteArrayOutputStream out=new ByteArrayOutputStream()){
                    byte[] chunk=new byte[4096];
                    for(int n;(n=in.read(chunk))!=-1;){if(out.size()+n>max)throw new Failure(503,"服务器响应超出大小限制。");out.write(chunk,0,n);}
                    result=out.toByteArray();
                }
                return new Response(code,result,new HashMap<>(c.getHeaderFields()));
            }finally{c.disconnect();}
        }catch(IllegalArgumentException error){throw new Failure(400,"请求地址无效。");}
    }
    private static void checked(Response r) throws Exception {
        if(r.status>=200&&r.status<300)return;
        String message="";
        try{message=r.json().optString("error","");}catch(Exception ignored){}
        if(message.length()>240)message="";
        if(message.isEmpty()){
            if(r.status==401)message="请重新登录。";
            else if(r.status==403)message="当前账号不能进行这项操作。";
            else if(r.status==404)message="暂时找不到这项内容。";
            else if(r.status==429)message="操作太频繁，请稍后重试。";
            else message="操作暂未完成，请稍后重试。";
        }
        throw new Failure(r.status,message);
    }
    void avatar(String user,ImageView view){avatar(view,user);}
    void avatar(ImageView view,String user){
        Session owner=session;
        if(view==null||!handle(user)||owner==null||!owner.available())return;
        long stamp=generation;
        String key=owner.handle+"/"+user;
        bindings.put(view,key);
        Bitmap hit=portraits.get(key);if(hit!=null)view.setImageBitmap(hit);
        pictures.execute(()->{
            if(stamp!=generation)return;
            File dir=new File(avatarRoot,owner.handle), file=new File(dir,user+".jpg");
            Bitmap bitmap=portraits.get(key);
            if(bitmap==null&&file.isFile()&&file.length()>=4&&file.length()<=MAX_AVATAR){
                bitmap=BitmapFactory.decodeFile(file.getPath());
                if(bitmap!=null)portraits.put(key,bitmap);
            }
            if(bitmap!=null)applyPortrait(view,key,bitmap,stamp);
            synchronized(tried){
                Long prior=tried.get(key);
                if(file.isFile()&&file.lastModified()>System.currentTimeMillis()-AVATAR_TTL||prior!=null&&prior>System.currentTimeMillis()-300000)return;
                if(tried.size()>640)tried.clear();
                tried.put(key,System.currentTimeMillis());
            }
            try{
                Session active=session;
                if(stamp!=generation||active==null||!owner.handle.equals(active.handle)||active.until<=System.currentTimeMillis())return;
                Response r=site("GET","/api/user-avatar?user="+user,null,active.token,null,MAX_AVATAR);
                if(r.status==404){file.delete();portraits.remove(key);return;}
                if(r.status!=200||r.bytes.length<4||stamp!=generation)return;
                BitmapFactory.Options options=new BitmapFactory.Options();options.inJustDecodeBounds=true;
                BitmapFactory.decodeByteArray(r.bytes,0,r.bytes.length,options);
                if(options.outWidth<8||options.outWidth>512||options.outHeight<8||options.outHeight>512)return;
                bitmap=BitmapFactory.decodeByteArray(r.bytes,0,r.bytes.length);
                if(bitmap==null)return;
                applyPortrait(view,key,bitmap,stamp);
                synchronized(this){
                    if(stamp!=generation)return;
                    portraits.put(key,bitmap);dir.mkdirs();
                    File tmp=File.createTempFile("avatar-",".tmp",dir);
                    try{
                        try(FileOutputStream out=new FileOutputStream(tmp)){out.write(r.bytes);}
                        tmp.renameTo(file);
                    }finally{tmp.delete();}
                    prune(dir,false);
                }
            }catch(Exception ignored){}
        });
    }
    void refreshAvatar(String user){invalidateAvatar(user);}
    void photo(ImageView view,String id){photo(view,id,true);}
    void photo(ImageView view,String id,boolean thumbnail){
        if(view==null||id==null||!id.matches("(?i)[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}"))return;
        final long stamp=generation;
        final String path="/api/friend-media?photo="+id+(thumbnail?"&thumb=1":"");
        bindings.put(view,path);
        pictures.execute(()->{
            if(stamp!=generation)return;
            try{
                Session owner=session;
                String token=owner!=null&&owner.until>System.currentTimeMillis()?owner.token:null;
                Response r=site("GET",path,null,token,null,1800000);
                if(r.status!=200||stamp!=generation)return;
                BitmapFactory.Options options=new BitmapFactory.Options();
                options.inJustDecodeBounds=true;
                BitmapFactory.decodeByteArray(r.bytes,0,r.bytes.length,options);
                if(options.outWidth<8||options.outHeight<8||(long)options.outWidth*options.outHeight>6000000)return;
                options.inJustDecodeBounds=false;
                if(thumbnail&&Math.max(options.outHeight,options.outWidth)>960)options.inSampleSize=2;
                Bitmap image=BitmapFactory.decodeByteArray(r.bytes,0,r.bytes.length,options);
                if(image!=null)main.post(()->{if(stamp==generation&&path.equals(bindings.get(view)))view.setImageBitmap(image);});
            }catch(Exception ignored){}
        });
    }
    void invalidateAvatar(String user){
        String owner=username();if(owner.isEmpty()||!handle(user))return;
        String key=owner+"/"+user;
        portraits.remove(key);
        synchronized(tried){tried.remove(key);}
        new File(new File(avatarRoot,owner),user+".jpg").delete();
    }
    private void applyPortrait(ImageView view,String key,Bitmap bmp,long stamp){
        main.post(()->{if(stamp==generation&&signedIn()&&key.equals(bindings.get(view)))view.setImageBitmap(bmp);});
    }
    private static void prune(File dir,boolean all){
        File[] files=dir.listFiles();if(files==null)return;
        Arrays.sort(files,Comparator.comparingLong(File::lastModified));
        for(int i=0;i<files.length-(all?0:MAX_AVATARS);i++)files[i].delete();
        if(all)dir.delete();
    }
}
