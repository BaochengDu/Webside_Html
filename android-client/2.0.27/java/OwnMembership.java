package com.dubaocheng.toolkit;

import android.graphics.drawable.GradientDrawable;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.TextView;
import org.json.JSONObject;
import java.text.DateFormat;
import java.text.SimpleDateFormat;
import java.text.ParsePosition;
import java.util.Date;
import java.util.Locale;
import java.util.TimeZone;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

final class OwnMembership {
    private static final Pattern ISO=Pattern.compile("([0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2})(?:\\.[0-9]{1,9})?(Z|[+-][0-9]{2}:?[0-9]{2})");
    private OwnMembership(){}
    static String expiryLabel(String value,TimeZone local){
        if(value==null||value.length()>45||local==null)return "";
        Matcher m=ISO.matcher(value);
        if(!m.matches())return "";
        String offset=m.group(2);
        if(offset==null)return "";
        if(offset.length()==5)offset=offset.substring(0,3)+":"+offset.substring(3);
        String stamp=m.group(1)+offset;
        SimpleDateFormat parser=new SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ssXXX",Locale.ROOT);
        parser.setLenient(false);
        ParsePosition position=new ParsePosition(0);
        Date parsed=parser.parse(stamp,position);
        if(parsed==null||position.getIndex()!=stamp.length())return "";
        DateFormat output=new SimpleDateFormat("yyyy-MM-dd",Locale.ROOT);
        output.setTimeZone(local);
        return output.format(parsed);
    }
    static String label(JSONObject data,TimeZone local){
        if(data==null||!Boolean.TRUE.equals(data.opt("member")))return "";
        if(Boolean.TRUE.equals(data.opt("permanent_member")))return "会员 · 永久";
        String expiry=expiryLabel(data.optString("expires_at",""),local);
        return expiry.isEmpty()?"会员":"会员 · "+expiry+" 到期";
    }
    private static boolean eligible(MainActivity a,Api api,String viewer,long generation){
        return api!=null&&api==a.api&&viewer!=null&&viewer.matches("[a-z0-9_]{3,32}")
            &&!a.isFinishing()&&!a.isDestroyed()&&a.loggedIn()&&viewer.equals(api.username())
            &&generation==api.subtitleCloudSession();
    }
    private static void render(TextView badge,String status){
        badge.setText(status);
        badge.setVisibility(status.isEmpty()?View.GONE:View.VISIBLE);
    }
    static void bind(MainActivity a,LinearLayout identity){
        Api api=a.api;
        if(api==null)return;
        String viewer=api.username();
        long generation=api.subtitleCloudSession();
        if(!eligible(a,api,viewer,generation))return;
        TextView badge=a.label("",11,0xff5330b8,true);
        badge.setMaxLines(2);
        badge.setPadding(a.dp(7),a.dp(2),a.dp(7),a.dp(2));
        GradientDrawable border=new GradientDrawable();
        border.setColor(0x00000000);
        border.setCornerRadius(a.dp(8));
        border.setStroke(Math.max(1,a.dp(1)),Appearance.color(a,0xffcabae5));
        badge.setBackground(border);
        LinearLayout.LayoutParams params=new LinearLayout.LayoutParams(-2,-2);
        params.topMargin=a.dp(4);
        render(badge,"");
        identity.addView(badge,params);
        // Existing local metadata is already scoped to this signed session; never load another profile's status.
        JSONObject profile=a.v205CachedProfile();
        if(profile!=null&&viewer.equals(profile.optString("username"))&&eligible(a,api,viewer,generation)){
            render(badge,label(profile,TimeZone.getDefault()));
        }
        try{
            JSONObject request=new JSONObject().put("action","membership_status").put("args",new JSONObject());
            api.put("/api/cloud-session",request,(value,error)->{
                if(!eligible(a,api,viewer,generation)){render(badge,"");return;}
                if(!badge.isAttachedToWindow()||error!=null||value==null||!(value.opt("member") instanceof Boolean))return;
                render(badge,label(value,TimeZone.getDefault()));
            });
        }catch(org.json.JSONException ignored){}
    }
}
