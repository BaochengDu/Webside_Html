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

final class UpdateBackground {
 static final int JOB=0x24b52,NOTICE=0x24b53;
 static final String CHANNEL="tongchat_verified_updates";
 static final String OPEN_ACTION="com.dubaocheng.toolkit.OPEN_VERIFIED_UPDATE";
 private static final String STORE="tongchat_background_updates";
 private static final long TTL=48L*60*60*1000;
 private static WeakReference<AppUpdates> owner=new WeakReference<>(null);
 private static long shown=-1;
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
   TextView sub=new TextView(a);sub.setText("开启后，发现新的官网版本会在后台下载。校验通过后提醒你安装，不会自动安装。关闭只影响之后的下载。");
   panel.addView(control);panel.addView(sub);list.addView(panel);
   control.setOnCheckedChangeListener((b,on)->{
     prefs(a).edit().putBoolean("auto",on).remove("blocked").apply();
     if(on&&Build.VERSION.SDK_INT>=33&&a.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS)!=PackageManager.PERMISSION_GRANTED)
       a.requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS},0x21b9);
   });
 }
 private static final class Record {
    final UpdateAsset asset;final long id,ts;final String name;final boolean ready;
    Record(SharedPreferences p) throws java.io.IOException {
      id=p.getLong("id",-1);ts=p.getLong("ts",0);name=p.getString("name","");
      asset=new UpdateAsset(p.getLong("code",0),p.getString("version",""),p.getString("url",""),p.getString("sha",""),p.getLong("size",0));
      ready=p.getBoolean("ready",false);
    }
 }
 private static Record record(Context c){
   try{
     SharedPreferences p=prefs(c);
     if(p.getLong("id",-1)<=0)return null;
     return new Record(p);
   }catch(java.io.IOException|RuntimeException e){return null;}
 }
 private static boolean valid(Context c,Record r){
   if(r==null||r.id<0||r.ts<=0||System.currentTimeMillis()-r.ts>=TTL||!r.name.matches("candidate-[0-9a-f-]{36}\\.apk"))return false;
   try{return r.asset.code>current(c)&&UpdateAsset.allowed(r.asset.version,r.asset.url);}catch(RuntimeException e){return false;}
 }
 private static File saved(Context c,Record r){return new File(new File(c.getCacheDir(),"tongchat-updates"),r.name);}
 private static void message(Context c,String text){Toast.makeText(c,text,Toast.LENGTH_SHORT).show();}
 static synchronized boolean start(MainActivity a,UpdateAsset asset,boolean automatic){
   if(automatic&&(!opted(a)||prefs(a).getLong("blocked",0)==asset.code))return false;
   if(asset.code<=current(a)||!UpdateAsset.allowed(asset.version,asset.url))return false;
   Record old=record(a);
   if(valid(a,old)){if(!automatic)message(a,old.ready?"更新已下载，请在关于页安装。":"更新已在后台下载，可在通知栏查看进度。");return true;}
   cleanup(a,old,false);
   long id=-1;
   try {
      DownloadManager manager=dm(a);if(manager==null)return false;
      File external=a.getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS);
      if(external==null||external.getUsableSpace()<asset.size+10_485_760L||a.getCacheDir().getUsableSpace()<asset.size+10_485_760L)return false;
      boolean notices=Build.VERSION.SDK_INT<33||a.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS)==PackageManager.PERMISSION_GRANTED;
      String name="candidate-"+UUID.randomUUID()+".apk";
      DownloadManager.Request req=new DownloadManager.Request(Uri.parse(asset.url))
         .setTitle("潼Chat 更新 "+asset.version).setDescription("安装包下载中，完成后将核验")
         .setMimeType("application/octet-stream").setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE)
         .setDestinationInExternalFilesDir(a,Environment.DIRECTORY_DOWNLOADS,name+".part");
      id=manager.enqueue(req);
      if(id<=0)return false;
      if(!prefs(a).edit().putLong("id",id).putLong("ts",System.currentTimeMillis()).putString("name",name)
         .putLong("code",asset.code).putString("version",asset.version).putString("url",asset.url)
         .putString("sha",asset.sha).putLong("size",asset.size).putBoolean("ready",false).commit()){
         manager.remove(id);return false;
      }
      message(a,notices?"即将开始更新。可在通知栏查看下载进度。":"已开始后台下载。系统通知未开启，可回到潼Chat查看。");
      trySchedule(a,id,1500L);
      return true;
   }catch(RuntimeException e){if(id>0)try{dm(a).remove(id);}catch(RuntimeException ignored){}return false;}
 }
 static void onIntent(AppUpdates u,Intent i){if(u!=null&&i!=null&&OPEN_ACTION.equals(i.getAction()))u.check(true);}
 static boolean onResume(AppUpdates update,MainActivity a,boolean manual){
   boolean click=OPEN_ACTION.equals(a.getIntent()==null?null:a.getIntent().getAction());
   if(click)a.getIntent().setAction(Intent.ACTION_MAIN);
   Record r=record(a);
   if(!valid(a,r)){cleanup(a,r,false);return false;}
   owner=new WeakReference<>(update);
   if(r.ready&&saved(a,r).isFile()){
      if((manual||click||shown!=r.id)&&update.backgroundReady(r.asset,saved(a,r)))shown=r.id;
      return true;
   }
   if(r.ready){cleanup(a,r,false);return false;}
   if(manual)message(a,"更新已在后台下载，可在通知栏查看进度。");
   trySchedule(a,r.id,0L);
   return true;
 }
 static void complete(Context c,long id){
   Record r=record(c);
   if(valid(c,r)&&r.id==id&&!r.ready&&status(c,id)>=DownloadManager.STATUS_SUCCESSFUL)trySchedule(c,id,0L);
 }
 private static void trySchedule(Context c,long id,long delay){
   JobScheduler js=c.getSystemService(JobScheduler.class);
   if(js==null)return;
   try {
    PersistableBundle p=new PersistableBundle();p.putLong("id",id);
    js.schedule(new JobInfo.Builder(JOB,new ComponentName(c,UpdateVerifyJob.class)).setExtras(p).setMinimumLatency(delay).build());
   }catch(RuntimeException ignored){}
 }
 private static int status(Context c,long id){
   try(Cursor rows=dm(c).query(new DownloadManager.Query().setFilterById(id))){
      return rows!=null&&rows.moveToFirst()?rows.getInt(rows.getColumnIndexOrThrow(DownloadManager.COLUMN_STATUS)):-1;
   }catch(RuntimeException e){return -1;}
 }
 static void verify(Context c,long id){
   Record r=record(c);if(!valid(c,r)||r.id!=id||r.ready)return;
   int status=status(c,id);
   if(status==DownloadManager.STATUS_FAILED||status==-1){fail(c,r);return;}
   if(status!=DownloadManager.STATUS_SUCCESSFUL)return;
   File dst=saved(c,r),parent=dst.getParentFile(),temp=new File(parent,r.name+UUID.randomUUID()+".tmp.apk");
   try {
     if(!parent.isDirectory()&&!parent.mkdirs())throw new IOException();
     // Only open this app's own persisted DownloadManager ID; never trust a path or URI from the broadcast.
     try(InputStream input=new ParcelFileDescriptor.AutoCloseInputStream(dm(c).openDownloadedFile(id));
         FileOutputStream out=new FileOutputStream(temp)){
        byte[] b=new byte[65536];long count=0;int n;while((n=input.read(b))>=0){count+=n;if(count>r.asset.size)throw new IOException();out.write(b,0,n);}
        if(count!=r.asset.size)throw new IOException();out.getFD().sync();
     }
     r.asset.verify(temp,bytes->!Thread.currentThread().isInterrupted());
     checkPackage(c,temp,r.asset);
     if(Thread.currentThread().isInterrupted())return;
     synchronized(UpdateBackground.class){
       Record live=record(c);if(!valid(c,live)||live.id!=id||live.ready)return;
       if(!temp.renameTo(dst)||!prefs(c).edit().putBoolean("ready",true).commit())throw new IOException();
     }
     try{dm(c).remove(id);}catch(RuntimeException ignored){}
     notifyFinished(c,true);
     UI.post(()->{
        AppUpdates update=owner.get();
        if(update!=null&&update.backgroundReady(r.asset,dst))shown=id;
     });
   }catch(Exception e){if(!Thread.currentThread().isInterrupted())fail(c,r);}finally{temp.delete();}
 }
 @SuppressWarnings("deprecation") private static void checkPackage(Context c,File f,UpdateAsset a)throws Exception{
   PackageManager pm=c.getPackageManager();int flags=Build.VERSION.SDK_INT>=28?PackageManager.GET_SIGNING_CERTIFICATES:PackageManager.GET_SIGNATURES;
   PackageInfo ours=pm.getPackageInfo(c.getPackageName(),flags),apk=pm.getPackageArchiveInfo(f.getAbsolutePath(),flags);
   if(apk==null||!c.getPackageName().equals(apk.packageName)||a.code!=code(apk)||a.code<=code(ours)||!a.version.equals(apk.versionName))throw new IOException();
   Signature[] expected=Build.VERSION.SDK_INT>=28?ours.signingInfo.getApkContentsSigners():ours.signatures;
   Signature[] actual=Build.VERSION.SDK_INT>=28?apk.signingInfo.getApkContentsSigners():apk.signatures;
   if(expected==null||expected.length!=1||!Arrays.equals(expected,actual))throw new IOException();
 }
 private static synchronized void fail(Context c,Record r){
   Record live=record(c);
   if(live==null||live.id!=r.id||live.ready)return;
   prefs(c).edit().putLong("blocked",r.asset.code).apply();cleanup(c,r,true);notifyFinished(c,false);
 }
 private static synchronized void cleanup(Context c,Record r,boolean keepBlock){
   if(r==null||r.id<0)return;
   if(r.name.matches("candidate-[0-9a-f-]{36}\\.apk"))saved(c,r).delete();
   try{dm(c).remove(r.id);}catch(RuntimeException ignored){}
   prefs(c).edit().remove("id").remove("name").remove("ready").commit();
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
