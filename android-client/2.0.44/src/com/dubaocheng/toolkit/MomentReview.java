package com.dubaocheng.toolkit;

import android.app.AlertDialog;
import android.net.Uri;
import android.view.View;
import android.view.ViewGroup;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import org.json.JSONArray;
import org.json.JSONObject;

final class MomentReview {
    private static final String PATH="/api/friend-media";
    private static final int PAPER=0xfffaf5ff, YELLOW=0xffffea95, MUTED=0xff645276, INK=0xff241a36, LINE=0xffe4d8ef;
    private final MainActivity a;
    private final String owner;
    private AlertDialog dialog;
    private LinearLayout items;
    private TextView note, more;
    private JSONObject cursor;
    private boolean loading, mutating;

    static void attach(MainActivity a, LinearLayout parent, TextView bell) {
        if (!a.loggedIn()) return;
        String owner=a.api.username();
        a.api.get(PATH+"?mode=review_access",(data,error)->{
            if(error!=null || data==null || !data.optBoolean("can_review",false) ||
                !a.loggedIn() || !owner.equals(a.api.username()) || !parent.isAttachedToWindow() ||
                bell.getParent()!=parent)return;
            LinearLayout bar=a.row();
            int index=parent.indexOfChild(bell);
            ViewGroup.LayoutParams height=bell.getLayoutParams();
            parent.removeView(bell);
            parent.addView(bar,index,height);
            bar.addView(bell,new LinearLayout.LayoutParams(0,-2,1));
            TextView review=a.button("审核",PAPER,()->new MomentReview(a,owner).open());
            review.setContentDescription("审核朋友圈");
            LinearLayout.LayoutParams size=new LinearLayout.LayoutParams(-2,-2);
            size.leftMargin=a.dp(8);
            bar.addView(review,size);
        });
    }
    private MomentReview(MainActivity a,String owner){this.a=a;this.owner=owner;}
    private boolean current(){return dialog!=null && dialog.isShowing() && !a.isFinishing() &&
        a.loggedIn() && owner.equals(a.api.username());}
    private void open(){
        if(!a.loggedIn() || !owner.equals(a.api.username()))return;
        ScrollView scroll=new ScrollView(a);LinearLayout content=a.column();
        content.setPadding(a.dp(16),a.dp(8),a.dp(16),a.dp(6));scroll.addView(content);
        note=a.label("",14,MUTED,false);content.addView(note);
        items=a.column();content.addView(items);
        more=a.button("加载更多",PAPER,()->load(true));
        more.setVisibility(View.GONE);content.addView(more);
        dialog=new AlertDialog.Builder(a).setTitle("待审核的朋友圈").setView(scroll)
            .setNegativeButton("关闭",null).setNeutralButton("刷新",null).create();
        dialog.show();
        dialog.getButton(AlertDialog.BUTTON_NEUTRAL).setOnClickListener(v->load(false));
        load(false);
    }
    private void load(boolean append){
        if(!current() || loading || mutating || (append && cursor==null))return;
        loading=true;note.setText("正在加载待审核动态…");more.setEnabled(false);
        String path=PATH+"?mode=pending_review";
        if(append)path+="&before="+Uri.encode(cursor.optString("created_at"))+"&prior="+Uri.encode(cursor.optString("id"));
        a.api.get(path,(data,error)->{
            if(!current())return;
            loading=false;more.setEnabled(true);
            if(error!=null||data==null){
                items.removeAllViews();cursor=null;more.setVisibility(View.GONE);
                note.setText(error==null?"暂时无法读取，请刷新重试。":error);return;
            }
            if(!append)items.removeAllViews();
            JSONArray rows=data.optJSONArray("items");
            if(rows!=null)for(int i=0;i<rows.length();i++){
                JSONObject row=rows.optJSONObject(i);
                if(row!=null && "pending".equals(row.optString("status")))items.addView(card(row));
            }
            cursor=rows!=null && rows.length()>0 ? rows.optJSONObject(rows.length()-1):null;
            more.setVisibility(cursor!=null && data.optBoolean("has_more")?View.VISIBLE:View.GONE);
            note.setText(items.getChildCount()==0?"目前没有待审核的动态。":"");
        });
    }
    private LinearLayout card(JSONObject post){
        LinearLayout block=a.column();
        block.setPadding(a.dp(11),a.dp(9),a.dp(11),a.dp(10));
        block.setBackground(a.card(PAPER,12,LINE));
        LinearLayout.LayoutParams margin=new LinearLayout.LayoutParams(-1,-2);
        margin.topMargin=a.dp(8);block.setLayoutParams(margin);
        String ts=post.optString("created_at").replace('T',' ');
        block.addView(a.label(post.optString("nickname",post.optString("username"))+
            (ts.length()>=16?"  ·  "+ts.substring(0,16):""),13,MUTED,true));
        String body=post.optString("body");
        if(!body.isEmpty())block.addView(a.label(body,16,INK,false));
        JSONArray images=post.optJSONArray("photos");
        if(images!=null && images.length()>0){
            LinearLayout strip=a.row();
            for(int i=0;i<Math.min(images.length(),3);i++){
                JSONObject image=images.optJSONObject(i); if(image==null)continue;
                String id=image.optString("id");
                ImageView img=new ImageView(a);img.setScaleType(ImageView.ScaleType.CENTER_CROP);
                img.setContentDescription("查看动态照片 "+(i+1));a.api.photo(img,id);
                img.setOnClickListener(v->{
                    if(!current())return;
                    ImageView full=new ImageView(a);full.setAdjustViewBounds(true);full.setMinimumHeight(a.dp(170));
                    a.api.photo(full,id,false);
                    new AlertDialog.Builder(a).setView(full).setPositiveButton("关闭",null).show();
                });
                LinearLayout.LayoutParams size=new LinearLayout.LayoutParams(0,a.dp(85),1);
                size.rightMargin=a.dp(4);strip.addView(img,size);
            }
            block.addView(strip);
        }
        LinearLayout actions=a.row(); TextView[] pair=new TextView[2];
        pair[0]=a.button("通过",YELLOW,()->decide(post,"published",pair));
        pair[1]=a.button("不通过",PAPER,()->decide(post,"rejected",pair));
        for(TextView b:pair){
            LinearLayout.LayoutParams size=new LinearLayout.LayoutParams(0,-2,1);
            size.topMargin=a.dp(7);size.rightMargin=a.dp(4);actions.addView(b,size);
        }
        block.addView(actions);
        return block;
    }
    private void decide(JSONObject post,String verdict,TextView[] buttons){
        if(!current() || loading || mutating)return;
        mutating=true;
        for(TextView b:buttons)b.setEnabled(false);
        a.api.post(PATH,MainActivity.json("action","review_pending","id",post.optString("id"),"status",verdict),(out,error)->{
            if(!current())return;
            mutating=false;
            if(error!=null || out==null || !"ok".equals(out.optString("status"))){
                for(TextView b:buttons)b.setEnabled(true);
                if(error!=null && (error.contains("没有登录")||error.contains("不能进行")||error.contains("请登录"))){
                    items.removeAllViews();cursor=null;more.setVisibility(View.GONE);
                }
                if(error!=null&&error.contains("已处理")){load(false);return;}
                note.setText(error==null?"操作没有完成，请重试。":error);return;
            }
            load(false);
        });
    }
}
