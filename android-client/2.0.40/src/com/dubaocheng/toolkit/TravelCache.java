package com.dubaocheng.toolkit;
import android.content.Context;
import android.content.SharedPreferences;
import android.os.Handler;
import android.os.Looper;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import android.util.Base64;
import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;
import java.nio.charset.StandardCharsets;
import java.security.KeyStore;
import java.util.Map;
import org.json.JSONObject;

final class TravelCache {
 static final long TTL=48L*60*60*1000;
 static boolean fresh(long now,long written){return written>0&&written<=now&&now-written<TTL;}
 private static final String ALIAS="tongchat.travel.preview.v1";
 private static boolean sweeping;
 private final SharedPreferences prefs;
 TravelCache(Context c){prefs=c.getSharedPreferences("tc_travel_preview48",0);}
 private static SecretKey key()throws Exception{
  KeyStore s=KeyStore.getInstance("AndroidKeyStore");s.load(null);
  if(!s.containsAlias(ALIAS)){
   KeyGenerator g=KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES,"AndroidKeyStore");
   g.init(new KeyGenParameterSpec.Builder(ALIAS,KeyProperties.PURPOSE_ENCRYPT|KeyProperties.PURPOSE_DECRYPT)
    .setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build());
   return g.generateKey();
  }
  return (SecretKey)s.getKey(ALIAS,null);
 }
 private static long stamp(String raw){try{return Long.parseLong(raw.split(":",2)[0]);}catch(Exception x){return 0;}}
 synchronized void sweep(){
  long n=System.currentTimeMillis();SharedPreferences.Editor e=prefs.edit();
  for(Map.Entry<String,?> x:prefs.getAll().entrySet())
   if(!(x.getValue() instanceof String)||!fresh(n,stamp((String)x.getValue())))e.remove(x.getKey());
  e.apply();
 }
 static synchronized void schedule(Context c){
  if(sweeping)return;
  sweeping=true;
  TravelCache cache=new TravelCache(c.getApplicationContext());
  Handler h=new Handler(Looper.getMainLooper());
  h.post(new Runnable(){public void run(){TravelNative.WORK.execute(cache::sweep);h.postDelayed(this,15*60*1000L);}});
 }
 private static byte[] aad(String scope,String timestamp){return (scope+":"+timestamp).getBytes(StandardCharsets.UTF_8);}
 JSONObject read(String scope){
  sweep();
  try{
   String[] parts=prefs.getString(scope,"").split(":",3);
   if(parts.length!=3||!fresh(System.currentTimeMillis(),stamp(parts[0])))return null;
   Cipher c=Cipher.getInstance("AES/GCM/NoPadding");
   c.init(Cipher.DECRYPT_MODE,key(),new GCMParameterSpec(128,Base64.decode(parts[1],Base64.NO_WRAP)));
   c.updateAAD(aad(scope,parts[0]));
   return new JSONObject(new String(c.doFinal(Base64.decode(parts[2],Base64.NO_WRAP)),StandardCharsets.UTF_8));
  }catch(Exception e){remove(scope);return null;}
 }
 void put(String scope,JSONObject data){
  try{
   String ts=Long.toString(System.currentTimeMillis());
   Cipher c=Cipher.getInstance("AES/GCM/NoPadding");c.init(Cipher.ENCRYPT_MODE,key());c.updateAAD(aad(scope,ts));
   String payload=Base64.encodeToString(c.doFinal(data.toString().getBytes(StandardCharsets.UTF_8)),Base64.NO_WRAP);
   prefs.edit().putString(scope,ts+":"+Base64.encodeToString(c.getIV(),Base64.NO_WRAP)+":"+payload).apply();
  }catch(Exception e){remove(scope);}
 }
 long writtenTime(String scope){return stamp(prefs.getString(scope,""));}
 void remove(String scope){prefs.edit().remove(scope).apply();}
 void trim(String owner, String except){
  SharedPreferences.Editor e=prefs.edit();
  for(String key:prefs.getAll().keySet())if(key.startsWith(owner+":")&&!key.equals(except))e.remove(key);
  e.apply();
 }
}
