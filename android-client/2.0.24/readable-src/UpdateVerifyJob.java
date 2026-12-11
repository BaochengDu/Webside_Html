package com.dubaocheng.toolkit;
import android.app.job.*;
import android.os.*;
public final class UpdateVerifyJob extends JobService {
 private Thread process;
 private long serial;
 @Override public boolean onStartJob(JobParameters p){
   final long gen=++serial;
   process=new Thread(()->{try{UpdateBackground.verify(getApplicationContext(),p.getExtras().getLong("id",-1));}
     finally{new Handler(Looper.getMainLooper()).post(()->{if(serial==gen){process=null;jobFinished(p,false);}});}},"tongchat-update-verify");
   process.start();return true;
 }
 @Override public boolean onStopJob(JobParameters p){++serial;if(process!=null)process.interrupt();process=null;return true;}
}
