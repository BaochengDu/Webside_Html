package com.dubaocheng.toolkit;

import android.app.AlertDialog;
import android.app.PendingIntent;
import android.content.*;
import android.content.pm.*;
import android.net.Uri;
import android.os.*;
import android.provider.Settings;
import android.widget.ProgressBar;
import android.widget.Toast;
import java.io.*;
import java.nio.charset.StandardCharsets;
import java.util.Arrays;
import java.util.UUID;
import javax.net.ssl.HttpsURLConnection;
import org.json.JSONObject;

/** Native update UI. All transfers and package parsing stay off the UI thread. */
final class AppUpdates {
    private static final String PACKAGE="com.dubaocheng.toolkit";
    private final MainActivity activity;
    private boolean foreground=true, checking, manual, busy, permissionRequested;
    private volatile boolean cancel;
    private long lastCheck, lastOffered;
    private int lastPercent;
    private AlertDialog dialog;
    private ProgressBar bar;
    private File ready;
    private UpdateAsset offered;
    private InstallResult result;

    AppUpdates(MainActivity activity) { this.activity=activity; }

    void check(boolean manual) {
        if (!live()) return;
        foreground=true;
        if (busy) { if(result!=null) result.presentConfirmation(); else showProgress(); return; }
        if (ready!=null && ready.isFile()) {
            if(permissionRequested) {
                permissionRequested=false;
                if(Build.VERSION.SDK_INT<26 || activity.getPackageManager().canRequestPackageInstalls()) { install(); return; }
            }
            offerInstall();
            return;
        }
        this.manual|=manual;
        if(checking) return;
        if(!manual && lastCheck!=0 && SystemClock.elapsedRealtime()-lastCheck<300000) return;
        checking=true; lastCheck=SystemClock.elapsedRealtime();
        if(manual) toast("正在检查更新…");
        new Thread(()->{
            UpdateAsset newer=null; boolean ok=false;
            try {
                long current=code(installed());
                for(String origin:UpdateAsset.ORIGINS) {
                    try { newer=release(origin,current); ok=true; break; } catch(Exception ignored) {}
                }
            } catch(Exception ignored) {}
            final boolean success=ok; final UpdateAsset update=newer;
            activity.runOnUiThread(()->{
                checking=false;
                boolean show=AppUpdates.this.manual;
                AppUpdates.this.manual=false;
                if(!live() || !foreground || busy) return;
                if(!success) { if(show) toast("暂时无法检查更新，请稍后再试"); return; }
                if(update==null) { if(show) toast("目前已是最新版"); return; }
                if((show || lastOffered!=update.code) && dialog==null) offerDownload(update);
            });
        },"tongchat-update-check").start();
    }
    private static UpdateAsset release(String origin,long current) throws Exception {
        HttpsURLConnection c=UpdateAsset.connection(origin+"/android-release/toolkit.json","application/json");
        try {
            if(c.getResponseCode()!=200 || c.getContentLengthLong()>UpdateAsset.MAX_METADATA)
                throw new IOException("manifest");
            JSONObject data;
            try(InputStream in=c.getInputStream(); ByteArrayOutputStream out=new ByteArrayOutputStream()) {
                byte[] b=new byte[1024];
                for(int n;(n=in.read(b))!=-1;) {
                    if(out.size()+n>UpdateAsset.MAX_METADATA) throw new IOException("manifest length");
                    out.write(b,0,n);
                }
                data=new JSONObject(new String(out.toByteArray(),StandardCharsets.UTF_8));
            }
            long versionCode=exactLong(data,"versionCode");
            if(versionCode<=0 || versionCode>Integer.MAX_VALUE) throw new IOException("version code");
            if(versionCode<=current) return null;
            String url=data.has("officialUrl")?exactString(data,"officialUrl"):exactString(data,"url");
            return new UpdateAsset(versionCode,exactString(data,"versionName"),url,exactString(data,"sha256"),exactLong(data,"sizeBytes"));
        } finally { c.disconnect(); }
    }
    private static String exactString(JSONObject data,String field) throws Exception {
        Object v=data.get(field);
        if(!(v instanceof String)) throw new IOException("manifest type");
        return (String)v;
    }
    private static long exactLong(JSONObject data,String field) throws Exception {
        Object v=data.get(field);
        if(!(v instanceof Long) && !(v instanceof Integer)) throw new IOException("manifest type");
        return ((Number)v).longValue();
    }
    private boolean live() { return !activity.isDestroyed() && !activity.isFinishing(); }
    void onBackground() { foreground=false; dismiss(); }
    private void dismiss() { AlertDialog d=dialog; dialog=null; bar=null; if(d!=null) d.dismiss(); }
    private void toast(String message) { if(live() && foreground) Toast.makeText(activity,message,Toast.LENGTH_SHORT).show(); }
    private void open(AlertDialog.Builder builder) {
        if(!live() || !foreground || dialog!=null) return;
        AlertDialog d=builder.create();
        dialog=d;
        d.setOnDismissListener(ignored->{ if(dialog==d) {dialog=null; bar=null;} });
        d.show();
    }
    private void offerDownload(UpdateAsset asset) {
        lastOffered=asset.code;
        open(new AlertDialog.Builder(activity)
            .setTitle("发现新版本 "+asset.version)
            .setMessage("从官网在潼Chat内下载更新。下载后由安卓系统提示安装，不用跳转浏览器或卸载旧版。")
            .setNegativeButton("稍后",null)
            .setPositiveButton("立即下载",(d,i)->activity.getWindow().getDecorView().post(()->download(asset))));
    }
    private void showProgress() {
        if(!live() || !foreground || dialog!=null || !busy || ready!=null) return;
        bar=new ProgressBar(activity,null,android.R.attr.progressBarStyleHorizontal);
        bar.setMax(100); bar.setProgress(lastPercent);
        open(new AlertDialog.Builder(activity).setTitle("正在下载更新").setView(bar)
            .setNegativeButton("取消下载",(d,i)->{cancel=true;}).setCancelable(false));
    }
    private void download(UpdateAsset asset) {
        if(!live() || busy) return;
        cancel=false; busy=true; lastPercent=0; offered=asset; showProgress();
        new Thread(()->{
            File file=null; boolean good=false;
            final int[] last={-1};
            try {
                File cache=new File(activity.getCacheDir(),"tongchat-updates");
                if(!cache.isDirectory() && !cache.mkdirs()) throw new IOException("cache");
                for(File old: cache.listFiles()==null?new File[0]:cache.listFiles())
                    if(old.isFile() && System.currentTimeMillis()-old.lastModified()>86400000L) old.delete();
                if(cache.getUsableSpace() < asset.size*2+10*1024*1024) throw new IOException("space");
                file=File.createTempFile("candidate-",".apk",cache);
                asset.fetch(file,count->{
                    int fraction=(int)(count*100/asset.size);
                    if(fraction!=last[0]) {
                        last[0]=fraction;
                        activity.runOnUiThread(()->{lastPercent=fraction;if(bar!=null)bar.setProgress(fraction);});
                    }
                    return !cancel && live();
                });
                checkPackage(file,asset);
                good=!cancel && live();
            } catch(Exception ignored) {}
            if(!good && file!=null) file.delete();
            final File complete=good?file:null;
            activity.runOnUiThread(()->{
                busy=false;
                dismiss();
                if(!live()) {if(complete!=null) complete.delete(); return;}
                if(complete!=null) {ready=complete;offerInstall();return;}
                if(!cancel && foreground) open(new AlertDialog.Builder(activity).setTitle("更新未下载完成")
                    .setMessage("下载中断、安装包校验失败或存储空间不足。没有安装任何文件，请稍后重试。")
                    .setNegativeButton("取消",null).setPositiveButton("重试",(d,i)->activity.getWindow().getDecorView().post(()->download(asset))));
            });
        },"tongchat-update-download").start();
    }
    private void offerInstall() {
        open(new AlertDialog.Builder(activity).setTitle("更新已下载").setMessage("安装包已核验。请在系统窗口确认安装。")
            .setNegativeButton("稍后",null).setPositiveButton("安装更新",(d,i)->activity.getWindow().getDecorView().post(this::install)));
    }
    private PackageInfo installed() throws PackageManager.NameNotFoundException {
        return activity.getPackageManager().getPackageInfo(PACKAGE,signatureFlags());
    }
    @SuppressWarnings("deprecation") private static int signatureFlags() {
        return Build.VERSION.SDK_INT>=28?PackageManager.GET_SIGNING_CERTIFICATES:PackageManager.GET_SIGNATURES;
    }
    @SuppressWarnings("deprecation") private static long code(PackageInfo p) {
        return Build.VERSION.SDK_INT>=28?p.getLongVersionCode():p.versionCode;
    }
    @SuppressWarnings("deprecation") private static Signature[] signers(PackageInfo p) {
        if(Build.VERSION.SDK_INT>=28) return p.signingInfo==null?null:p.signingInfo.getApkContentsSigners();
        return p.signatures;
    }
    private void checkPackage(File file,UpdateAsset asset) throws Exception {
        PackageInfo now=installed();
        PackageInfo downloaded=activity.getPackageManager().getPackageArchiveInfo(file.getAbsolutePath(),signatureFlags());
        Signature[] ours=signers(now);
        if(downloaded==null || !PACKAGE.equals(downloaded.packageName) || asset.code!=code(downloaded)
            || !asset.newer(code(now)) || !asset.version.equals(downloaded.versionName)
            || ours==null || ours.length!=1 || !Arrays.equals(ours,signers(downloaded))) throw new IOException("unexpected package");
    }
    private void install() {
        if(!live() || !foreground || busy || ready==null || !ready.isFile()) return;
        if(Build.VERSION.SDK_INT>=26 && !activity.getPackageManager().canRequestPackageInstalls()) {
            open(new AlertDialog.Builder(activity).setTitle("允许安装更新")
                .setMessage("安卓需要你允许潼Chat安装此来源的应用。打开设置允许后，返回潼Chat继续安装。")
                .setNegativeButton("取消",null).setPositiveButton("打开系统设置",(d,i)->{
                    try { permissionRequested=true; activity.startActivity(new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,Uri.parse("package:"+PACKAGE))); }
                    catch(ActivityNotFoundException e) {permissionRequested=false;toast("未能打开系统设置");}
                }));
            return;
        }
        busy=true;
        final File candidate=ready; final UpdateAsset asset=offered;
        final PackageInstaller installer=activity.getPackageManager().getPackageInstaller();
        final String action=PACKAGE+".INSTALL_RESULT."+UUID.randomUUID();
        final InstallResult receiver=new InstallResult(installer);
        result=receiver;
        try {
            IntentFilter filter=new IntentFilter(action);
            if(Build.VERSION.SDK_INT>=33) activity.registerReceiver(receiver,filter,Context.RECEIVER_NOT_EXPORTED);
            else activity.registerReceiver(receiver,filter);
        } catch(RuntimeException denied) { busy=false;result=null;toast("系统安装器暂不可用");return; }
        new Thread(()->{
            int id=-1;
            try {
                asset.verify(candidate,count->live());
                checkPackage(candidate,asset);
                PackageInstaller.SessionParams params=new PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL);
                params.setAppPackageName(PACKAGE);
                params.setSize(asset.size);
                if(Build.VERSION.SDK_INT>=31) params.setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_REQUIRED);
                id=installer.createSession(params);
                receiver.id=id;
                try(PackageInstaller.Session session=installer.openSession(id)) {
                    try(InputStream in=new FileInputStream(candidate);OutputStream out=session.openWrite("base.apk",0,asset.size)) {
                        byte[] b=new byte[65536];
                        for(int n;(n=in.read(b))!=-1;) out.write(b,0,n);
                        session.fsync(out);
                    }
                    if(!live())throw new IOException("app closed");
                    Intent intent=new Intent(action).setPackage(PACKAGE);
                    PendingIntent status=PendingIntent.getBroadcast(activity,id,intent,Build.VERSION.SDK_INT>=31?PendingIntent.FLAG_MUTABLE:0);
                    session.commit(status.getIntentSender());
                }
            } catch(Exception e) {
                if(id>=0) try { installer.abandonSession(id); } catch(RuntimeException ignored) {}
                activity.runOnUiThread(()->receiver.finish("无法打开系统安装，请重试"));
            }
        },"tongchat-update-install").start();
    }
    private final class InstallResult extends BroadcastReceiver {
        final PackageInstaller installer;
        volatile int id=-1;
        Intent confirmation;
        InstallResult(PackageInstaller installer) {this.installer=installer;}
        @SuppressWarnings("deprecation") @Override public void onReceive(Context ctx,Intent data) {
            if(result!=this || id<0 || id!=data.getIntExtra(PackageInstaller.EXTRA_SESSION_ID,-1)) return;
            int status=data.getIntExtra(PackageInstaller.EXTRA_STATUS,PackageInstaller.STATUS_FAILURE);
            if(status==PackageInstaller.STATUS_PENDING_USER_ACTION) {
                confirmation=data.getParcelableExtra(Intent.EXTRA_INTENT);
                if(confirmation==null) finish("系统未返回安装界面");
                else presentConfirmation();
            } else if(status==PackageInstaller.STATUS_SUCCESS) {
                if(ready!=null) ready.delete();
                ready=null;
                finish(null);
            } else finish(status==PackageInstaller.STATUS_FAILURE_ABORTED ? "已取消安装":"系统未安装更新，请重试");
        }
        void presentConfirmation() {
            if(!foreground || !live() || confirmation==null) return;
            Intent intent=confirmation;
            confirmation=null;
            try {activity.startActivity(intent);}
            catch(RuntimeException e) {
                try {installer.abandonSession(id);} catch(RuntimeException ignored) {}
                finish("无法打开系统安装，请重试");
            }
        }
        void finish(String message) {
            if(result!=this) return;
            try{activity.unregisterReceiver(this);}catch(IllegalArgumentException ignored){}
            result=null;busy=false;
            if(message!=null)toast(message);
        }
    }
}
