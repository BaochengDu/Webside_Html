package com.dubaocheng.toolkit;

import android.content.Context;
import android.content.SharedPreferences;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import android.util.Base64;
import java.nio.charset.StandardCharsets;
import java.security.KeyStore;
import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;
import org.json.JSONObject;

/** Persist private account state encrypted with a non-exportable AndroidKeyStore key. */
final class ApiVault {
    private static final String ALIAS="bowen.toolkit.v2.api.account";
    private static final String KEY="encrypted";
    private final SharedPreferences preferences;
    ApiVault(Context context){preferences=context.getSharedPreferences("bowen_v2_network",Context.MODE_PRIVATE);}
    private SecretKey key(boolean create) throws Exception {
        KeyStore store=KeyStore.getInstance("AndroidKeyStore");
        store.load(null);
        SecretKey found=(SecretKey)store.getKey(ALIAS,null);
        if(found!=null||!create)return found;
        KeyGenerator generator=KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES,"AndroidKeyStore");
        generator.init(new KeyGenParameterSpec.Builder(ALIAS,KeyProperties.PURPOSE_ENCRYPT|KeyProperties.PURPOSE_DECRYPT)
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setRandomizedEncryptionRequired(true).setKeySize(256).build());
        return generator.generateKey();
    }
    synchronized JSONObject read(){
        String encoded=preferences.getString(KEY,null);
        if(encoded==null)return null;
        try{
            String[] parts=encoded.split(":",-1);
            if(parts.length!=2||encoded.length()>140000)throw new IllegalArgumentException();
            byte[] iv=Base64.decode(parts[0],Base64.NO_WRAP);
            SecretKey secret=key(false);
            if(iv.length!=12||secret==null)throw new IllegalArgumentException();
            Cipher cipher=Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(Cipher.DECRYPT_MODE,secret,new GCMParameterSpec(128,iv));
            cipher.updateAAD(ALIAS.getBytes(StandardCharsets.UTF_8));
            return new JSONObject(new String(cipher.doFinal(Base64.decode(parts[1],Base64.NO_WRAP)),StandardCharsets.UTF_8));
        }catch(Exception e){clear();return null;}
    }
    synchronized boolean write(JSONObject json){
        try{
            Cipher cipher=Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(Cipher.ENCRYPT_MODE,key(true));
            cipher.updateAAD(ALIAS.getBytes(StandardCharsets.UTF_8));
            byte[] data=cipher.doFinal(json.toString().getBytes(StandardCharsets.UTF_8));
            if(data.length>100000)throw new IllegalArgumentException();
            String encoded=Base64.encodeToString(cipher.getIV(),Base64.NO_WRAP)+":"+Base64.encodeToString(data,Base64.NO_WRAP);
            if(preferences.edit().putString(KEY,encoded).commit())return true;
        }catch(Exception e){}
        clear();
        return false;
    }
    synchronized void clear(){ preferences.edit().remove(KEY).commit(); }
}
