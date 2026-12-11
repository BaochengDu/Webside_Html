package com.dubaocheng.toolkit;
import android.app.DownloadManager;
import android.content.*;
public final class UpdateDownloadReceiver extends BroadcastReceiver {
 @Override public void onReceive(Context c,Intent i){
   if(i==null||!DownloadManager.ACTION_DOWNLOAD_COMPLETE.equals(i.getAction()))return;
   UpdateBackground.complete(c,i.getLongExtra(DownloadManager.EXTRA_DOWNLOAD_ID,-1));
 }
}
