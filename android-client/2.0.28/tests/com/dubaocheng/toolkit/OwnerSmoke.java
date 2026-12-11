package com.dubaocheng.toolkit;
import android.graphics.drawable.GradientDrawable;
import android.widget.LinearLayout;
import android.widget.TextView;
import org.json.JSONObject;
public class OwnerSmoke {
 static void check(boolean result,String name){if(!result)throw new AssertionError(name);}
 static JSONObject profile(String username, Object flag){return new JSONObject().put("username",username).put("nickname","Bowen").put("is_site_owner",flag);}
 public static void main(String[] args){
   check(SiteOwnerBadge.owner("bowen",profile("bowen",true)), "canonical owner");
   check(!SiteOwnerBadge.owner("bowen",profile("bowen","true")),"string spoof");
   check(!SiteOwnerBadge.owner("bowen",profile("bowen",false)),"false");
   check(!SiteOwnerBadge.owner("bowen",profile("bowen",JSONObject.NULL)),"missing");
   check(!SiteOwnerBadge.owner("bowen",profile("bowen2",true)),"response account mismatch");
   check(!SiteOwnerBadge.owner("bowen2",profile("bowen2",true)),"same nickname, different account");
   check(!SiteOwnerBadge.owner("bowen",null),"missing data");
   MainActivity a=new MainActivity();
   LinearLayout self=new LinearLayout();
   SiteOwnerBadge.bindSelf(a,self);
   check(self.getChildCount()==0 && a.api.callback==null,"non-owner self");
   a.api.viewer="bowen";
   SiteOwnerBadge.bindSelf(a,self);
   TextView badge=(TextView)self.getChildAt(0);
   check(badge.visibility==8 && "站长".contentEquals(badge.label) && badge.ink==0xffffffff
       && ((GradientDrawable)badge.background).color==0xffd60b39,"hidden until verified; red/white palette");
   check("/api/social-profile?user=bowen".equals(a.api.route),"public lookup");
   a.api.callback.done(profile("bowen", true),null);
   check(badge.visibility==0,"own rendering");
   a.api.generation++;
   a.api.callback.done(profile("bowen", true),null);
   check(badge.visibility==8,"stale session suppressed");
   a.api.viewer="viewer1";
   LinearLayout panel=new LinearLayout(), header=new LinearLayout(), identity=new LinearLayout();
   LinearLayout.LayoutParams p=new LinearLayout.LayoutParams(-2,-2);
   panel.addView(header,p); header.addView(new TextView(),p);header.addView(identity,p);
   identity.addView(new TextView(),p);identity.addView(new TextView(),p);
   SiteOwnerBadge.bindVisitor(a,panel,"bowen");
   TextView visitorBadge=(TextView)identity.getChildAt(2);
   a.api.callback.done(profile("bowen",true),"network error");
   check(visitorBadge.visibility==8,"network error fails closed");
   a.api.callback.done(profile("bowen",true),null);
   check(visitorBadge.visibility==0,"visitor rendering");
   System.out.println("14 profile badge assertions passed on signed DEX.");
 }
}
