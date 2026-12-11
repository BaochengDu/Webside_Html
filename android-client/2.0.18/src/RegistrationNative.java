package com.dubaocheng.toolkit;
import android.net.Uri;
import android.view.ViewGroup;
import android.webkit.*;
import android.widget.LinearLayout;
import java.lang.ref.WeakReference;

/** Official, server-verified registration, and no Android session or bridge exposed to web content. */
final class RegistrationNative {
    private static final String HOST="duyuetong.com";
    private static WeakReference<WebView> live=new WeakReference<>(null);
    static void close(MainActivity a){
        WebView page=live.get();if(page==null||page.getContext()!=a)return;
        live.clear();page.stopLoading();
        if(page.getParent() instanceof ViewGroup)((ViewGroup)page.getParent()).removeView(page);
        page.destroy();
    }
    static void open(MainActivity a){
        close(a);
        LinearLayout outer=a.column();outer.addView(a.titled("注册潼Chat",null,null));
        WebView page=new WebView(a);live=new WeakReference<>(page);
        WebSettings settings=page.getSettings();settings.setJavaScriptEnabled(true);settings.setDomStorageEnabled(true);
        settings.setAllowFileAccess(false);settings.setAllowContentAccess(false);
        settings.setSupportMultipleWindows(false);settings.setJavaScriptCanOpenWindowsAutomatically(false);
        settings.setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);
        page.setWebViewClient(new WebViewClient(){
            @Override public boolean shouldOverrideUrlLoading(WebView view,WebResourceRequest r){
                Uri u=r.getUrl();return !("https".equals(u.getScheme())&&HOST.equals(u.getHost())&&u.getPort()==-1&&"/account.html".equals(u.getPath()));
            }
            @Override public void onReceivedSslError(WebView view,SslErrorHandler h,android.net.http.SslError e){h.cancel();}
        });
        page.setWebChromeClient(new WebChromeClient());
        outer.addView(page,new LinearLayout.LayoutParams(-1,0,1));a.showDetail(outer);
        page.loadUrl("https://"+HOST+"/account.html?view=signup");
    }
}
