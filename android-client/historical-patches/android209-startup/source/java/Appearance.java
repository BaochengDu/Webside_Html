package com.dubaocheng.toolkit;

import android.app.AlertDialog;
import android.content.Context;
import android.content.res.Configuration;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.view.Gravity;
import android.view.View;
import android.view.WindowInsetsController;
import android.widget.LinearLayout;
import android.widget.TextView;

/** Device-local appearance shared by native navigation, pages, and themed WebViews. */
final class Appearance {
    private static final String PREF="bowen.appearance", KEY="mode";
    static int selection(String key) {
        return "light".equals(key)?1:"dark".equals(key)?2:0;
    }
    static int mode(Context c) {
        try {
            return selection(c.getSharedPreferences(PREF,Context.MODE_PRIVATE).getString(KEY,"system"));
        } catch (RuntimeException e) {
            android.util.Log.w("TongChatStartup","Cannot read the optional appearance preference",e);
            return 0;
        }
    }
    static Context wrap(Context base) {
        try {
            int choice=mode(base);
            if(choice==0)return base;
            Configuration c=new Configuration(base.getResources().getConfiguration());
            c.uiMode=(c.uiMode&~Configuration.UI_MODE_NIGHT_MASK)|(choice==2?Configuration.UI_MODE_NIGHT_YES:Configuration.UI_MODE_NIGHT_NO);
            return base.createConfigurationContext(c);
        } catch (RuntimeException e) {
            android.util.Log.w("TongChatStartup","Cannot apply the optional appearance configuration",e);
            return base;
        }
    }
    static boolean dark(Context c) {
        try {
            return (c.getResources().getConfiguration().uiMode&Configuration.UI_MODE_NIGHT_MASK)==Configuration.UI_MODE_NIGHT_YES;
        } catch (RuntimeException e) {
            android.util.Log.w("TongChatStartup","Cannot query optional theme; retaining default colors",e);
            return false;
        }
    }
    static int color(Context c,int original) {
        if(!dark(c))return original;
        switch(original) {
            case 0xff241935: return 0xfff1eafb; // ink
            case 0xff5330b8: case 0xff5330b7: return 0xffc5aaff; // purple
            case 0xff655777: return 0xffc4b7d3; // muted
            case 0xffe2d6ee: case 0xffcabae5: return 0xff544565; // line
            case 0xfff7f2fc: return 0xff21182d; // page
            case 0xfffffdff: return 0xff30243c; // surface
            case 0xffede2ff: case 0xfff7edff: case 0xffeedcff: case 0xffedddff: case 0xffe5ddff: return 0xff48335d;
            case 0xffdfebff: case 0xffdce7ff: case 0xffe4eaff: return 0xff364365;
            case 0xffd7f4da: return 0xff344b41;
            case 0xffffefb7: case 0xffffe8b7: case 0xffffe9ab: return 0xff514329;
            case 0xffffe6e7: return 0xff583647;
            default:return original;
        }
    }
    static void initialize(MainActivity a) {
        try {
            if(dark(a))a.setTheme(android.R.style.Theme_Material_NoActionBar);
        } catch (RuntimeException e) {
            android.util.Log.w("TongChatStartup","Cannot set the optional dark theme",e);
        }
    }
    static void chrome(MainActivity a) {
        // Do not initialize or query system-bar decorations before the root view is attached.
        try {
            View root=a.getWindow().peekDecorView();
            if(root!=null)root.post(()->{
                if(a.isFinishing()||a.isDestroyed())return;
                try { applyChrome(a); }
                catch (RuntimeException | LinkageError e) {
                    android.util.Log.w("TongChatStartup","Cannot apply optional system-bar colors",e);
                }
            });
        } catch (RuntimeException | LinkageError e) {
            android.util.Log.w("TongChatStartup","Cannot schedule optional system-bar colors",e);
        }
    }
    private static void applyChrome(MainActivity a) {
        boolean day=!dark(a);
        int bg=color(a,0xfff7f2fc),bar=color(a,0xfffffdff);
        a.getWindow().setStatusBarColor(bar);
        a.getWindow().setNavigationBarColor(bg);
        if(android.os.Build.VERSION.SDK_INT>=30) {
            WindowInsetsController ctl=a.getWindow().getInsetsController();
            int mask=WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS|WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS;
            if(ctl!=null)ctl.setSystemBarsAppearance(day?mask:0,mask);
        } else {
            View decor=a.getWindow().getDecorView();
            int mask=View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR;
            if(android.os.Build.VERSION.SDK_INT>=26)mask|=View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR;
            decor.setSystemUiVisibility((decor.getSystemUiVisibility()&~mask)|(day?mask:0));
        }
    }
    static void paintText(TextView v,int input){v.setTextColor(color(v.getContext(),input));}
    static void paintHint(TextView v,int input){v.setHintTextColor(color(v.getContext(),input));}
    static void paint(View v,int color) {v.setBackgroundColor(color(v.getContext(),color));}
    static void hero(MainActivity a,GradientDrawable d) {
        if(dark(a)){d.setColors(new int[]{0xff4a3a2e,0xff382748,0xff322445});d.setStroke(a.dp(1),0xff554466);}
    }
    static TextView label(MainActivity a,String value,int size,int color,boolean bold) {
        TextView t=new TextView(a);t.setText(value);t.setTextSize(size);t.setTextColor(color);
        if(bold)t.setTypeface(Typeface.DEFAULT,Typeface.BOLD);
        return t;
    }
    static View header(MainActivity a,String title) {return header(a,title,false,null,null);}
    static View header(MainActivity a,String title,boolean back,String action,Runnable callback) {
        LinearLayout row=a.row();row.setPadding(a.dp(12),a.dp(7),a.dp(12),a.dp(7));row.setMinimumHeight(a.dp(56));paint(row,0xfffffdff);
        TextView left=label(a,back?"‹":"✦",24,back?color(a,0xff5330b8):0xff241935,true);
        left.setGravity(Gravity.CENTER);
        if(back){left.setContentDescription("返回");left.setOnClickListener(v->a.onBackPressed());left.setBackground(a.actionBg(0xfffffdff,12,0));}
        else left.setBackground(a.card(0xffffec97,12,0xff241935));
        // Symmetric left/right widths keep the title centered even when the right action is empty.
        LinearLayout leftBox=a.row();leftBox.addView(left,new LinearLayout.LayoutParams(a.dp(40),a.dp(40)));
        row.addView(leftBox,new LinearLayout.LayoutParams(a.dp(47),a.dp(40)));
        TextView center=label(a,title,19,color(a,0xff241935),true);center.setGravity(Gravity.CENTER);center.setSingleLine();
        center.setEllipsize(android.text.TextUtils.TruncateAt.END);
        row.addView(center,new LinearLayout.LayoutParams(0,-2,1));
        TextView right=label(a,action==null?"":action,14,color(a,0xff5330b8),true);right.setGravity(Gravity.CENTER);
        if(callback!=null){right.setFocusable(true);right.setOnClickListener(v->callback.run());right.setBackground(a.actionBg(0xfffffdff,12,0));}
        row.addView(right,new LinearLayout.LayoutParams(a.dp(47),a.dp(40)));return row;
    }
    static View tabHeader(MainActivity a,boolean contacts,String contactTitle,String chatTitle){
        return header(a,contacts?contactTitle:chatTitle);
    }
    static void fixButton(TextView button,int fill){
        if(dark(button.getContext())&&(fill==0xffffec97||fill==0xffffe588))button.setTextColor(0xff241935);
    }
    static void addSetting(MainActivity a,LinearLayout list) {
        final String[] names={"跟随系统","浅色","深色"}, keys={"system","light","dark"};
        TextView b=a.button("外观 · "+names[mode(a)],0xfffffdff,()->new AlertDialog.Builder(a).setTitle("外观")
            .setSingleChoiceItems(names,mode(a),(dialog,which)->{
                if(which<0||which>=keys.length)return;
                dialog.dismiss();
                if(which!=mode(a)){
                    if(a.getSharedPreferences(PREF,Context.MODE_PRIVATE).edit().putString(KEY,keys[which]).commit())a.recreate();
                    else a.toast("暂时无法保存外观设置");
                }
            }).setNegativeButton("取消",null).show());
        a.add(list,b,8);
    }
}
