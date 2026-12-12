package com.dubaocheng.toolkit;

import android.app.AlertDialog;
import android.content.Context;
import android.content.DialogInterface;
import android.content.res.ColorStateList;
import android.graphics.Typeface;
import android.graphics.drawable.Drawable;
import android.graphics.drawable.GradientDrawable;
import android.graphics.drawable.InsetDrawable;
import android.graphics.drawable.RippleDrawable;
import android.graphics.drawable.StateListDrawable;
import android.os.Build;
import android.util.Log;
import android.view.View;
import android.view.ViewGroup;
import android.view.ViewTreeObserver;
import android.view.Window;
import android.view.WindowManager;
import android.widget.Button;
import android.widget.CheckedTextView;
import android.widget.HorizontalScrollView;
import android.widget.ListView;
import android.widget.PopupWindow;
import android.widget.TextView;

/** Theme only the app's own surfaces; keep AlertController selection, accessibility and listeners. */
final class WindowPolish {
    private static final int LIST_POLISHED = 0x7e010610;
    private static final int ROW_POLISHED = 0x7e010611;
    private static final int[] CHECKED = {android.R.attr.state_checked};
    private static final int[] ACTIVATED = {android.R.attr.state_activated};
    private static final int[] DISABLED = {-android.R.attr.state_enabled};
    private static final int[] ANY = {};

    private static final class Palette {
        final int panel, ink, muted, border, accent, wash, pill, pillInk, thumb;
        Palette(boolean night) {
            panel=night?0xff272137:0xfffcfaff;
            ink=night?0xfff7efff:0xff231b36;
            muted=night?0xffc5b8d4:0xff635671;
            border=night?0xff504166:0xffdfd1ef;
            accent=night?0xffd8beff:0xff633ca3;
            wash=night?0xff403055:0xfff0e8fc;
            pill=night?0xffffe58c:0xffffe691;
            pillInk=0xff352746;
            thumb=night?0x8ebf9eea:0x827a5ba5;
        }
    }

    private static int px(Context c, float value) {
        return Math.max(1, Math.round(c.getResources().getDisplayMetrics().density*value));
    }

    private static GradientDrawable shape(Context c,int color,float radius,int edge) {
        GradientDrawable d=new GradientDrawable();
        d.setColor(color);d.setCornerRadius(px(c,radius));
        if(edge != 0) d.setStroke(px(c,1),edge);
        return d;
    }

    // Equivalent lifecycle to AlertDialog.Builder.show(), without replacing any framework listeners.
    static AlertDialog show(AlertDialog.Builder builder) {
        AlertDialog dialog=builder.create();
        dialog.show(); // Preserve native exception/lifecycle semantics.
        style(dialog);
        return dialog;
    }

    static void show(AlertDialog dialog) {
        dialog.show();
        style(dialog);
    }

    static void style(AlertDialog dialog) {
        try {
            Window window=dialog.getWindow();
            if(window==null)return;
            Context context=dialog.getContext();
            Palette p=new Palette(Appearance.dark(context));
            int edge=px(context,12);
            window.setBackgroundDrawable(new InsetDrawable(shape(context,p.panel,22,p.border),edge,edge,edge,edge));
            WindowManager.LayoutParams attrs=window.getAttributes();
            if((attrs.flags&WindowManager.LayoutParams.FLAG_DIM_BEHIND)!=0)
                window.setDimAmount(.38f);

            android.view.View title=window.findViewById(context.getResources().getIdentifier("alertTitle","id","android"));
            if(title instanceof TextView){
                TextView label=(TextView)title;
                label.setTextColor(p.ink);
                label.setTypeface(label.getTypeface(),Typeface.BOLD);
            }
            android.view.View body=window.findViewById(android.R.id.message);
            if(body instanceof TextView)((TextView)body).setTextColor(p.ink);
            button(dialog.getButton(DialogInterface.BUTTON_POSITIVE),p,true);
            button(dialog.getButton(DialogInterface.BUTTON_NEGATIVE),p,false);
            button(dialog.getButton(DialogInterface.BUTTON_NEUTRAL),p,false);

            View decor=window.getDecorView();
            tintScrollChildren(decor);
            ListView list=dialog.getListView();
            if(list!=null&&list.getTag(LIST_POLISHED)==null){
                list.setTag(LIST_POLISHED,Boolean.TRUE);
                list.setDivider(null);
                styleRows(list,p);
                ListRows observer=new ListRows(list,p);
                list.addOnAttachStateChangeListener(observer);
                list.getViewTreeObserver().addOnGlobalLayoutListener(observer);
            }
        } catch (RuntimeException | LinkageError unsupported) {
            // Styling is optional; manufacturer-specific widget differences must not break a dialog.
            Log.w("TongChatWindow", "Optional dialog styling skipped", unsupported);
        }
    }

    private static final class ListRows
        implements ViewTreeObserver.OnGlobalLayoutListener,View.OnAttachStateChangeListener {
        private final ListView view;
        private final Palette palette;
        ListRows(ListView view,Palette palette){this.view=view;this.palette=palette;}
        @Override public void onGlobalLayout() { styleRows(view,palette); }
        @Override public void onViewAttachedToWindow(View child) {}
        @Override public void onViewDetachedFromWindow(View child) {
            ViewTreeObserver tree=view.getViewTreeObserver();
            if(tree.isAlive())tree.removeOnGlobalLayoutListener(this);
            view.removeOnAttachStateChangeListener(this);
            view.setTag(LIST_POLISHED,null);
        }
    }

    private static void styleRows(ListView list,Palette palette) {
        try {
            for(int i=0;i<list.getChildCount();i++)styleRow(list.getChildAt(i),palette);
        } catch(RuntimeException | LinkageError ignored){}
    }

    private static void styleRow(View view,Palette p) {
        if(view instanceof TextView && view.getTag(ROW_POLISHED)==null){
            view.setTag(ROW_POLISHED,Boolean.TRUE);
            TextView text=(TextView)view;
            text.setTextColor(p.ink);
            if(view instanceof CheckedTextView){
                Context c=view.getContext();
                CheckedTextView choice=(CheckedTextView)view;
                if(Build.VERSION.SDK_INT>=21)
                    choice.setCheckMarkTintList(new ColorStateList(new int[][]{CHECKED,ACTIVATED,ANY},
                        new int[]{p.accent,p.accent,p.muted}));
                StateListDrawable fill=new StateListDrawable();
                fill.addState(CHECKED,shape(c,p.wash,12,0));
                fill.addState(ACTIVATED,shape(c,p.wash,12,0));
                fill.addState(ANY,shape(c,0,12,0));
                int x=px(c,12),y=px(c,3);
                // Only the row's background changes; selection/touch/keyboard semantics remain native.
                int start=choice.getPaddingStart(),top=choice.getPaddingTop();
                int end=choice.getPaddingEnd(),bottom=choice.getPaddingBottom();
                choice.setBackground(new InsetDrawable(fill,x,y,x,y));
                choice.setPaddingRelative(start,top,end,bottom);
            }
        } else if(view instanceof ViewGroup){
            ViewGroup children=(ViewGroup)view;
            for(int j=0;j<children.getChildCount();j++) styleRow(children.getChildAt(j),p);
        }
    }

    private static void button(Button b,Palette p,boolean primary) {
        if(b==null||b.getVisibility()!=View.VISIBLE)return;
        b.setAllCaps(false);
        b.setTextColor(new ColorStateList(new int[][]{DISABLED,ANY},
            new int[]{p.muted,primary?p.pillInk:p.accent}));
        if(!primary)return;
        Context c=b.getContext();
        StateListDrawable face=new StateListDrawable();
        face.addState(DISABLED,shape(c,p.wash,12,p.border));
        face.addState(ANY,shape(c,p.pill,12,0));
        int left=b.getPaddingLeft(),top=b.getPaddingTop(),right=b.getPaddingRight(),bottom=b.getPaddingBottom();
        int pad=px(c,4);
        RippleDrawable tap=new RippleDrawable(ColorStateList.valueOf(0x26633ca3),face,shape(c,0xffffffff,12,0));
        b.setBackground(new InsetDrawable(tap,pad,pad,pad,pad));
        b.setPadding(left,top,right,bottom);
    }

    static void scroll(View view) {
        try {
            Context c=view.getContext();
            Palette p=new Palette(Appearance.dark(c));
            view.setScrollbarFadingEnabled(true);
            view.setScrollBarDefaultDelayBeforeFade(430);
            view.setScrollBarFadeDuration(240);
            view.setScrollBarSize(px(c,4));
            if (Build.VERSION.SDK_INT>=29) ScrollApi29.thumb(view,c,p.thumb);
        } catch (RuntimeException | LinkageError ignored) {}
    }

    private static final class ScrollApi29 {
        static void thumb(View view,Context c,int color) {
            GradientDrawable d=shape(c,color,3,0);
            if(view instanceof HorizontalScrollView){
                d.setSize(px(c,24),px(c,4));
                view.setHorizontalScrollbarThumbDrawable(d);
            } else {
                d.setSize(px(c,4),px(c,24));
                view.setVerticalScrollbarThumbDrawable(d);
            }
        }
    }

    private static void tintScrollChildren(View view) {
        if(view instanceof android.widget.ScrollView||view instanceof HorizontalScrollView||view instanceof ListView)
            scroll(view);
        if(view instanceof ViewGroup){
            ViewGroup group=(ViewGroup)view;
            for(int i=0;i<group.getChildCount();i++) tintScrollChildren(group.getChildAt(i));
        }
    }

    static void showMenu(PopupWindow menu,View anchor,int x,int y,int gravity) {
        try {
            Context c=anchor.getContext();
            Palette p=new Palette(Appearance.dark(c));
            menu.setBackgroundDrawable(shape(c,p.panel,16,p.border));
            menu.setElevation(px(c,10));
            if (menu.getContentView()!=null) styleRow(menu.getContentView(),p);
        } catch(RuntimeException | LinkageError ignored) {}
        menu.showAsDropDown(anchor,x,y,gravity);
    }
}
