// Build-interface stubs only; never package these classes.
package com.dubaocheng.toolkit;
import android.app.Activity;
import java.io.File;
import java.io.IOException;
class MainActivity extends Activity {}
class AppUpdates {boolean backgroundReady(UpdateAsset a,File f){return false;} void check(boolean manual){} }
class UpdateAsset {
 final long code,size;
 final String version,url,sha;
 UpdateAsset(long code,String version,String url,String sha,long size) throws IOException {
   this.code=code;this.version=version;this.url=url;this.sha=sha;this.size=size;
 }
 static boolean allowed(String version,String url){return false;}
 interface Progress {boolean report(long bytes);}
 void verify(File f,Progress p)throws Exception{}
}
