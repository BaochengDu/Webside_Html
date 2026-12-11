package com.dubaocheng.toolkit;
import android.Manifest;
import android.app.*;
import android.app.job.*;
import android.content.*;
import android.content.pm.*;
import android.database.Cursor;
import android.net.Uri;
import android.os.*;
import android.widget.*;
import java.io.*;
import java.lang.ref.WeakReference;
import java.util.*;
import java.util.concurrent.*;
import java.util.concurrent.atomic.AtomicLong;

final class UpdateBackground {
 static final int JOB=0x24b52,NOTICE=0x24b53;
 static final String CHANNEL="tongchat_verified_updates";
 static final String OPEN_ACTION="com.dubaocheng.toolkit.OPEN_VERIFIED_UPDATE";
 private static final String STORE="tongchat_background_updates";
 private static final long TTL=48L*60*60*1000;
 private static WeakReference<AppUpdates> owner=new WeakReference<>(null);
 private static final String HELP="即将开始更新，更新如遇到问题请咨询 AI 客服";
 private static final Executor READ=Executors.newSingleThreadExecutor(r->new Thread(r,"tongchat-update-status"));
 private static final AtomicLong VERIFYING=new AtomicLong(-1);
 private static WeakReference<MainActivity> visible=new WeakReference<>(null);
 private static long shown=-1, hidden=-1, failureShown=-1;
 private static int generation;
 private static boolean polling, force;
 private static AlertDialog statusDialog;
 private static ProgressBar progress;
 private static TextView detail;
 private static final Runnable NEXT=()->poll();
 private static final Handler UI=new Handler(Looper.getMainLooper());
 private static SharedPreferences prefs(Context c){return c.getSharedPreferences(STORE,0);}
 private static DownloadManager dm(Context c){return c.getSystemService(DownloadManager.class);}
 private static NotificationManager nm(Context c){return c.getSystemService(NotificationManager.class);}
 private static long code(PackageInfo p){return Build.VERSION.SDK_INT>=28?p.getLongVersionCode():p.versionCode;}
 private static long current(Context c){
   try{return code(c.getPackageManager().getPackageInfo(c.getPackageName(),0));}
   catch(PackageManager.NameNotFoundException e){return Long.MAX_VALUE;}
 }
 static boolean opted(Context c){return prefs(c).getBoolean("auto",false);}
 static void addSetting(MainActivity a,LinearLayout list){
   LinearLayout panel=new LinearLayout(a);panel.setOrientation(LinearLayout.VERTICAL);
   int pad=(int)(14*a.getResources().getDisplayMetrics().density);
   panel.setPadding(pad,pad,pad,pad);
   Switch control=new Switch(a);control.setText("自动后台下载更新");control.setChecked(opted(a));
   TextView sub=new TextView(a);sub.setText("开启后，新版本会在后台下载。可在通知栏或「关于潼Chat → 检查更新」查看进度。校验通过后由你确认安装。");
   panel.addView(control);panel.addView(sub);list.addView(panel);
   control.setOnCheckedChangeListener((b,on)->{
     prefs(a).edit().putBoolean("auto",on).remove("blocked").apply();
     if(on&&Build.VERSION.SDK_INT>=33&&a.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS)!=PackageManager.PERMISSION_GRANTED)
       a.requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS},0x21b9);
   });
 }
 private static final class Record {
    final UpdateAsset asset;final long id,ts;final String name;final boolean ready, failed;
    Record(SharedPreferences p) throws java.io.IOException {
      id=p.getLong("id",p.getLong("failed_id",-1));ts=p.getLong("ts",0);name=p.getString("name","");
      asset=new UpdateAsset(p.getLong("code",0),p.getString("version",""),p.getString("url",""),p.getString("sha",""),p.getLong("size",0));
      ready=p.getBoolean("ready",false);
      failed=p.getLong("id",-1)<=0&&p.getLong("failed_id",-1)>0;
    }
 }
 private static Record record(Context c){
   try{
     SharedPreferences p=prefs(c);
     if(p.getLong("id",-1)<=0&&p.getLong("failed_id",-1)<=0)return null;
     return new Record(p);
   }catch(java.io.IOException|RuntimeException e){return null;}
 }
 private static boolean valid(Context c,Record r){
   if(r==null||r.id<0||r.ts<=0||System.currentTimeMillis()-r.ts>=TTL||!r.name.matches("candidate-[0-9a-f-]{36}\\.apk"))return false;
   try{return r.asset.code>current(c)&&UpdateAsset.allowed(r.asset.version,r.asset.url);}catch(RuntimeException e){return false;}
 }
 private static File saved(Context c,Record r){return new File(new File(c.getCacheDir(),"tongchat-updates"),r.name);}
 static synchronized boolean start(MainActivity a,UpdateAsset asset,boolean automatic){
   if(automatic&&(!opted(a)||prefs(a).getLong("blocked",0)==asset.code))return false;
   if(asset.code<=current(a)||!UpdateAsset.allowed(asset.version,asset.url))return false;
   Record old=record(a);
   if(valid(a,old)&&!old.failed){
     watch(!automatic);return true;
   }
   cleanup(a,old,false);
   long id=-1;
   try {
      DownloadManager manager=dm(a);if(manager==null)return false;
      File external=a.getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS);
      if(external==null||external.getUsableSpace()<asset.size+10_485_760L||a.getCacheDir().getUsableSpace()<asset.size+10_485_760L)return false;
      
      String name="candidate-"+UUID.randomUUID()+".apk";
      DownloadManager.Request req=new DownloadManager.Request(Uri.parse(asset.url))
         .setTitle("潼Chat 更新 "+asset.version).setDescription("安装包下载中，完成后将核验")
         .setMimeType("application/octet-stream").setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE)
         .setDestinationInExternalFilesDir(a,Environment.DIRECTORY_DOWNLOADS,name+".part");
      id=manager.enqueue(req);
      if(id<=0)return false;
      if(!prefs(a).edit().putLong("id",id).putLong("ts",System.currentTimeMillis()).putString("name",name)
         .putLong("code",asset.code).putString("version",asset.version).putString("url",asset.url)
         .putString("sha",asset.sha).putLong("size",asset.size).putBoolean("ready",false).remove("failed_id").commit()){
         manager.remove(id);return false;
      }
      hidden=-1;
      if(visible.get()==a)watch(true);
      return true;
   }catch(RuntimeException e){if(id>0)try{dm(a).remove(id);}catch(RuntimeException ignored){}return false;}
 }
 static void onIntent(AppUpdates u,Intent i){if(u!=null&&i!=null&&OPEN_ACTION.equals(i.getAction()))u.check(true);}
 static boolean onResume(AppUpdates update,MainActivity a,boolean manual){
   try {
     owner=new WeakReference<>(update);
     visible=new WeakReference<>(a);
     Intent i=a.getIntent();
     boolean click=i!=null&&OPEN_ACTION.equals(i.getAction());
     if(click)i.setAction(Intent.ACTION_MAIN);
     Record r=record(a);
     if(r==null)return false;
     // Do not show failed/ready dialogs or run disk checks on the Activity startup stack.
     watch(manual||click);
     return true;
   }catch(RuntimeException ignored){return false;}
 }
 static void onBackground(AppUpdates update){
   if(owner.get()!=update)return;
   ++generation;
   polling=false;
   force=false;
   visible.clear();
   UI.removeCallbacks(NEXT);
   closeStatus();
 }
 private static void watch(boolean explicit){
   if(visible.get()==null)return;
   if(explicit){force=true;hidden=-1;}
   UI.removeCallbacks(NEXT);
   UI.post(NEXT);
 }
 private static void poll(){
   MainActivity a=visible.get();
   if(a==null||a.isFinishing()||a.isDestroyed()||polling)return;
   int tag=generation;
   Context c=a.getApplicationContext();
   polling=true;
   READ.execute(()->{
      Snapshot snapshot=null;
      try{snapshot=read(c);}catch(RuntimeException ignored){}
      final Snapshot result=snapshot;
      UI.post(()->{
        if(tag!=generation)return;
        polling=false;
        try {render(result);}catch(RuntimeException ignored){}
      });
   });
 }
 private static Snapshot read(Context c){
   Record r=record(c);
   if(!valid(c,r)){cleanup(c,r,false);return null;}
   if(r.failed)return new Snapshot(r,DownloadManager.STATUS_FAILED,0);
   if(r.ready){
      if(saved(c,r).isFile())return new Snapshot(r,DownloadManager.STATUS_SUCCESSFUL,r.asset.size);
      fail(c,r,true);
      Record failed=record(c);
      return failed==null?null:new Snapshot(failed,DownloadManager.STATUS_FAILED,0);
   }
   Snapshot s=status(c,r);
   if(s.status==DownloadManager.STATUS_FAILED||s.status==-1){
      // The Job may have completed between the initial read and querying its removed row.
      Record latest=record(c);
      if(latest!=null&&latest.id==r.id&&latest.ready)return new Snapshot(latest,DownloadManager.STATUS_SUCCESSFUL,latest.asset.size);
      fail(c,r,false);
      Record failed=record(c);
      return failed==null?null:new Snapshot(failed,DownloadManager.STATUS_FAILED,0);
   }
   if(s.status==DownloadManager.STATUS_SUCCESSFUL&&VERIFYING.compareAndSet(-1,r.id)){
      // In foreground, don't wait for JobScheduler quotas or delivery of the OEM broadcast.
      new Thread(()->verifyOwned(c,r.id),"tongchat-update-verify-active").start();
   }
   return s;
 }
 private static void render(Snapshot s){
   MainActivity a=visible.get();
   AppUpdates update=owner.get();
   if(a==null||update==null||a.isFinishing()||a.isDestroyed())return;
   boolean explicit=force;
   force=false;
   if(s==null){closeStatus();if(explicit)update.check(true);return;}
   Record r=s.record;
   // A stale foreground read must not open a dialog over a newer job/retry.
   Record live=record(a);
   if(live==null||live.id!=r.id||live.failed!=r.failed||live.ready!=r.ready){watch(explicit);return;}
   if(r.failed){
     closeStatus();
     if(explicit||failureShown!=r.id){
        new AlertDialog.Builder(a).setTitle("更新未完成")
           .setMessage("下载未完成，或安装包未通过校验。请检查网络和可用空间后重试。更新如遇到问题请咨询 AI 客服。")
           .setNegativeButton("稍后",null)
           .setPositiveButton("重试",(d,w)->{
                if(!start(a,r.asset,false))update.retryUpdateDownload(r.asset);
           }).show();
        failureShown=r.id;
     }
     return;
   }
   if(r.ready){
     closeStatus();
     if(explicit||shown!=r.id){if(update.backgroundReady(r.asset,saved(a,r)))shown=r.id;}
     return;
   }
   if(hidden!=r.id)drawProgress(a,s);
   UI.postDelayed(NEXT,1000L);
 }
 private static void closeStatus(){
   AlertDialog old=statusDialog;
   statusDialog=null;progress=null;detail=null;
   if(old!=null&&old.isShowing())old.dismiss();
 }
 private static void drawProgress(MainActivity a,Snapshot s){
   Record r=s.record;
   if(statusDialog==null){
      LinearLayout box=new LinearLayout(a);
      box.setOrientation(LinearLayout.VERTICAL);
      int pad=(int)(24*a.getResources().getDisplayMetrics().density);
      box.setPadding(pad,pad/2,pad,pad/2);
      detail=new TextView(a);
      box.addView(detail);
      progress=new ProgressBar(a,null,android.R.attr.progressBarStyleHorizontal);
      progress.setMax(100);
      box.addView(progress,new LinearLayout.LayoutParams(-1,-2));
      TextView help=new TextView(a);
      help.setPadding(0,pad/2,0,0);
      help.setText(HELP);
      box.addView(help);
      statusDialog=new AlertDialog.Builder(a).setTitle("潼Chat 更新 "+r.asset.version).setView(box)
         .setNegativeButton("转到后台下载",(d,w)->{hidden=r.id;closeStatus();})
         .setOnCancelListener(d->{hidden=r.id;closeStatus();}).show();
      statusDialog.setCanceledOnTouchOutside(false);
   }
   boolean verifying=s.status==DownloadManager.STATUS_SUCCESSFUL;
   progress.setIndeterminate(verifying);
   int percent=UpdateProgress.percent(s.bytes,r.asset.size);
   if(!verifying)progress.setProgress(percent);
   if(verifying)detail.setText("下载完成，正在核验安装包…");
   else if(s.status==DownloadManager.STATUS_PAUSED)detail.setText(UpdateProgress.pauseMessage(s.reason)+" · "+percent+"%");
   else if(s.status==DownloadManager.STATUS_PENDING)detail.setText("等待下载 · "+percent+"%");
   else if(s.status==Snapshot.UNAVAILABLE)detail.setText("正在获取下载进度…");
   else detail.setText(String.format(java.util.Locale.CHINA,"正在下载 %d%%（%.1f / %.1f MB）",percent,s.bytes/1048576.0,r.asset.size/1048576.0));
 }
 static void complete(Context c,long id){
   // The receiver is exported on older Androids. Treat its intent purely as a hint:
   // verify this app's stored ID and query actual DownloadManager state.
   Record r=record(c);
   if(!valid(c,r)||r.id!=id||r.ready||r.failed)return;
   Snapshot s=status(c,r);
   if(s.status==DownloadManager.STATUS_SUCCESSFUL||s.status==DownloadManager.STATUS_FAILED){
      schedule(c,id);
      UI.post(()->watch(false));
   }
 }
 private static void schedule(Context c,long id){
   JobScheduler js=c.getSystemService(JobScheduler.class);
   if(js==null||VERIFYING.get()==id)return;
   try {
      JobInfo existing=js.getPendingJob(JOB);
      if(existing!=null&&existing.getExtras().getLong("id",-1)==id)return;
   }catch(RuntimeException ignored){}
   if(Build.VERSION.SDK_INT>=31)try{
      if(js.schedule(job(c,id).setExpedited(true).build())==JobScheduler.RESULT_SUCCESS)return;
   }catch(RuntimeException ignored){}
   try{js.schedule(job(c,id).setOverrideDeadline(5_000L).build());}catch(RuntimeException ignored){}
 }
 private static JobInfo.Builder job(Context c,long id){
   PersistableBundle p=new PersistableBundle();p.putLong("id",id);
   return new JobInfo.Builder(JOB,new ComponentName(c,UpdateVerifyJob.class)).setExtras(p);
 }
 private static final class Snapshot {
    static final int UNAVAILABLE=-2;
    final Record record;final int status,reason;final long bytes;
    Snapshot(Record r,int s,long b){this(r,s,0,b);}
    Snapshot(Record r,int s,int why,long b){record=r;status=s;reason=why;bytes=UpdateProgress.bytes(b,r.asset.size);}
 }
 private static Snapshot status(Context c,Record r){
   try(Cursor rows=dm(c).query(new DownloadManager.Query().setFilterById(r.id))){
      if(rows==null)return new Snapshot(r,Snapshot.UNAVAILABLE,0);
      if(!rows.moveToFirst())return new Snapshot(r,-1,0);
      return new Snapshot(r,rows.getInt(rows.getColumnIndexOrThrow(DownloadManager.COLUMN_STATUS)),
          rows.getInt(rows.getColumnIndexOrThrow(DownloadManager.COLUMN_REASON)),
          rows.getLong(rows.getColumnIndexOrThrow(DownloadManager.COLUMN_BYTES_DOWNLOADED_SO_FAR)));
   }catch(RuntimeException e){return new Snapshot(r,Snapshot.UNAVAILABLE,0);}
 }
 static void verify(Context c,long id){
   if(id>0&&VERIFYING.compareAndSet(-1,id))verifyOwned(c,id);
 }
 private static void verifyOwned(Context c,long id){
   try{verifyFile(c,id);}finally{VERIFYING.compareAndSet(id,-1);}
 }
 private static void verifyFile(Context c,long id){
   Record r=record(c);if(!valid(c,r)||r.id!=id||r.ready||r.failed)return;
   int status=status(c,r).status;
   if(status==DownloadManager.STATUS_FAILED||status==-1){fail(c,r,false);return;}
   if(status!=DownloadManager.STATUS_SUCCESSFUL)return;
   File dst=saved(c,r),parent=dst.getParentFile(),temp=new File(parent,r.name+UUID.randomUUID()+".tmp.apk");
   try {
     if(!parent.isDirectory()&&!parent.mkdirs())throw new IOException();
     // Only open this app's own persisted DownloadManager ID; never trust a path or URI from the broadcast.
     try(InputStream input=new ParcelFileDescriptor.AutoCloseInputStream(dm(c).openDownloadedFile(id));
         FileOutputStream out=new FileOutputStream(temp)){
        byte[] b=new byte[65536];long count=0;int n;while((n=input.read(b))>=0){if(Thread.currentThread().isInterrupted())return;count+=n;if(count>r.asset.size)throw new IOException();out.write(b,0,n);}
        if(count!=r.asset.size)throw new IOException();out.getFD().sync();
     }
     r.asset.verify(temp,bytes->!Thread.currentThread().isInterrupted());
     checkPackage(c,temp,r.asset);
     if(Thread.currentThread().isInterrupted())return;
     synchronized(UpdateBackground.class){
       Record live=record(c);if(!valid(c,live)||live.id!=id||live.ready||live.failed)return;
       if(!temp.renameTo(dst)||!prefs(c).edit().putBoolean("ready",true).commit())throw new IOException();
     }
     try{dm(c).remove(id);}catch(RuntimeException ignored){}
     notifyFinished(c,true);
     UI.post(()->watch(false));
   }catch(Exception e){if(!Thread.currentThread().isInterrupted())fail(c,r,false);}finally{temp.delete();}
 }
 @SuppressWarnings("deprecation") private static void checkPackage(Context c,File f,UpdateAsset a)throws Exception{
   PackageManager pm=c.getPackageManager();int flags=Build.VERSION.SDK_INT>=28?PackageManager.GET_SIGNING_CERTIFICATES:PackageManager.GET_SIGNATURES;
   PackageInfo ours=pm.getPackageInfo(c.getPackageName(),flags),apk=pm.getPackageArchiveInfo(f.getAbsolutePath(),flags);
   if(apk==null||!c.getPackageName().equals(apk.packageName)||a.code!=code(apk)||a.code<=code(ours)||!a.version.equals(apk.versionName))throw new IOException();
   Signature[] expected=Build.VERSION.SDK_INT>=28?ours.signingInfo.getApkContentsSigners():ours.signatures;
   Signature[] actual=Build.VERSION.SDK_INT>=28?apk.signingInfo.getApkContentsSigners():apk.signatures;
   if(expected==null||expected.length!=1||!Arrays.equals(expected,actual))throw new IOException();
 }
 private static synchronized void fail(Context c,Record r,boolean lostReady){
   Record live=record(c);
   if(live==null||live.id!=r.id||live.failed||(live.ready&&!lostReady))return;
   // Keep release metadata and the failed ID for restart-safe retry, but do not retry
   // automatically against the same failed version unless the user explicitly asks.
   if(!prefs(c).edit().putLong("blocked",r.asset.code).putLong("failed_id",r.id)
       .remove("id").remove("ready").commit())return;
   saved(c,r).delete();
   try{dm(c).remove(r.id);}catch(RuntimeException ignored){}
   notifyFinished(c,false);
   UI.post(()->watch(false));
 }
 private static synchronized void cleanup(Context c,Record r,boolean keepBlock){
   if(r==null||r.id<0)return;
   Record live=record(c);
   if(live==null||live.id!=r.id)return;
   if(r.name.matches("candidate-[0-9a-f-]{36}\\.apk"))saved(c,r).delete();
   try{dm(c).remove(r.id);}catch(RuntimeException ignored){}
   prefs(c).edit().remove("id").remove("failed_id").remove("name").remove("ready").commit();
   if(!keepBlock)try{nm(c).cancel(NOTICE);}catch(RuntimeException ignored){}
 }
 private static void notifyFinished(Context c,boolean success){
   try{
    NotificationManager manager=nm(c);
    if(manager==null||!manager.areNotificationsEnabled()||(Build.VERSION.SDK_INT>=33
      &&c.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS)!=PackageManager.PERMISSION_GRANTED))return;
    if(Build.VERSION.SDK_INT>=26)manager.createNotificationChannel(new NotificationChannel(CHANNEL,"应用更新",NotificationManager.IMPORTANCE_DEFAULT));
    Intent i=new Intent(c,MainActivity.class).setAction(OPEN_ACTION).addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP|Intent.FLAG_ACTIVITY_SINGLE_TOP);
    PendingIntent pi=PendingIntent.getActivity(c,NOTICE,i,PendingIntent.FLAG_UPDATE_CURRENT|PendingIntent.FLAG_IMMUTABLE);
    Notification.Builder n=Build.VERSION.SDK_INT>=26?new Notification.Builder(c,CHANNEL):new Notification.Builder(c);
    manager.notify(NOTICE,n.setContentTitle(success?"潼Chat 安装包已校验":"潼Chat 更新未完成")
        .setContentText(success?"点这里返回潼Chat，确认安装更新。":"请在潼Chat的关于页重试。")
        .setContentIntent(pi).setSmallIcon(android.R.drawable.stat_sys_download_done).setAutoCancel(true).build());
   }catch(RuntimeException ignored){}
 }
}
