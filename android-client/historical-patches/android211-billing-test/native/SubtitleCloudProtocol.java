package com.dubaocheng.toolkit;

import org.json.JSONArray;
import org.json.JSONObject;
import java.math.BigDecimal;
import java.math.BigInteger;
import java.math.RoundingMode;
import java.util.Locale;

/** The staged app/server contract. The old cent-priced endpoints never satisfy this gate. */
final class SubtitleCloudProtocol {
    static final String BILLING="precise", UNIT_TEXT="36000000000000";
    static final int MAX_AUDIO=12*16000*2, MAX_TOTAL_AUDIO=300*16000*2, MAX_BATCHES=60;
    static final int MAX_ROWS=25, MAX_CHARS=4000, MAX_TEXT=600, MAX_TOTAL_TEXT=60000, MAX_TOTAL_ROWS=1500;
    static final BigDecimal QUANTA=new BigDecimal("36000000000000");
    static boolean tool(String x){return "asr".equals(x)||"translation".equals(x);}
    static String path(String x) {
        if("asr".equals(x))return "/api/subtitle-baidu";
        if("translation".equals(x))return "/api/subtitle-translate";
        throw new IllegalArgumentException();
    }
    static boolean target(String x){return "en".equals(x)||"ja".equals(x)||"ko".equals(x)||"es".equals(x)||"fr".equals(x);}
    static boolean uuid(String s){
        return s!=null&&s.matches("[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}");
    }
    static boolean supported(JSONObject x){
        return x!=null&&Boolean.TRUE.equals(x.opt("available"))&&BILLING.equals(x.opt("billing"))&&UNIT_TEXT.equals(x.opt("units_per_coin"))&&
            Boolean.TRUE.equals(x.opt("metadata_only_quote"))&&Boolean.TRUE.equals(x.opt("idempotent_replay"))&&Boolean.TRUE.equals(x.opt("receipt_lookup"));
    }
    static BigInteger amount(Object x){
        if(!(x instanceof String)||!((String)x).matches("0|[1-9][0-9]{0,24}"))throw new IllegalArgumentException();
        return new BigInteger((String)x);
    }
    static int integer(Object x,int min,int max){
        if(!(x instanceof Number))throw new IllegalArgumentException();
        double d=((Number)x).doubleValue();int n=(int)d;
        if(d!=n||n<min||n>max)throw new IllegalArgumentException();
        return n;
    }
    static String coins(BigInteger units,boolean cap){
        if(units.signum()<0)throw new IllegalArgumentException();
        BigDecimal v=new BigDecimal(units).divide(QUANTA,12,cap?RoundingMode.CEILING:RoundingMode.HALF_UP);
        if(!cap&&units.signum()>0&&v.signum()==0)return "低于 0.000000000001";
        return v.stripTrailingZeros().toPlainString();
    }
    static final class Plan {
        final String tool,target;
        final int[][] batches;
        final int size;
        Plan(String tool,String target,JSONArray meta) {
            if(!tool(tool)||meta==null||meta.length()<1||meta.length()>MAX_BATCHES||
                ("translation".equals(tool)&&!target(target)))throw new IllegalArgumentException();
            this.tool=tool;this.target=target;batches=new int[meta.length()][];
            int total=0,lines=0;
            for(int n=0;n<meta.length();n++){
                if("asr".equals(tool)){
                    int bytes=integer(meta.opt(n),2,MAX_AUDIO);
                    if(bytes%2!=0)throw new IllegalArgumentException();
                    batches[n]=new int[]{bytes};total+=bytes;
                }else{
                    JSONArray row=meta.optJSONArray(n);
                    if(row==null||row.length()==0||row.length()>MAX_ROWS)throw new IllegalArgumentException();
                    int[] lens=new int[row.length()];int sum=0;
                    for(int j=0;j<lens.length;j++){lens[j]=integer(row.opt(j),1,MAX_TEXT);sum+=lens[j];}
                    if(sum>MAX_CHARS)throw new IllegalArgumentException();
                    batches[n]=lens;total+=sum;lines+=lens.length;
                }
            }
            if("asr".equals(tool)?total>MAX_TOTAL_AUDIO:total>MAX_TOTAL_TEXT||lines>MAX_TOTAL_ROWS)
                throw new IllegalArgumentException();
            size=total;
        }
        JSONObject metadata(int i) throws Exception {
            JSONArray meta=new JSONArray();
            if(i<0||i>=batches.length)throw new IllegalArgumentException();
            int[] lens=batches[i];
            if("asr".equals(tool))meta.put(lens[0]);
            else{JSONArray row=new JSONArray();for(int n:lens)row.put(n);meta.put(row);}
            JSONObject value=new JSONObject().put("counts",meta);
            if("translation".equals(tool))value.put("target",target);
            return value;
        }
        String description(){
            if("asr".equals(tool))return String.format(Locale.CHINA,"仅发送约 %.1f 秒音频给百度识别，不发送视频画面。",size/(32000.0));
            int lines=0;for(int[] b:batches)lines+=b.length;
            return "仅发送 "+lines+" 条字幕文字给 DeepSeek 翻译，不发送音频、视频或时间轴。";
        }
        JSONObject text(int index,JSONArray items) throws Exception {
            if(!"translation".equals(tool)||index<0||index>=batches.length||items==null||items.length()!=batches[index].length)
                throw new IllegalArgumentException();
            JSONArray copy=new JSONArray();
            for(int i=0;i<items.length();i++){
                Object x=items.opt(i);
                if(!(x instanceof String))throw new IllegalArgumentException();
                String s=(String)x;
                if(s.length()!=batches[index][i]||s.trim().isEmpty())throw new IllegalArgumentException();
                copy.put(s);
            }
            return new JSONObject().put("target",target).put("texts",copy);
        }
    }
    static boolean quoteToken(String x){return x!=null&&x.length()<=4096&&x.matches("[-_A-Za-z0-9.]{1,4096}");}
    static final class Quote {
        final String token;
        final BigInteger estimate, cap;
        final long expires;
        Quote(JSONObject out,long now) {
            if(out==null||!UNIT_TEXT.equals(out.opt("units_per_coin"))||!"site_fixed_v1".equals(out.opt("basis")))throw new IllegalArgumentException();
            token=out.optString("quote_token");cap=amount(out.opt("max_quanta"));
            estimate=out.has("estimate_quanta")?amount(out.opt("estimate_quanta")):null;
            expires=parseExpiry(out.opt("expires_at"));
            String tariff=out.optString("rate_version");
            if(!quoteToken(token)||(estimate!=null&&estimate.compareTo(cap)>0)||
                tariff.isEmpty()||tariff.length()>128||expires-now<5000||expires-now>30*60000L)throw new IllegalArgumentException();
        }
        private static long parseExpiry(Object x){
            if(x instanceof Number)return ((Number)x).longValue();
            if(!(x instanceof String))return -1;
            String text=(String)x;
            if(text.matches("[0-9]{13}"))return Long.parseLong(text);
            for(String f:new String[]{"yyyy-MM-dd'T'HH:mm:ss.SSSXXX","yyyy-MM-dd'T'HH:mm:ssXXX"}){
                java.text.SimpleDateFormat fmt=new java.text.SimpleDateFormat(f,Locale.ROOT);
                fmt.setLenient(false);java.text.ParsePosition cursor=new java.text.ParsePosition(0);
                java.util.Date value=fmt.parse(text,cursor);
                if(value!=null&&cursor.getIndex()==text.length())return value.getTime();
            }
            return -1;
        }
    }
    private SubtitleCloudProtocol(){}
}
