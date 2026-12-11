package android.widget;
import android.view.View;
public class TextView extends View {
 public CharSequence text;
 public TextView(String t){text=t;}
 public void setText(CharSequence s){text=s;}
 public void setGravity(int g){}
}
