package android.widget;
import android.view.View;
public class TextView extends View {
 public CharSequence label;
 public int visibility;
 public void setText(CharSequence s){label=s;}
 public void setVisibility(int i){visibility=i;}
 public void setMaxLines(int i){}
}
