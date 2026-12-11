package com.dubaocheng.toolkit;

import android.app.Activity;
import android.app.Dialog;
import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.RectF;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.ScaleGestureDetector;
import android.view.View;
import android.view.Window;
import android.view.WindowManager;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.TextView;

final class LocalPhotoViewer {
    private LocalPhotoViewer() {}
    static void show(Activity a,Bitmap image,Runnable delete){display(a,image,delete,null,null);}
    static Dialog preview(Activity a,Bitmap image,Runnable confirm,Runnable cancel){
        return display(a,image,null,confirm,cancel);
    }
    private static Dialog display(Activity a,Bitmap image,Runnable delete,Runnable confirm,Runnable cancel){
        Dialog dialog=new Dialog(a);
        dialog.requestWindowFeature(Window.FEATURE_NO_TITLE);
        LinearLayout root=new LinearLayout(a);root.setOrientation(LinearLayout.VERTICAL);root.setBackgroundColor(0xff161221);
        LinearLayout title=bar(a);
        TextView name=new TextView(a);name.setText(confirm==null?"本机照片":"预览发送照片");name.setTextColor(Color.WHITE);name.setTextSize(17);
        title.addView(name,new LinearLayout.LayoutParams(0,-2,1));
        Button close=button(a,confirm==null?"关闭":"取消",confirm==null?"关闭照片":"取消发送");
        close.setOnClickListener(v->dialog.cancel());title.addView(close);
        if(cancel!=null)dialog.setOnCancelListener(d->cancel.run());
        root.addView(title,new LinearLayout.LayoutParams(-1,-2));

        ZoomPhoto photo=new ZoomPhoto(a,image);
        root.addView(photo,new LinearLayout.LayoutParams(-1,0,1));

        LinearLayout actions=bar(a);
        TextView hint=new TextView(a);hint.setText("双指缩放");hint.setTextColor(Color.WHITE);hint.setTextSize(13);
        actions.addView(hint,new LinearLayout.LayoutParams(0,-2,1));
        Button smaller=button(a,"−","缩小照片");smaller.setOnClickListener(v->photo.centerZoom(.76f));actions.addView(smaller);
        Button larger=button(a,"+","放大照片");larger.setOnClickListener(v->photo.centerZoom(1.32f));actions.addView(larger);
        if(delete!=null){
            Button trash=button(a,"删除","删除本机照片副本");trash.setOnClickListener(v->{dialog.dismiss();delete.run();});actions.addView(trash);
        }
        if(confirm!=null){
            Button send=button(a,"确定发送","确认并发送照片");
            send.setOnClickListener(v->{send.setEnabled(false);dialog.dismiss();confirm.run();});
            actions.addView(send);
        }
        root.addView(actions,new LinearLayout.LayoutParams(-1,-2));
        dialog.setContentView(root);dialog.show();
        Window w=dialog.getWindow();
        if(w!=null){
            w.setBackgroundDrawableResource(android.R.color.transparent);
            w.setStatusBarColor(0xff161221);w.setNavigationBarColor(0xff161221);
            w.setLayout(WindowManager.LayoutParams.MATCH_PARENT,WindowManager.LayoutParams.MATCH_PARENT);
        }
        return dialog;
    }
    private static int dp(Context c,int n){return Math.round(n*c.getResources().getDisplayMetrics().density);}
    private static LinearLayout bar(Context c){
        LinearLayout r=new LinearLayout(c);r.setGravity(Gravity.CENTER_VERTICAL);r.setPadding(dp(c,8),dp(c,3),dp(c,8),dp(c,3));return r;
    }
    private static Button button(Context c,String text,String label){
        Button b=new Button(c);b.setText(text);b.setAllCaps(false);b.setContentDescription(label);
        b.setTextColor(0xff161221);b.setBackgroundTintList(android.content.res.ColorStateList.valueOf(0xffeacfff));
        b.setMinWidth(0);b.setMinimumWidth(dp(c,46));b.setMinHeight(dp(c,46));b.setPadding(dp(c,9),0,dp(c,9),0);return b;
    }
    private static final class ZoomPhoto extends View {
        private final Bitmap image;
        private final RectF rect=new RectF();
        private final Paint paint=new Paint(Paint.FILTER_BITMAP_FLAG|Paint.DITHER_FLAG);
        private final ScaleGestureDetector scaleDetector;
        private float fit=1f,zoom=1f,x=0f,y=0f,startX,startY;
        private int pointer=-1;
        ZoomPhoto(Context c,Bitmap im){
            super(c);image=im;setBackgroundColor(0xff100d17);
            setContentDescription("本机照片，可双指缩放，也可使用下方按钮");
            setClickable(true);
            scaleDetector=new ScaleGestureDetector(c,new ScaleGestureDetector.SimpleOnScaleGestureListener(){
                @Override public boolean onScale(ScaleGestureDetector d){
                    applyZoom(d.getScaleFactor(),d.getFocusX(),d.getFocusY());return true;
                }
            });
            scaleDetector.setQuickScaleEnabled(false);
        }
        @Override protected void onSizeChanged(int w,int h,int ow,int oh){
            if(w>0&&h>0){fit=Math.min((float)w/image.getWidth(),(float)h/image.getHeight());bound();}
        }
        private void bound(){
            float dx=Math.max(0,(image.getWidth()*fit*zoom-getWidth())/2f),dy=Math.max(0,(image.getHeight()*fit*zoom-getHeight())/2f);
            x=Math.max(-dx,Math.min(dx,x));y=Math.max(-dy,Math.min(dy,y));
        }
        void centerZoom(float change){applyZoom(change,getWidth()/2f,getHeight()/2f);}
        private void applyZoom(float change,float px,float py){
            if(!Float.isFinite(change)||change<=0f)return;
            float newZoom=Math.max(1f,Math.min(5f,zoom*change)),ratio=newZoom/zoom;
            float ax=px-getWidth()/2f,ay=py-getHeight()/2f;
            x=ax-(ax-x)*ratio;y=ay-(ay-y)*ratio;zoom=newZoom;bound();invalidate();
        }
        @Override protected void onDraw(Canvas c){
            super.onDraw(c);
            float w=image.getWidth()*fit*zoom/2f,h=image.getHeight()*fit*zoom/2f,cx=getWidth()/2f+x,cy=getHeight()/2f+y;
            rect.set(cx-w,cy-h,cx+w,cy+h);c.drawBitmap(image,null,rect,paint);
        }
        @Override public boolean onTouchEvent(MotionEvent e){
            scaleDetector.onTouchEvent(e);
            switch(e.getActionMasked()){
                case MotionEvent.ACTION_DOWN:
                    pointer=e.getPointerId(0);startX=e.getX();startY=e.getY();return true;
                case MotionEvent.ACTION_POINTER_DOWN:
                    pointer=-1;return true;
                case MotionEvent.ACTION_POINTER_UP:
                    if(e.getPointerCount()==2){
                        int i=e.getActionIndex()==0?1:0;pointer=e.getPointerId(i);startX=e.getX(i);startY=e.getY(i);
                    }
                    return true;
                case MotionEvent.ACTION_MOVE:
                    if(e.getPointerCount()==1&&pointer!=-1&&!scaleDetector.isInProgress()){
                        int i=e.findPointerIndex(pointer);
                        if(i>=0){float xx=e.getX(i),yy=e.getY(i);x+=xx-startX;y+=yy-startY;startX=xx;startY=yy;bound();invalidate();}
                    }
                    return true;
                case MotionEvent.ACTION_UP:
                    pointer=-1;performClick();return true;
                case MotionEvent.ACTION_CANCEL:
                    pointer=-1;return true;
                default:return true;
            }
        }
        @Override public boolean performClick(){return super.performClick();}
    }
}
