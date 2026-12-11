package com.dubaocheng.toolkit;
import android.content.Context;
import android.graphics.*;
import android.view.View;

final class Icon extends View {
    private final Paint paint=new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Path path=new Path();
    private final String type;
    Icon(Context c,String t,int color){super(c);type=t;paint.setColor(color);paint.setStrokeWidth(1.65f);paint.setStrokeCap(Paint.Cap.ROUND);paint.setStrokeJoin(Paint.Join.ROUND);paint.setStyle(Paint.Style.STROKE);setImportantForAccessibility(IMPORTANT_FOR_ACCESSIBILITY_NO);}
    @Override protected void onDraw(Canvas c){
        c.save();c.scale(getWidth()/24f,getHeight()/24f);path.reset();
        if(type.equals("chat")){
            path.moveTo(5,18);path.cubicTo(1,14,2,4,12,4);path.cubicTo(19,4,23,8,21,14);path.cubicTo(20,18,15,20,9,19);path.lineTo(4,21);path.close();c.drawPath(path,paint);
            c.drawLine(8,11,16,11,paint);c.drawLine(8,14,14,14,paint);
        }else if(type.equals("people")){
            c.drawCircle(9,7,3,paint);path.moveTo(2.5f,20);path.lineTo(2.5f,17);path.cubicTo(2.5f,12,15.5f,12,15.5f,17);path.lineTo(15.5f,20);path.close();c.drawPath(path,paint);
            c.drawLine(18,6,22,6,paint);c.drawLine(18,10,22,10,paint);c.drawLine(18,14,22,14,paint);
        }else if(type.equals("discover")){
            c.drawCircle(12,12,9,paint);path.moveTo(15.8f,7.5f);path.lineTo(13.7f,13.5f);path.lineTo(8,16.6f);path.lineTo(10.5f,10.4f);path.close();c.drawPath(path,paint);
        }else{
            c.drawCircle(12,7,3.5f,paint);path.moveTo(4,20);path.lineTo(4,17.8f);path.cubicTo(4,12.1f,20,12.1f,20,17.8f);path.lineTo(20,20);path.close();c.drawPath(path,paint);
        }
        c.restore();
    }
}
