package android.widget;
import android.view.View;import android.view.ViewGroup;
public class LinearLayout extends ViewGroup {
 public View child;
 private java.util.ArrayList<View> children=new java.util.ArrayList<>();
 public View getChildAt(int i){return i<0||i>=children.size()?null:children.get(i);}
 public int getChildCount(){return children.size();}
 public void addView(View v,int i,ViewGroup.LayoutParams p){children.add(i,v);}

 public void addView(View v,ViewGroup.LayoutParams l){child=v;children.add(v);}
 public static class LayoutParams extends ViewGroup.LayoutParams{
  public int topMargin;
  public LayoutParams(int w,int h){super(w,h);}
 }
}
