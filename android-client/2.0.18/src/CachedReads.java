package com.dubaocheng.toolkit;
import android.content.*;
import org.json.*;

/** First-page, account-isolated warm display for stable read-only event lists. */
final class CachedReads {
    static void get(Api api,String path,Api.Reply use,Context context){
        final boolean allowed="/api/social-profile?network=1&view=followers".equals(path)
                ||"/api/social-profile?network=1&view=moment_notices".equals(path);
        String owner=api.username();
        if(!allowed||owner==null||!owner.matches("[a-z0-9_]{3,32}")){
            api.get(path,use);return;
        }
        final String key=owner+"/"+(path.endsWith("followers")?"followers":"moment-notices");
        final long scope=api.subtitleCloudSession();
        SharedPreferences store=context.getSharedPreferences("tongchat_scoped_read_cache",Context.MODE_PRIVATE);
        String previous=store.getString(key,null);
        JSONObject existing=null;if(previous!=null)try{
            JSONObject decoded=new JSONObject(previous);if(decoded.optJSONArray("items")!=null)existing=decoded;
        }catch(JSONException ignored){}
        final JSONObject shown=existing;
        if(shown!=null)use.done(shown,null);
        api.get(path,(fresh,error)->{
            if(scope!=api.subtitleCloudSession()||!owner.equals(api.username()))return;
            if(error!=null){if(shown==null)use.done(null,error);return;}
            if(fresh==null||fresh.optJSONArray("items")==null){if(shown==null)use.done(null,"未能加载，请重试。");return;}
            String raw=fresh.toString();
            if(raw.length()<=200000)store.edit().putString(key,raw).apply();
            if(shown==null||!raw.equals(previous))use.done(fresh,null);
        });
    }
}
