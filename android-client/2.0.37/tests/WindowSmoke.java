package com.dubaocheng.toolkit;

import android.app.AlertDialog;
import android.content.Context;
import android.content.DialogInterface;
import android.content.res.Configuration;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.graphics.drawable.Drawable;
import android.graphics.drawable.InsetDrawable;
import android.os.Build;
import android.os.Looper;
import android.view.ContextThemeWrapper;
import android.widget.ListView;
import android.widget.ScrollView;
import java.lang.reflect.Method;

public final class WindowSmoke {
    private static void require(boolean test,String message){
        if(!test)throw new AssertionError(message);
    }

    public static void main(String[] args)throws Exception{
        if(Looper.getMainLooper()==null)Looper.prepareMainLooper();
        Class<?> thread=Class.forName("android.app.ActivityThread");
        Method sys=thread.getDeclaredMethod("systemMain");
        Method systemCtx=thread.getDeclaredMethod("getSystemContext");
        sys.setAccessible(true);systemCtx.setAccessible(true);
        Context system=(Context)systemCtx.invoke(sys.invoke(null));

        for(String n:new String[]{
            "MainActivity","Appearance","ChatUi","MessageRowActions","AppNotices","AppUpdates",
            "Moments","Moments$NoticeScreen","NextAccountUi","NextAccountUi$Results","ProfilePicture",
            "UpdateBackground","WalletTransfer","ChatPhotoLocal","ProfileMoments","ProfileMoments$Timeline",
            "SubtitleCloudBridge","ChatNext","ChatPhotoRender","PhotoV3","WindowPolish",
            "WindowPolish$Palette","WindowPolish$ListRows","WindowPolish$ScrollApi29"
        }) {
            Class<?> type=Class.forName("com.dubaocheng.toolkit."+n,false,WindowSmoke.class.getClassLoader());
            require(type.getDeclaredMethods()!=null, "load "+n);
        }
        System.out.println("PASS: all patched app classes and new style helpers resolved");
        check(system,false);
        check(system,true);
        System.out.println("PASS: rounded panel fills, light/dark modes, scrollbar size, native checked list and callbacks preserved");
        System.exit(0);
    }

    private static void check(Context system, boolean night){
        Configuration conf=new Configuration(system.getResources().getConfiguration());
        conf.uiMode=(conf.uiMode&~Configuration.UI_MODE_NIGHT_MASK)
            |(night?Configuration.UI_MODE_NIGHT_YES:Configuration.UI_MODE_NIGHT_NO);
        Context c=new ContextThemeWrapper(system.createConfigurationContext(conf),
            night?android.R.style.Theme_Material:android.R.style.Theme_Material_Light);
        int[] actualClick={-1};
        AlertDialog dialog=new AlertDialog.Builder(c)
            .setTitle("外观")
            .setSingleChoiceItems(new String[]{"跟随系统","浅色","深色"},2,(d,which)->actualClick[0]=which)
            .setNegativeButton("取消",null)
            .create();
        dialog.create(); // Instantiate native widgets but do not need an Activity window token.
        WindowPolish.style(dialog);
        ListView choices=dialog.getListView();
        require(choices!=null&&choices.getChoiceMode()==ListView.CHOICE_MODE_SINGLE,"still native one-choice list");
        require(choices.getCheckedItemPosition()==2,"default selection retained");
        choices.performItemClick(null,1,choices.getAdapter().getItemId(1));
        require(actualClick[0]==1,"original listener retained");
        require(dialog.getButton(DialogInterface.BUTTON_NEGATIVE).getText().toString().equals("取消"),"original cancel label");
        Drawable panel=dialog.getWindow().getDecorView().getBackground();
        require(panel instanceof InsetDrawable,"rounded, inset window");
        Bitmap buffer=Bitmap.createBitmap(256,256,Bitmap.Config.ARGB_8888);
        panel.setBounds(0,0,256,256);
        panel.draw(new Canvas(buffer));
        require(buffer.getPixel(0,0)==0,"transparent panel corners");
        require(buffer.getPixel(128,128)==(night?0xff272137:0xfffcfaff),"matching light/night fill");
        buffer.recycle();

        ScrollView scroll=new ScrollView(c);
        boolean enabled=scroll.isVerticalScrollBarEnabled();
        WindowPolish.scroll(scroll);
        require(scroll.isVerticalScrollBarEnabled()==enabled,"scrollbar behavior retained");
        require(scroll.getScrollBarSize()==Math.max(1,Math.round(4*c.getResources().getDisplayMetrics().density)),"4 dp scrollbar");
        if(Build.VERSION.SDK_INT>=29)require(scroll.getVerticalScrollbarThumbDrawable()!=null,"platform-supported thumb");
    }
}
