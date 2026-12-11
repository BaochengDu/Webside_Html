package com.dubaocheng.toolkit;

import android.app.Activity;
import android.content.ClipData;
import android.content.Intent;
import android.net.Uri;
import android.util.Base64;
import android.webkit.CookieManager;
import android.webkit.SslErrorHandler;
import android.webkit.ValueCallback;
import android.webkit.WebChromeClient;
import android.webkit.WebMessage;
import android.webkit.WebMessagePort;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.Toast;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.io.OutputStream;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.HashSet;
import java.util.Locale;
import java.util.Set;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/** An isolated local-asset renderer, not a browser for the live website. */
final class OfflineTools {
    private static final String HOST="toolkit-assets.bowen.invalid";
    private static final String ORIGIN="https://"+HOST;
    private static final int OPEN=28331, SAVE=28332;
    private static final int MAX_SAVE=240*1024*1024, PART=65536, MAX_PCM=19*16000*2;
    private static final Set<String> PATHS=Collections.unmodifiableSet(new HashSet<>(Arrays.asList(
        "image-tools.html","image-tools.css","image-tools.js","pdf-tools.html","pdf-tools.js",
        "document-scan.html","document-scan.css","document-scan.js","scan-engine.js",
        "games.html","arcade/arcade.css","arcade/play.js","arcade/snake.js","arcade/blocks.js",
        "arcade/bricks.js","arcade/merge.js",
        "video-subtitles.html","subtitle-tools.js","subtitle-tools.css","subtitle-native-asr.js",
        "subtitle-audio.js","subtitle-render.js","site-theme.css","site-theme.js",
        "offline-shell.css","offline-export.js","vendor/pdf-lib-1.17.1.min.js",
        "vendor/subtitle-media/mediabunny.min.mjs",
        "vendor/photo/model-assets.json","vendor/photo/selfie_segmentation.js",
        "vendor/photo/selfie_segmentation_solution_wasm_bin.js")));
    private static OfflineTools session;

    private final MainActivity host;
    private final String entry;
    private final WebView view;
    private final ExecutorService exporter=Executors.newSingleThreadExecutor();
    private final ExecutorService speech=Executors.newSingleThreadExecutor();
    private ValueCallback<Uri[]> input;
    private WebMessagePort exportPort, speechPort;
    private volatile Export export;
    private volatile int activeSpeech;
    private volatile boolean closed;
    private int pageVersion;
    private static final class Export {
        final int id,size;
        int offset;
        boolean writing;
        OutputStream out;
        Export(int id,int size){this.id=id;this.size=size;}
    }

    static WebView open(MainActivity host, String id) {
        final String page;
        switch(id) {
            case "image": page="image-tools.html";break;
            case "pdf": page="pdf-tools.html";break;
            case "scan": page="document-scan.html";break;
            case "games": page="games.html";break;
            case "subtitles": page="video-subtitles.html";break;
            default: throw new IllegalArgumentException("Unknown local tool");
        }
        close();
        session=new OfflineTools(host,page);
        session.view.loadUrl(ORIGIN+"/"+page);
        return session.view;
    }

    static void close() {
        final OfflineTools old=session;session=null;
        if(old==null)return;
        old.closed=true;old.resolveInput(null);old.resetPage();
        old.exporter.shutdown();old.speech.shutdownNow();
        old.view.stopLoading();
        if(old.view.getParent() instanceof android.view.ViewGroup)
            ((android.view.ViewGroup)old.view.getParent()).removeView(old.view);
        old.view.destroy();
    }

    static boolean onActivityResult(MainActivity a,int request,int result,Intent data) {
        if(request!=OPEN&&request!=SAVE)return false;
        OfflineTools x=session;
        if(x!=null&&x.host==a) {
            if(request==OPEN)x.selected(result,data);
            else x.saveSelected(result,data);
        }
        return true;
    }

    private OfflineTools(MainActivity host,String page) {
        this.host=host;entry=page;view=new WebView(host);
        WebSettings cfg=view.getSettings();
        cfg.setJavaScriptEnabled(true);cfg.setDomStorageEnabled(true);cfg.setAllowFileAccess(false);
        cfg.setAllowContentAccess(true);
        if(android.os.Build.VERSION.SDK_INT>=26)cfg.setSafeBrowsingEnabled(false);
        cfg.setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);
        cfg.setSupportMultipleWindows(false);cfg.setJavaScriptCanOpenWindowsAutomatically(false);
        cfg.setUserAgentString(cfg.getUserAgentString()+" BowenOfflineTools/2"+
            (page.equals("video-subtitles.html")?" BowenToolkitNativeASR/1":""));
        CookieManager.getInstance().setAcceptThirdPartyCookies(view,false);
        view.setWebViewClient(new WebViewClient() {
            @Override public boolean shouldOverrideUrlLoading(WebView v,WebResourceRequest request) {
                return !request.isForMainFrame()||!entry.equals(path(request.getUrl()));
            }
            @Override public WebResourceResponse shouldInterceptRequest(WebView v,WebResourceRequest request) {
                String path=path(request.getUrl());
                if(!"GET".equals(request.getMethod())||path==null||!PATHS.contains(path)
                     ||(request.isForMainFrame()&&!entry.equals(path)))return denied();
                try{return new WebResourceResponse(contentType(path),"UTF-8",200,"OK",
                    Collections.singletonMap("X-Content-Type-Options","nosniff"),host.getAssets().open("offline/"+path));}
                catch(IOException ex){return denied();}
            }
            @Override public void onReceivedSslError(WebView v,SslErrorHandler handler,android.net.http.SslError error) {
                handler.cancel();
            }
            @Override public void onPageStarted(WebView v,String url,android.graphics.Bitmap icon) {
                resetPage();
            }
            @Override public void onPageFinished(WebView v,String url) {
                if(closed||!entry.equals(pagePath(url))||!url.equals(v.getUrl())||exportPort!=null)return;
                exportPort=bridge("bowen-offline-export-v1",OfflineTools.this::exportMessage);
                if(entry.equals("video-subtitles.html"))speechPort=bridge("bowen-subtitle-asr-v1",OfflineTools.this::speechMessage);
            }
        });
        view.setWebChromeClient(new WebChromeClient() {
            @Override public void onPermissionRequest(android.webkit.PermissionRequest request){request.deny();}
            @Override public boolean onShowFileChooser(WebView v,ValueCallback<Uri[]> cb,FileChooserParams params) {
                if(closed||v!=view||!entry.equals(pagePath(v.getUrl()))){
                    cb.onReceiveValue(null);return true;
                }
                resolveInput(null);input=cb;
                Intent pick=new Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE)
                    .putExtra(Intent.EXTRA_ALLOW_MULTIPLE,params.getMode()==FileChooserParams.MODE_OPEN_MULTIPLE);
                String[] accepts=params.getAcceptTypes();
                String hint=accepts==null?"":Arrays.toString(accepts).toLowerCase(Locale.ROOT);
                if(hint.contains("video"))pick.setType("video/*");
                else if(hint.contains("image")||hint.contains(".jpg"))pick.setType("image/*");
                else if(hint.contains("pdf"))pick.setType("application/pdf");
                else pick.setType("*/*");
                try{host.startActivityForResult(pick,OPEN);}
                catch(RuntimeException ex){resolveInput(null);toast("无法打开系统文件选择器。");}
                return true;
            }
        });
    }

    private interface Receiver {void receive(String text);}
    private WebMessagePort bridge(String name,Receiver handler) {
        WebMessagePort[] channel=view.createWebMessageChannel();
        int version=pageVersion;
        channel[0].setWebMessageCallback(new WebMessagePort.WebMessageCallback() {
            @Override public void onMessage(WebMessagePort port,WebMessage message){
                if(!closed&&pageVersion==version&&entry.equals(pagePath(view.getUrl())))handler.receive(message.getData());
            }
        });
        view.postWebMessage(new WebMessage(name,new WebMessagePort[]{channel[1]}),Uri.parse(ORIGIN));
        return channel[0];
    }
    private void resetPage() {
        pageVersion++;activeSpeech=0;
        closePort(exportPort);closePort(speechPort);exportPort=null;speechPort=null;
        Export ongoing=export;export=null;
        if(ongoing!=null)exporter.execute(()->closeOutput(ongoing));
    }
    private static void closePort(WebMessagePort port){if(port!=null)try{port.close();}catch(IllegalStateException ignored){}}
    private static void closeOutput(Export j){if(j.out!=null)try{j.out.close();}catch(IOException ignored){}finally{j.out=null;}}
    private static String path(Uri uri) {
        if(uri==null||!"https".equals(uri.getScheme())||!HOST.equals(uri.getHost())||
            uri.getPort()!=-1||uri.getUserInfo()!=null)return null;
        String p=uri.getEncodedPath();
        return p!=null&&p.startsWith("/")?p.substring(1):null;
    }
    private static String pagePath(String url){return url==null?null:path(Uri.parse(url));}
    private static WebResourceResponse denied(){
        return new WebResourceResponse("text/plain","UTF-8",403,"Blocked",
            Collections.emptyMap(),new ByteArrayInputStream(new byte[0]));
    }
    private static String contentType(String p) {
        if(p.endsWith(".js")||p.endsWith(".mjs"))return "text/javascript";
        if(p.endsWith(".css"))return "text/css";
        if(p.endsWith(".json"))return "application/json";
        return "text/html";
    }
    private void toast(String message){Toast.makeText(host,message,Toast.LENGTH_SHORT).show();}
    private void resolveInput(Uri[] selection){
        if(input==null)return;ValueCallback<Uri[]> done=input;input=null;done.onReceiveValue(selection);
    }
    private void selected(int result,Intent data){
        if(result!=Activity.RESULT_OK||data==null){resolveInput(null);return;}
        ArrayList<Uri> list=new ArrayList<>();
        ClipData clip=data.getClipData();
        if(clip!=null)for(int i=0,n=Math.min(clip.getItemCount(),30);i<n;i++)add(list,clip.getItemAt(i).getUri());
        else add(list,data.getData());
        resolveInput(list.isEmpty()?null:list.toArray(new Uri[0]));
    }
    private static void add(ArrayList<Uri> out,Uri uri){
        if(uri!=null&&"content".equals(uri.getScheme()))out.add(uri);
    }

    private static String outputType(String label) {
        int p=label.lastIndexOf('.');
        String ext=p<0?"":label.substring(p+1).toLowerCase(Locale.ROOT);
        switch(ext){
            case "pdf": return "application/pdf";
            case "jpg":case "jpeg":return "image/jpeg";
            case "png":return "image/png";
            case "webp":return "image/webp";
            case "zip":return "application/zip";
            case "mp4":return "video/mp4";
            case "webm":return "video/webm";
            case "srt":case "ass":return "text/plain";
            default:return null;
        }
    }
    private void exportMessage(String message) {
        if(message==null||message.length()>90000)return;
        JSONObject d;try{d=new JSONObject(message);}catch(Exception ex){return;}
        int id=d.optInt("id",-1);if(id<1)return;
        String op=d.optString("op");
        if("save".equals(op)){
            if(export!=null){postExport(id,"busy",-1);return;}
            int size=d.optInt("size",0);
            String name=d.optString("name").replace('\\','_').replaceAll("[/:\\p{Cntrl}]","_").trim();
            if(name.length()>120)name=name.substring(0,96)+name.substring(name.length()-12);
            String type=outputType(name);
            if(size<1||size>MAX_SAVE||type==null){postExport(id,"fail",-1);return;}
            export=new Export(id,size);
            try{host.startActivityForResult(new Intent(Intent.ACTION_CREATE_DOCUMENT)
                .addCategory(Intent.CATEGORY_OPENABLE).setType(type).putExtra(Intent.EXTRA_TITLE,name),SAVE);}
            catch(RuntimeException ex){finish(export,"fail");}
        }else{
            Export job=export;if(job==null||job.id!=id)return;
            if("error".equals(op)){finish(job,"fail");return;}
            if(!"data".equals(op)||job.writing||job.out==null||d.optInt("offset",-1)!=job.offset)return;
            String encoded=d.optString("chunk");if(encoded.length()>88000){finish(job,"fail");return;}
            job.writing=true;
            exporter.execute(()->{
                boolean ok=false;int bytes=0;
                try{
                    byte[] chunk=Base64.decode(encoded,Base64.NO_WRAP);
                    if(chunk.length!=Math.min(PART,job.size-job.offset))throw new IOException();
                    job.out.write(chunk);bytes=chunk.length;
                    if(job.offset+bytes==job.size){job.out.close();job.out=null;}
                    ok=true;
                }catch(IOException|IllegalArgumentException ignored){}
                final boolean success=ok;final int length=bytes;
                host.runOnUiThread(()->{
                    if(closed||export!=job)return;
                    job.writing=false;
                    if(!success){finish(job,"fail");return;}
                    job.offset+=length;
                    if(job.offset==job.size)finish(job,"done");
                    else postExport(job.id,"part",job.offset);
                });
            });
        }
    }
    private void saveSelected(int result,Intent data){
        Export job=export;if(job==null)return;
        Uri uri=data==null?null:data.getData();
        if(result!=Activity.RESULT_OK||uri==null||!"content".equals(uri.getScheme())){finish(job,"cancel");return;}
        exporter.execute(()->{
            try{job.out=host.getContentResolver().openOutputStream(uri,"wt");}
            catch(IOException|RuntimeException ignored){}
            host.runOnUiThread(()->{
                if(!closed&&export==job){
                    if(job.out==null)finish(job,"fail");else postExport(job.id,"part",0);
                }
            });
        });
    }
    private void finish(Export job,String status) {
        if(job==null||export!=job)return;
        export=null;exporter.execute(()->closeOutput(job));postExport(job.id,status,-1);
    }
    private void postExport(int id,String status,int offset) {
        JSONObject d=new JSONObject();
        try{d.put("id",id).put("status",status);if(offset>=0)d.put("offset",offset);}
        catch(Exception ignored){return;}
        post(exportPort,d);
    }
    private void speechMessage(String text){
        if(text==null||text.length()>820000)return;
        JSONObject d;try{d=new JSONObject(text);}catch(Exception ex){return;}
        final int id=d.optInt("id",-1);if(id<1)return;
        String op=d.optString("op");
        if(op.equals("cancel")){if(activeSpeech==id)activeSpeech=0;return;}
        if(op.equals("warm")){sendSpeech(id,true,"");return;}
        if(!op.equals("pcm")||activeSpeech!=0){sendSpeech(id,false,"");return;}
        String payload=d.optString("pcm");
        if(payload.isEmpty()||payload.length()>4*((MAX_PCM+2)/3)){sendSpeech(id,false,"");return;}
        activeSpeech=id;int version=pageVersion;
        speech.execute(()->{
            String value="";boolean success=false;
            try {
                byte[] pcm=Base64.decode(payload,Base64.NO_WRAP);
                if(!closed&&activeSpeech==id&&pcm.length>=4000*2&&pcm.length<=MAX_PCM&&(pcm.length%2==0)){
                    value=LocalSpeech.recognize(host.getAssets(),pcm);
                    success=true;
                }
            }catch(Exception|LinkageError ignored){}
            final String words=value;final boolean ok=success;
            host.runOnUiThread(()->{
                if(closed||version!=pageVersion||activeSpeech!=id)return;
                activeSpeech=0;sendSpeech(id,ok,words);
            });
        });
    }
    private void sendSpeech(int id,boolean valid,String words){
        try{post(speechPort,new JSONObject().put("id",id).put("ok",valid)
            .put("result",new JSONObject().put("text",words).put("times",new JSONArray()).put("tokens",new JSONArray())));}
        catch(Exception ignored){}
    }
    private static void post(WebMessagePort port,JSONObject message){
        if(port!=null)try{port.postMessage(new WebMessage(message.toString()));}
        catch(IllegalStateException ignored){}
    }
}
