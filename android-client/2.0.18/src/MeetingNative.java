package com.dubaocheng.toolkit;
import android.app.Activity;
import android.content.*;
import android.net.Uri;
import android.os.*;
import android.view.*;
import android.webkit.*;
import android.widget.*;
import java.io.*;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.lang.ref.WeakReference;
import java.util.Arrays;
import java.util.HashSet;
import java.util.concurrent.*;
import javax.net.ssl.HttpsURLConnection;
import org.json.JSONObject;

/** Reuses the shipped meeting-minutes UI without giving its WebView the authentication cookie. */
final class MeetingNative {
    private static final String LOCAL="https://appassets.androidplatform.net";
    private static final String ORIGIN="https://dubaocheng.com";
    private static final int PICK=31742, SAVE=31743;
    private static final HashSet<String> LOCAL_FILES=new HashSet<>(Arrays.asList("meeting-minutes.html","meeting-minutes.css","meeting-minutes.js","meeting-bridge.js","wallet-balance.mjs","site-theme.js","site-theme.css"));
    private static final ThreadPoolExecutor WORK=new ThreadPoolExecutor(1,1,15,TimeUnit.SECONDS,new ArrayBlockingQueue<>(6));
    private static WeakReference<MeetingNative> active=new WeakReference<>(null);
    private final MainActivity a;
    private final String owner;
    private final long epoch;
    private final WebView page;
    private ValueCallback<Uri[]> chooser;
    private String pendingDownload;

    static void add(MainActivity a,LinearLayout list){
        TextView btn=a.button("转写会议纪要  ›",0xffffec97,()->open(a));
        LinearLayout.LayoutParams lp=new LinearLayout.LayoutParams(-1,-2);lp.topMargin=a.dp(7);
        list.addView(btn,lp);
    }
    private static void open(MainActivity a){
        if(!a.loggedIn()){a.toast("请先在「我」登录，再打开转写会议纪要。");return;}
        close(a);MeetingNative w=new MeetingNative(a);
        active=new WeakReference<>(w);
        LinearLayout outer=a.column();
        outer.addView(a.titled("转写会议纪要",null,null));
        outer.addView(w.page,new LinearLayout.LayoutParams(-1,0,1));a.showDetail(outer);
        w.page.loadUrl(LOCAL+"/meeting-minutes.html");
    }
    static void close(MainActivity a){
        MeetingNative m=active.get();if(m==null||m.a!=a)return;
        active.clear();
        if(m.chooser!=null){m.chooser.onReceiveValue(null);m.chooser=null;}
        m.pendingDownload=null;m.page.stopLoading();m.page.removeJavascriptInterface("NativeMinutes");
        if(m.page.getParent() instanceof ViewGroup)((ViewGroup)m.page.getParent()).removeView(m.page);
        m.page.destroy();
    }
    static boolean result(MainActivity a,int request,int status,Intent data){
        if(request!=PICK&&request!=SAVE)return false;
        MeetingNative m=active.get();if(m==null||m.a!=a||!m.current())return true;
        Uri uri=status==Activity.RESULT_OK&&data!=null?data.getData():null;
        if(request==PICK){
            if(m.chooser!=null){m.chooser.onReceiveValue(uri==null?null:new Uri[]{uri});m.chooser=null;}
        }else{
            String content=m.pendingDownload;m.pendingDownload=null;
            if(uri!=null&&content!=null)m.write(uri,content);
        }
        return true;
    }
    private boolean current(){return active.get()==this&&!a.isDestroyed()&&!a.isFinishing()&&a.loggedIn()&&owner.equals(a.api.username())&&epoch==a.api.subtitleCloudSession();}
    MeetingNative(MainActivity a){
        this.a=a;owner=a.api.username();epoch=a.api.subtitleCloudSession();page=new WebView(a);
        WebSettings settings=page.getSettings();settings.setJavaScriptEnabled(true);settings.setDomStorageEnabled(true);
        settings.setAllowFileAccess(false);settings.setAllowContentAccess(true);settings.setSupportMultipleWindows(false);
        settings.setJavaScriptCanOpenWindowsAutomatically(false);settings.setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);
        settings.setCacheMode(WebSettings.LOAD_NO_CACHE);
        page.addJavascriptInterface(new Bridge(),"NativeMinutes");
        page.setWebViewClient(new WebViewClient(){
            @Override public boolean shouldOverrideUrlLoading(WebView v,WebResourceRequest r){return true;}
            @Override public void onReceivedSslError(WebView v,SslErrorHandler h,android.net.http.SslError e){h.cancel();}
            @Override public WebResourceResponse shouldInterceptRequest(WebView v,WebResourceRequest r){
                Uri u=r.getUrl();String p=u.getPath();
                if("https".equals(u.getScheme())&&"appassets.androidplatform.net".equals(u.getHost())&&u.getPort()==-1
                    &&"GET".equals(r.getMethod())&&p!=null&&p.startsWith("/")&&LOCAL_FILES.contains(p.substring(1))){
                    try{return new WebResourceResponse(p.endsWith(".html")?"text/html":p.endsWith(".css")?"text/css":"text/javascript",
                        "UTF-8",200,"OK",java.util.Collections.singletonMap("Content-Security-Policy","default-src 'none'; script-src 'self'; style-src 'self' 'unsafe-inline'; media-src blob:; img-src 'self' blob: data:; object-src 'none'; base-uri 'none'; frame-src 'none'"),
                        a.getAssets().open("meeting"+p));}catch(IOException ignored){}
                }
                return new WebResourceResponse("text/plain","UTF-8",403,"Forbidden",java.util.Collections.emptyMap(),new ByteArrayInputStream(new byte[0]));
            }
        });
        page.setWebChromeClient(new WebChromeClient(){
            @Override public boolean onShowFileChooser(WebView v,ValueCallback<Uri[]> callback,FileChooserParams params){
                if(!current()){callback.onReceiveValue(null);return true;}
                if(chooser!=null)chooser.onReceiveValue(null);
                chooser=callback;
                Intent pick=new Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("audio/*");
                try{a.startActivityForResult(pick,PICK);}catch(ActivityNotFoundException e){chooser.onReceiveValue(null);chooser=null;}
                return true;
            }
        });
    }
    public final class Bridge {
        @JavascriptInterface public void request(int seq,String path,String method,String rawHeaders,String payload){
            if(!current()||seq<1||path==null||method==null||rawHeaders==null||rawHeaders.length()>6000||payload==null||payload.length()>3750000)return;
            try{WORK.execute(()->{
                int status=0;String body="";
                try{
                    String root=path.split("\\?",2)[0];
                    boolean wallet="/api/cloud-session".equals(root);
                    boolean audio="/api/subtitle-baidu".equals(root);
                    boolean summaries="/api/subtitle-translate".equals(root);
                    String fixed=root+"?billing=precise&price=site_fixed_v1&op=";
                    if(!(wallet&&"PUT".equals(method)&&root.equals(path))&&
                       !((audio||summaries)&&"POST".equals(method)&&(path.equals(fixed+"quote"+(summaries?"&tool=minutes":""))
                        ||path.equals(fixed+"run"+(summaries?"&tool=minutes":""))||path.equals(fixed+"status"+(summaries?"&tool=minutes":"")))))throw new IOException();
                    if(wallet&&!"bowen_account".equals(new JSONObject(payload).optString("action")))throw new IOException();
                    JSONObject headers=new JSONObject(rawHeaders);
                    String session=a.api.subtitleCloudCookie(owner,epoch);if(session==null||!current())throw new IOException();
                    boolean raw=audio&&path.contains("op=run");
                    byte[] data=raw?android.util.Base64.decode(payload,android.util.Base64.DEFAULT):payload.getBytes(StandardCharsets.UTF_8);
                    if(data.length>(raw?2660000:100000))throw new IOException();
                    HttpsURLConnection conn=(HttpsURLConnection)URI.create(ORIGIN+path).toURL().openConnection();
                    try{
                        conn.setInstanceFollowRedirects(false);conn.setConnectTimeout(10000);conn.setReadTimeout(path.contains("op=run")?83000:13500);
                        conn.setRequestMethod(method);conn.setDoOutput(true);conn.setUseCaches(false);
                        conn.setRequestProperty("Cookie","__Host-bowen-cloud="+session);conn.setRequestProperty("Origin",ORIGIN);
                        conn.setRequestProperty("Content-Type",raw?"application/octet-stream":"application/json");
                        for(String h:new String[]{"X-Bowen-Request","X-Bowen-Quote"}){
                            String v=headers.optString(h);if(!v.isEmpty()){if(!v.matches("[A-Za-z0-9_.-]{1,5000}"))throw new IOException();conn.setRequestProperty(h,v);}
                        }
                        conn.setFixedLengthStreamingMode(data.length);
                        if(!current())throw new IOException();
                        try(OutputStream out=conn.getOutputStream()){out.write(data);}
                        status=conn.getResponseCode();
                        try(InputStream in=status<400?conn.getInputStream():conn.getErrorStream()){
                            if(in!=null)body=read(in);
                        }
                    }finally{conn.disconnect();}
                }catch(Exception e){status=0;body="";}
                respond(seq,status,body);
            });}catch(RejectedExecutionException e){respond(seq,429,"{\"error\":\"任务较多，请稍后重试\"}");}
        }
        @JavascriptInterface public void download(String filename,String content){
            if(!current()||!Arrays.asList("会议逐字稿.txt","会议纪要.md","会议纪要.txt").contains(filename)||content==null||content.length()>200000)return;
            a.runOnUiThread(()->{
                if(!current()||pendingDownload!=null)return;pendingDownload=content;
                Intent out=new Intent(Intent.ACTION_CREATE_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("text/plain").putExtra(Intent.EXTRA_TITLE,filename);
                try{a.startActivityForResult(out,SAVE);}catch(ActivityNotFoundException e){pendingDownload=null;a.toast("找不到保存位置。");}
            });
        }
    }
    private void respond(int id,int status,String body){a.runOnUiThread(()->{if(current())page.evaluateJavascript("window.meetingResolved("+id+","+status+","+JSONObject.quote(body)+")",null);});}
    private static String read(InputStream in)throws IOException{
        ByteArrayOutputStream out=new ByteArrayOutputStream();byte[] buf=new byte[4096];for(int n;(n=in.read(buf))!=-1;){
            if(out.size()+n>1048576)throw new IOException();out.write(buf,0,n);
        }return out.toString("UTF-8");
    }
    private void write(Uri uri,String content){
        try{WORK.execute(()->{
            boolean ok=false;try(OutputStream out=a.getContentResolver().openOutputStream(uri,"w")){
                if(out!=null){out.write(content.getBytes(StandardCharsets.UTF_8));ok=true;}
            }catch(IOException ignored){}final boolean done=ok;a.runOnUiThread(()->a.toast(done?"已保存":"保存失败，请重试。"));
        });}catch(RejectedExecutionException e){a.toast("任务较多，请稍后重试保存。");}
    }
}
