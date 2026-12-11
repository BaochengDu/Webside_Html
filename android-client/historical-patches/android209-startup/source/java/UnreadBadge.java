package com.dubaocheng.toolkit;

import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.os.Handler;
import android.os.Looper;
import android.view.Gravity;
import android.view.View;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.TextView;
import org.json.JSONObject;
import java.util.Locale;
import java.util.WeakHashMap;

/** Only the existing same-account unread summary feeds the bottom tab. */
final class UnreadBadge {
    private static final Handler UI=new Handler(Looper.getMainLooper());
    private static final WeakHashMap<MainActivity,java.lang.ref.WeakReference<Slot>> SLOTS=new WeakHashMap<>();
    private static String activeOwner="";
    private static int total;
    static String format(long n) {return n>99?"99+":n>0?Long.toString(n):"";}
    static int count(JSONObject result) {
        JSONObject counts=result==null?null:result.optJSONObject("counts");
        Object n=counts==null?null:counts.opt("dm");
        if(!(n instanceof Integer||n instanceof Long))return -1;
        long value=((Number)n).longValue();return value<0?-1:(int)Math.min(value,Integer.MAX_VALUE);
    }
    private static String scope(String owner){return owner==null?"":owner.trim().toLowerCase(Locale.ROOT);}
    static void accept(String user,JSONObject result) {
        final int next=count(result);final String owner=scope(user);
        if(next<0||owner.isEmpty())return;
        Runnable publish=()->{
            activeOwner=owner;total=next;
            for(MainActivity a:new java.util.ArrayList<>(SLOTS.keySet()))refresh(a);
        };
        if(Looper.myLooper()==Looper.getMainLooper())publish.run();else UI.post(publish);
    }
    private static class Slot {
        final LinearLayout tab;final TextView badge;
        Slot(LinearLayout tab,TextView badge){this.tab=tab;this.badge=badge;}
    }
    static void bind(MainActivity a,LinearLayout nav) {
        if(nav==null||nav.getChildCount()==0||!(nav.getChildAt(0) instanceof LinearLayout))return;
        LinearLayout tab=(LinearLayout)nav.getChildAt(0);if(tab.getChildCount()==0)return;
        View icon=tab.getChildAt(0);
        if(icon.getTag() instanceof Slot){SLOTS.put(a,new java.lang.ref.WeakReference<>((Slot)icon.getTag()));refresh(a);return;}
        tab.setClipChildren(false);tab.setClipToPadding(false);nav.setClipChildren(false);
        tab.removeViewAt(0);
        FrameLayout frame=new FrameLayout(a);frame.setClipChildren(false);frame.setClipToPadding(false);
        frame.addView(icon,new FrameLayout.LayoutParams(a.dp(24),a.dp(24),Gravity.CENTER));
        TextView count=badge(a);count.setTextSize(10);
        FrameLayout.LayoutParams spot=new FrameLayout.LayoutParams(-2,a.dp(17),Gravity.TOP|Gravity.END);
        spot.topMargin=-a.dp(3);spot.setMarginEnd(-a.dp(2));
        frame.addView(count,spot);tab.addView(frame,0,new LinearLayout.LayoutParams(a.dp(43),a.dp(24)));
        Slot slot=new Slot(tab,count);frame.setTag(slot);SLOTS.put(a,new java.lang.ref.WeakReference<>(slot));refresh(a);
    }
    static void refresh(MainActivity a) {
        java.lang.ref.WeakReference<Slot> ref=a==null?null:SLOTS.get(a);
        Slot slot=ref==null?null:ref.get();if(slot==null)return;
        int n=a.loggedIn()&&scope(a.api.username()).equals(activeOwner)?total:0;
        slot.badge.setText(format(n));slot.badge.setVisibility(n>0?View.VISIBLE:View.GONE);
        slot.tab.setContentDescription(n>0?"聊天，"+n+" 条未读消息":"聊天");
    }
    static void decorateTrailing(TextView trailing,String displayed) {
        if(displayed==null||!displayed.matches("(?:[1-9][0-9]?|99\\+)"))return;
        configure(trailing);
        trailing.setContentDescription(displayed+" 条未读消息");
        trailing.setMinHeight(dp(trailing,21));
    }
    private static TextView badge(MainActivity a) {
        TextView t=new TextView(a);configure(t);t.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO);return t;
    }
    private static void configure(TextView t) {
        GradientDrawable b=new GradientDrawable();b.setColor(0xffb92641);b.setCornerRadius(dp(t,32));t.setBackground(b);
        t.setTextColor(Color.WHITE);t.setTextSize(11);t.setGravity(Gravity.CENTER);t.setTypeface(Typeface.DEFAULT,Typeface.BOLD);
        t.setIncludeFontPadding(false);t.setSingleLine(true);t.setMinWidth(dp(t,19));t.setPadding(dp(t,5),0,dp(t,5),0);
    }
    private static int dp(View v,int n){return Math.round(n*v.getResources().getDisplayMetrics().density);}
}
