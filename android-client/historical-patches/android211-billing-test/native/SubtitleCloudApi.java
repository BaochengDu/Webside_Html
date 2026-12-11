package com.dubaocheng.toolkit;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.Arrays;
import java.util.HashMap;
import java.util.Map;
import java.util.UUID;
import org.json.JSONArray;
import org.json.JSONObject;

/** Private trial adapter. Has no HTTP imports, credentials, wallet API or real charge path. */
final class SubtitleCloudApi {
    private static final long DEMO_COIN=36_000_000_000_000L;
    private static final long STARTING_BALANCE=20L*DEMO_COIN;
    private static final long QUOTE_LIFETIME=240_000L;
    private static final Map<String,Job> JOBS=new HashMap<>();
    private static final Map<String,Long> BALANCE=new HashMap<>();
    private static final class Job {
        String owner,tool,token,target;
        long created,expires,spent; int[] sizes; byte[] fingerprint; JSONObject response;
        boolean released;
    }
    private SubtitleCloudApi(){}
    private static void check(Api a,String owner,long stamp)throws Api.Failure{
        if(a==null||owner==null||owner.isEmpty()||!owner.equals(a.username())||a.subtitleCloudSession()!=stamp||!a.signedIn())
            throw new Api.Failure(401,"测试账号已经切换。");
    }
    static JSONObject capabilities(Api api,String tool,String owner,long stamp)throws Exception{
        check(api,owner,stamp);
        return new JSONObject().put("available",SubtitleCloudProtocol.tool(tool)).put("billing","precise")
           .put("units_per_coin",SubtitleCloudProtocol.UNIT_TEXT).put("metadata_only_quote",true)
           .put("idempotent_replay",true).put("receipt_lookup",true);
    }
    static synchronized JSONObject quote(Api api,String tool,JSONObject sizes,String id,String owner,long stamp)throws Exception{
        check(api,owner,stamp);
        if(!SubtitleCloudProtocol.uuid(id)||JOBS.containsKey(id))throw new Api.Failure(409,"测试报价编号冲突。");
        long now=System.currentTimeMillis();
        JOBS.entrySet().removeIf(e->now-e.getValue().created>30*60_000);
        if(JOBS.size()>=512)throw new Api.Failure(429,"测试任务过多，请重新打开 App。");
        SubtitleCloudProtocol.Plan plan=new SubtitleCloudProtocol.Plan(tool,sizes.optString("target"),sizes.optJSONArray("counts"));
        if(plan.batches.length!=1)throw new Api.Failure(400,"每个测试请求只接受一批。");
        Job j=new Job();j.owner=owner;j.tool=tool;j.target=plan.target;j.sizes=plan.batches[0].clone();
        j.token=UUID.randomUUID().toString();j.created=now;j.expires=now+QUOTE_LIFETIME;
        j.spent=cost(tool,j.sizes);
        JOBS.put(id,j);
        return money().put("quote_token",j.token).put("max_quanta",Long.toString(j.spent)).put("estimate_quanta",Long.toString(j.spent))
          .put("rate_version","local_demo_fixed_v1").put("expires_at",j.expires);
    }
    static long cost(String tool,int[] sizes){
        long n=0;for(int s:sizes)n+=s;
        return Math.multiplyExact(n,"asr".equals(tool)?375_000L:360_000_000L);
    }
    private static JSONObject money()throws Exception{return new JSONObject().put("units_per_coin",SubtitleCloudProtocol.UNIT_TEXT).put("basis","site_fixed_v1");}
    private static boolean matches(Job j,String tool,String token,String owner){
        return j!=null&&j.owner.equals(owner)&&j.tool.equals(tool)&&j.token.equals(token);
    }
    static synchronized JSONObject status(Api a,String tool,String quote,String id,String owner,long stamp)throws Exception{
        check(a,owner,stamp);
        Job j=JOBS.get(id);
        if(j==null)return money().put("settlement_state","not_launched");
        if(!matches(j,tool,quote,owner))throw new Api.Failure(403,"测试回执不属于当前账号。");
        if(j.response!=null)return new JSONObject(j.response.toString());
        return money().put("settlement_state",j.released?"released":"not_launched");
    }
    static synchronized JSONObject run(Api a,String tool,byte[] payload,String quote,String id,String owner,long stamp)throws Exception{
        check(a,owner,stamp);
        Job j=JOBS.get(id);
        if(!matches(j,tool,quote,owner)||j.released||payload==null)throw new Api.Failure(409,"测试报价已失效。");
        byte[] hash=MessageDigest.getInstance("SHA-256").digest(payload);
        if(j.response!=null){
            if(!Arrays.equals(j.fingerprint,hash))throw new Api.Failure(409,"不能变更已处理的测试内容。");
            return new JSONObject(j.response.toString());
        }
        if(System.currentTimeMillis()>=j.expires)throw new Api.Failure(410,"测试报价已过期。");
        JSONArray rows=new JSONArray();
        if("asr".equals(tool)){
            if(payload.length!=j.sizes[0])throw new Api.Failure(400,"音频长度与测试报价不符。");
            rows.put(new JSONObject().put("start",0).put("end",payload.length/32_000.0).put("text","【内测】这是一条模拟识别字幕"));
        } else {
            JSONObject input=new JSONObject(new String(payload,StandardCharsets.UTF_8));
            JSONArray texts=input.optJSONArray("texts");
            if(!j.target.equals(input.optString("target"))||texts==null||texts.length()!=j.sizes.length)
                throw new Api.Failure(400,"字幕与测试报价不符。");
            for(int i=0;i<j.sizes.length;i++){
                String s=texts.optString(i,"");
                if(s.length()!=j.sizes[i]||s.trim().isEmpty())throw new Api.Failure(400,"字幕字数与测试报价不符。");
                if(s.startsWith("【模拟失败】")){j.released=true;throw new Api.Failure(502,"模拟失败，未扣测试潼币。");}
                rows.put("[Test] Simulated translation "+(i+1));
            }
        }
        long left=BALANCE.getOrDefault(owner,STARTING_BALANCE);
        if(j.spent>left)throw new Api.Failure(402,"测试余额不足。");
        JSONObject result=money().put("charge_quanta",Long.toString(j.spent)).put("balance_quanta",Long.toString(left-j.spent))
               .put("asr".equals(tool)?"cues":"translations",rows);
        BALANCE.put(owner,left-j.spent);j.fingerprint=hash;j.response=result;
        return new JSONObject(result.toString());
    }
}
