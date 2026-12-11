package android.view;
public class View {
 public interface OnClickListener { void onClick(View v); }
 public OnClickListener click;public boolean focused;public int visibility;public ViewParent parent;public boolean attached=true;public CharSequence desc;
 public void setFocusable(boolean f){focused=f;}
 public void setContentDescription(CharSequence d){desc=d;}
 public void setOnClickListener(OnClickListener c){click=c;}
 public void setVisibility(int v){visibility=v;}
 public void setBackground(android.graphics.drawable.Drawable d){}
 public void setBackgroundColor(int c){}
 public void setPadding(int l,int t,int r,int b){}
 public void setMinHeight(int h){}
 public ViewParent getParent(){return parent;}
 public boolean isAttachedToWindow(){return attached;}
 public void tap(){if(click==null)throw new AssertionError("no click");click.onClick(this);}
}
