package com.dubaocheng.toolkit;
import android.widget.*;import java.util.TimeZone;import org.json.JSONObject;
public class Smoke {
 static void req(boolean ok,String s){if(!ok)throw new AssertionError(s);System.out.println("OK "+s);}
 static JSONObject row(boolean active, boolean permanent, String expire)throws Exception{
   return new JSONObject().put("member",active).put("permanent_member",permanent).put("expires_at",expire==null?JSONObject.NULL:expire);
 }
 public static void main(String[] args)throws Exception{
   final TimeZone local=TimeZone.getTimeZone("Asia/Shanghai");
   req(OwnMembership.label(row(false,true,null),local).equals(""),"inactive hides even with contradictory permanent flag");
   req(OwnMembership.label(row(true,true,null),local).equals("会员 · 永久"),"permanent appears only for confirmed permanent");
   req(OwnMembership.label(row(true,false,"2027-05-31T23:55:59.050147Z"),local).equals("会员 · 2027-06-01 到期"),"finite UTC expiration displays local calendar date");
   req(OwnMembership.label(row(true,false,"2027-02-30T23:55:59+00:00"),local).equals("会员"),"invalid dates are never invented");
   req(OwnMembership.label(row(true,false,null),local).equals("会员"),"missing finite expiry yields plain badge");
   req(OwnMembership.label(new JSONObject().put("member","true"),local).equals(""),"non-boolean member is not promoted");

   MainActivity a=new MainActivity(); LinearLayout panel=new LinearLayout();
   a.profile=row(true,true,null).put("username","someone_else");
   OwnMembership.bind(a,panel);
   TextView badge=(TextView)panel.child;
   req(badge.visibility==8&&badge.label.equals(""),"other account cache never displayed");
   req(a.api.route.equals("/api/cloud-session")&&a.api.request.getString("action").equals("membership_status")
      &&a.api.request.getJSONObject("args").length()==0,"badge asks signed owner endpoint without target identity");
   a.api.callback.done(row(true,true,null),null);
   req(badge.visibility==0&&badge.label.equals("会员 · 永久"),"signed member renders native badge");
   a.api.callback.done(row(false,false,null),null);
   req(badge.visibility==8,"authoritative inactive response removes badge");
   a.api.callback.done(row(true,true,null),null);
   a.api.generation++;a.api.viewer="viewer2";
   a.api.callback.done(row(true,true,null),null);
   req(badge.visibility==8,"returning stale response after account switch hides badge");
   a.api.viewer="viewer2";
   a.profile=row(true,true,null).put("username","viewer2");
   LinearLayout cached=new LinearLayout();
   OwnMembership.bind(a,cached);
   TextView prior=(TextView)cached.child;
   req(prior.visibility==0&&prior.label.equals("会员 · 永久"),"same-account verified cached membership renders before endpoint");
   a.api.callback.done(null,"network unavailable");
   req(prior.visibility==0&&prior.label.equals("会员 · 永久"),"cached membership remains when separate endpoint fails");
   LinearLayout guest=new LinearLayout();a.api.viewer="";a.api.callback=null;
   OwnMembership.bind(a,guest);
   req(guest.child==null&&a.api.callback==null,"no badge or request for signed-out viewer");
 }
}
