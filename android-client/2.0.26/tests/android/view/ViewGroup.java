package android.view;
import java.util.*;
public class ViewGroup extends View implements ViewParent {
 public static class LayoutParams{public LayoutParams(int w,int h){}}
 public final ArrayList<View> entries=new ArrayList<>();
 public void addView(View v){entries.add(v);v.parent=this;}
 public void addView(View v,LayoutParams lp){addView(v);}
 public void removeView(View v){entries.remove(v);v.parent=null;}
 public void removeAllViews(){for(View v:entries)v.parent=null;entries.clear();}
}
