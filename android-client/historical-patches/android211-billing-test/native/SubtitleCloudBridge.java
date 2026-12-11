package com.dubaocheng.toolkit;

import android.app.AlertDialog;
import android.util.Base64;
import java.io.IOException;
import java.math.BigInteger;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.Executors;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Future;
import org.json.JSONArray;
import org.json.JSONObject;

/** One authenticated, cost-capped job at a time; no storage of media, captions or credentials.
 * The OS confirmation is the only path to a grant. Javascript cannot mint or extend one. */
final class SubtitleCloudBridge {
    interface Sink { void post(JSONObject data); }
    private static final ExecutorService IO=Executors.newSingleThreadExecutor();
    private static final ExecutorService QUOTES=Executors.newFixedThreadPool(4);
    // Turn on only after verified provider prices, new routes, ledger and replay pass staging.
    static final boolean RELEASE_ENABLED=true;
    private static final String DISABLED="云端计费暂未开放。本机识别和手动译文不受影响。";
    private final MainActivity host;
    private final Api api;
    private final Sink sink;
    private final Map<String,Boolean> caps=new HashMap<>();
    private AlertDialog confirmation;
    private volatile Grant grant;
    private volatile int epoch;
    private long stamp;
    private String owner="";
    private boolean busy,capsChecked;
    private volatile boolean closed;
    SubtitleCloudBridge(MainActivity a,Sink sink){host=a;api=a.api;this.sink=sink;}
    private static final class Batch {
        final String id;
        final SubtitleCloudProtocol.Quote quote;
        Batch(String id,SubtitleCloudProtocol.Quote quote){this.id=id;this.quote=quote;}
    }
    private static final class Grant {
        final SubtitleCloudProtocol.Plan plan;
        final Batch[] batches;
        final String publicId=UUID.randomUUID().toString();
        final String owner;
        final long stamp,expires;
        final BigInteger cap,estimate;
        int next;
        BigInteger used=BigInteger.ZERO;
        Grant(SubtitleCloudProtocol.Plan p,Batch[] b,String o,long s){
            plan=p;batches=b;owner=o;stamp=s;
            BigInteger totalCap=BigInteger.ZERO,totalEstimate=BigInteger.ZERO;
            long until=Long.MAX_VALUE;
            for(Batch batch:b){
                totalCap=totalCap.add(batch.quote.cap);
                totalEstimate=totalEstimate==null||batch.quote.estimate==null?null:totalEstimate.add(batch.quote.estimate);
                until=Math.min(until,batch.quote.expires);
            }
            cap=totalCap;estimate=totalEstimate;expires=until;
        }
    }
    void close(){
        closed=true;grant=null;epoch++;
        if(confirmation!=null){confirmation.dismiss();confirmation=null;}
    }
    private boolean same(String handle,long stamp){
        return !closed&&!host.isFinishing()&&!host.isDestroyed()&&!handle.isEmpty()
            &&handle.equals(api.username())&&stamp==api.subtitleCloudSession();
    }
    private boolean permits(String tool){
        return RELEASE_ENABLED&&capsChecked&&Boolean.TRUE.equals(caps.get(tool))&&same(owner,stamp);
    }
    void accept(String text){
        if(closed||text==null||text.length()>530000)return;
        final JSONObject args;try{args=new JSONObject(text);}catch(Exception ignored){return;}
        int id=args.optInt("id",-1);
        if(id<1)return;
        String op=args.optString("op");
        if("close".equals(op)){
            epoch++;if(confirmation!=null){confirmation.dismiss();confirmation=null;}grant=null;return;
        }
        if("capabilities".equals(op)){capabilities(id);return;}
        if("recover".equals(op)){recover(id);return;}
        if("receipt_seen".equals(op)){seen(id,args);return;}
        String tool=args.optString("tool");
        if(!SubtitleCloudProtocol.tool(tool)){error(id,"不支持此云端字幕操作。");return;}
        if(!permits(tool)){error(id,DISABLED);return;}
        if(busy){error(id,"已有一项云端请求在处理。");return;}
        try{
            if("quote".equals(op))quote(id,new SubtitleCloudProtocol.Plan(tool,args.optString("target"),args.optJSONArray("counts")));
            else if("run".equals(op))run(id,tool,args);
            else error(id,"不支持此云端字幕操作。");
        }catch(Exception e){error(id,"字幕数据超出本次范围。");}
    }
    // Holds only the signed quote, job ID and tool, never audio, captions or credentials.
    // App-private preferences have backups disabled in the manifest.
    private android.content.SharedPreferences receipts(){
        return host.getSharedPreferences("subtitle_demo_receipt_v1",0);
    }
    private JSONObject pending(String who)throws Exception{
        String row=receipts().getString(who,null);
        return row==null?null:new JSONObject(row);
    }
    private boolean remember(Grant j,Batch b,String tool)throws Exception{
        if(pending(j.owner)!=null)return false;
        return receipts().edit().putString(j.owner,MainActivity.json("job",b.id,"tool",tool,"quote",b.quote.token,"expires",j.expires).toString()).commit();
    }
    private String recoverableSeen="";
    private void seen(int id,JSONObject args){
        if(!RELEASE_ENABLED||busy||!same(owner,stamp)){error(id,"当前不能确认回执。");return;}
        final String who=owner;final long generation=stamp;
        final String job=args.optString("receipt_id");
        if(!SubtitleCloudProtocol.uuid(job)||!job.equals(recoverableSeen)){error(id,"回执已失效，请先查询。");return;}
        busy=true;
        IO.execute(()->{
            boolean removed=false;
            try{JSONObject row=pending(who);removed=row==null||(same(who,generation)&&job.equals(row.optString("job"))&&receipts().edit().remove(who).commit());}catch(Exception ignored){}
            final boolean ok=removed;
            host.runOnUiThread(()->{busy=false;if(!same(who,generation))return;
                if(ok){recoverableSeen="";reply(id,MainActivity.json("seen",true));}
                else error(id,"无法在本机确认回执，请再试。");
            });
        });
    }
    private void recover(int id){
        if(busy||!RELEASE_ENABLED||!same(owner,stamp)){error(id,"请登录后再查询回执。");return;}
        final String who=owner;final long generation=stamp;busy=true;
        IO.execute(()->{
            JSONObject out=null;String failure=null;
            try{
                JSONObject row=pending(who);
                if(row==null)out=MainActivity.json("state","none");
                else{
                    String job=row.getString("job"),tool=row.getString("tool");
                    JSONObject res=SubtitleCloudApi.status(api,tool,row.getString("quote"),job,who,generation);
                    String state=res.optString("settlement_state");
                    if(state.isEmpty()&&res.has("charge_quanta"))state="paid";
                    out=MainActivity.json("state",state,"receipt_id",job,"tool",tool);
                    for(String k:new String[]{"charge_quanta","balance_quanta","cues","translations"})
                      if(res.has(k)&&!res.isNull(k))out.put(k,res.get(k));
                }
            }catch(Exception e){failure="暂时查不到此前的云端回执，不会自动重跑。";}
            final JSONObject result=out;final String err=failure;
            host.runOnUiThread(()->{
                busy=false;if(!same(who,generation))return;
                if(result==null){error(id,err);return;}
                String state=result.optString("state");
                if("paid".equals(state)||"paid_result_expired".equals(state)||"released".equals(state)||"not_launched".equals(state))
                    recoverableSeen=result.optString("receipt_id");
                reply(id,result);
            });
        });
    }
    private void capabilities(int id){
        if(busy){error(id,"已有一项云端请求在处理。");return;}
        owner=api.username();stamp=api.subtitleCloudSession();capsChecked=false;caps.clear();
        if(!RELEASE_ENABLED||!same(owner,stamp)){capReply(id,false,false,owner.isEmpty()?"登录后可查看云端选项。本机识别无需登录。":DISABLED);return;}
        final String who=owner;final long generation=stamp;
        busy=true;
        IO.execute(()->{
            boolean asr=false,translation=false;
            try{asr=SubtitleCloudProtocol.supported(SubtitleCloudApi.capabilities(api,"asr",who,generation));}catch(Exception ignored){}
            try{translation=SubtitleCloudProtocol.supported(SubtitleCloudApi.capabilities(api,"translation",who,generation));}catch(Exception ignored){}
            final boolean baidu=asr, ds=translation;
            host.runOnUiThread(()->{
                busy=false;if(closed)return;
                if(!same(who,generation)){capReply(id,false,false,"账号已变更，请重新打开字幕工具。");return;}
                caps.put("asr",baidu);caps.put("translation",ds);capsChecked=true;
                capReply(id,baidu,ds,baidu||ds?"内测模拟：不上传内容、不扣钱包里的潼币。本机识别仍可免费使用。":DISABLED);
            });
        });
    }
    private void quote(int id,SubtitleCloudProtocol.Plan plan){
        if(!host.hasWindowFocus()||confirmation!=null){error(id,"请保持字幕工作台在前台，再试一次。");return;}
        grant=null;
        final String who=owner;final long generation=stamp;final int version=++epoch;busy=true;
        IO.execute(()->{
            Grant offered=null;String problem=null;ArrayList<Future<Batch>> requests=new ArrayList<>();
            try{
                if(pending(who)!=null){
                    host.runOnUiThread(()->{busy=false;if(same(who,generation))error(id,"上一次云端扣币待核对，请先点「查询上次云端任务」。");});
                    return;
                }
                for(int index=0;index<plan.batches.length;index++){
                    final int n=index;final String request=UUID.randomUUID().toString();
                    requests.add(QUOTES.submit(()->{
                        if(version!=epoch||!same(who,generation))throw new InterruptedException();
                        JSONObject data=SubtitleCloudApi.quote(api,plan.tool,plan.metadata(n),request,who,generation);
                        return new Batch(request,new SubtitleCloudProtocol.Quote(data,System.currentTimeMillis()));
                    }));
                }
                Batch[] b=new Batch[requests.size()];
                for(int i=0;i<b.length;i++)b[i]=requests.get(i).get();
                offered=new Grant(plan,b,who,generation);
                if(offered.expires-System.currentTimeMillis()<5000)throw new IllegalStateException();
            }catch(Exception e){
                for(Future<Batch> request:requests)request.cancel(true);
                problem=failure(e.getCause() instanceof Exception?(Exception)e.getCause():e,"暂时无法获得可靠估价，没有上传任何音频或文字。");offered=null;
            }
            final Grant q=offered;final String err=problem;
            host.runOnUiThread(()->{
                busy=false;if(version!=epoch||!same(who,generation))return;
                if(q==null){error(id,err);return;}
                if(!host.hasWindowFocus()){error(id,"估价已失效，请回到页面再试。");return;}
                String price=(q.estimate==null?"":("预计约 "+SubtitleCloudProtocol.coins(q.estimate,false)+" 测试潼币，"))
                    +"本次最高不超过 "+SubtitleCloudProtocol.coins(q.cap,true)+" 测试潼币。";
                AlertDialog d=new AlertDialog.Builder(host)
                    .setTitle("asr".equals(plan.tool)?"内测 · 确认识别费用":"内测 · 确认翻译费用")
                    .setMessage("本次仅模拟"+("asr".equals(plan.tool)?"音频识别":"字幕翻译")+"，内容不会离开手机。\n\n"+price
                        +"站内定价：识别每分钟 0.02 潼币，翻译每千个计费字符 0.01 潼币，按实际提交量计算。只扣成功处理的批次；取消会停止尚未发送的批次。")
                    .setNegativeButton("取消",(x,y)->error(id,"已取消，未上传。"))
                    .setPositiveButton("确认模拟扣费",(x,y)->{
                        if(!same(who,generation)||q.expires-System.currentTimeMillis()<1000){error(id,"估价已过期，没有上传。");return;}
                        grant=q;
                        reply(id,MainActivity.json("grant",grant.publicId,"count",grant.batches.length));
                    }).create();
                confirmation=d;
                d.setOnCancelListener(x->error(id,"已取消，未上传。"));
                d.setOnDismissListener(x->{if(confirmation==d)confirmation=null;});
                d.show();
            });
        });
    }
    private void run(int id,String tool,JSONObject args)throws Exception{
        Grant job=grant;
        if(job==null||!job.publicId.equals(args.optString("grant"))||!same(job.owner,job.stamp)||
           !tool.equals(job.plan.tool)||job.expires<=System.currentTimeMillis()){
            error(id,"本次同意已失效。请重新询价确认。");return;
        }
        int n=SubtitleCloudProtocol.integer(args.opt("index"),0,job.batches.length-1);
        if(n!=job.next){error(id,"批次状态不一致，没有发送。");return;}
        Batch batch=job.batches[n];
        final byte[] payload;
        if("asr".equals(tool)){
            String b64=args.optString("pcm");
            int bytes=job.plan.batches[n][0];
            if(b64.length()!=4*((bytes+2)/3)||!b64.matches("[A-Za-z0-9+/]+={0,2}"))throw new IllegalArgumentException();
            payload=Base64.decode(b64,Base64.NO_WRAP);
            if(payload.length!=bytes)throw new IllegalArgumentException();
        }else{
            payload=job.plan.text(n,args.optJSONArray("texts")).toString().getBytes(java.nio.charset.StandardCharsets.UTF_8);
            if(payload.length>30000)throw new IllegalArgumentException();
        }
        busy=true;
        IO.execute(()->{
            if(grant!=job||!same(job.owner,job.stamp)){host.runOnUiThread(()->busy=false);return;}
            JSONObject result=null;String problem=null;
            try{
                if(!remember(job,batch,tool)){
                    host.runOnUiThread(()->{busy=false;if(same(job.owner,job.stamp))error(id,"本机尚有待核对回执，或无法记录本次请求；没有发送。");});
                    return;
                }
                try {
                    result=SubtitleCloudApi.run(api,tool,payload,batch.quote.token,batch.id,job.owner,job.stamp);
                } catch(IOException transport) {
                    // The exact same bytes, quote, and UUID under a server advertising durable replay.
                    // Never retry with a new UUID after an uncertain call, even if the UI reopens.
                    if(transport instanceof Api.Failure||grant!=job||!same(job.owner,job.stamp)||job.expires<=System.currentTimeMillis())throw transport;
                    result=SubtitleCloudApi.run(api,tool,payload,batch.quote.token,batch.id,job.owner,job.stamp);
                }
                if(result==null||!SubtitleCloudProtocol.UNIT_TEXT.equals(result.opt("units_per_coin"))||!"site_fixed_v1".equals(result.opt("basis")))throw new IllegalStateException();
                BigInteger charged=SubtitleCloudProtocol.amount(result.opt("charge_quanta"));
                if(charged.compareTo(batch.quote.cap)>0||job.used.add(charged).compareTo(job.cap)>0)throw new IllegalStateException();
                String field="asr".equals(tool)?"cues":"translations";
                JSONArray rows=result.optJSONArray(field);
                if(rows==null||("translation".equals(tool)&&rows.length()!=job.plan.batches[n].length))throw new IllegalStateException();
                job.used=job.used.add(charged);
                Object rawBalance=result.opt("balance_quanta");
                String balance=null;
                if(rawBalance instanceof String&&((String)rawBalance).matches("0|[1-9][0-9]{0,23}"))
                    balance=(String)rawBalance;
                result=MainActivity.json(field,rows,"charged_units",charged.toString(),"total_charged_units",job.used.toString());
                if(balance!=null)result.put("balance_units",balance);
                result.put("receipt_id",batch.id);
            }catch(Exception e){
                problem=failure(e,"云端处理或扣币状态暂未确认。后续批次没有发送，请先查看账户记录。");result=null;
            }
            final JSONObject out=result;final String err=problem;
            host.runOnUiThread(()->{
                busy=false;if(!same(job.owner,job.stamp)||grant!=job)return;
                if(out==null){grant=null;error(id,err);return;}
                job.next++;if(job.next==job.batches.length)grant=null;
                recoverableSeen=batch.id;
                reply(id,out);
            });
        });
    }
    private static String failure(Exception e,String fallback){
        if(e instanceof Api.Failure){
            int status=((Api.Failure)e).status;
            if(status==401)return "请登录后再使用云端功能。";
            if(status==402)return "测试潼币余额不足。未继续处理。";
            if(status==502)return "模拟服务失败，这一批没扣测试潼币。可查看上次任务回执。";
            if(status==429)return "云端处理较忙。没有继续发送后续批次。";
            if(status==410)return "本次估价已过期。没有继续发送后续批次。";
        }
        return fallback;
    }
    private void capReply(int id,boolean asr,boolean translation,String notice){
        reply(id,MainActivity.json("asr",asr,"translation",translation,"receipt_lookup",RELEASE_ENABLED&&same(owner,stamp),"notice",notice));
    }
    private void error(int id,String text){
        if(!closed)sink.post(MainActivity.json("id",id,"ok",false,"error",text));
    }
    private void reply(int id,JSONObject response){
        if(!closed)sink.post(MainActivity.json("id",id,"ok",true,"data",response));
    }
}
