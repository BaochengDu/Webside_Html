package android.view;
public class View {
 public boolean attached=true;
 public android.graphics.drawable.Drawable background;
 public boolean isAttachedToWindow(){return attached;}
 public void setBackground(android.graphics.drawable.Drawable d){background=d;}
 public void setPadding(int l,int t,int r,int b){}
}
