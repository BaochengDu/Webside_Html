package android.widget;
import android.view.View;import android.view.ViewGroup;
public class LinearLayout extends ViewGroup {
 public View child;
 public void addView(View v,ViewGroup.LayoutParams l){child=v;}
 public static class LayoutParams extends ViewGroup.LayoutParams{
  public int topMargin;
  public LayoutParams(int w,int h){super(w,h);}
 }
}
