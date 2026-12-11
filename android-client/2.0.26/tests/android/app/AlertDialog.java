package android.app;
import android.content.Context;import android.content.DialogInterface;
public class AlertDialog {
 public static int dialogs;
 public static class Builder {
  public Builder(Context a){}
  public Builder setTitle(CharSequence s){return this;}
  public Builder setMessage(CharSequence s){return this;}
  public Builder setPositiveButton(CharSequence s,DialogInterface.OnClickListener l){return this;}
  public AlertDialog show(){dialogs++;return new AlertDialog();}
 }
}
