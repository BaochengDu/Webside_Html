package com.dubaocheng.toolkit;

public final class TravelContractTest {
 private static void check(boolean c,String msg){if(!c)throw new AssertionError(msg);}
 public static void main(String[] args){
  long n=2_000_000_000_000L, ttl=48L*3600*1000;
  check(TravelCache.TTL==ttl,"48h");
  check(TravelCache.fresh(n,n-ttl+1),"valid immediately before cutoff");
  check(!TravelCache.fresh(n,n-ttl),"invalid at cutoff");
  check(!TravelCache.fresh(n,n+1),"future stamp refused");
  check(!TravelCache.fresh(n,0),"missing invalid");
  check(CivilDate.parse("2028-02-28").plusDays(2).toString().equals("2028-03-01"),"leap");
  check(CivilDate.parse("2026-03-07").daysUntil(CivilDate.parse("2026-03-09"))==2,"DST-safe");
  check(CivilDate.parse("2026-12-31").plusDays(1).toString().equals("2027-01-01"),"new year");
  try{CivilDate.parse("2026-02-30");throw new AssertionError("date normalized");}catch(IllegalArgumentException expected){}
  for(String s:new String[]{"https://surl.amap.com/a","https://map.baidu.com/x","https://j.map.baidu.com/x","https://map.qq.com/x","https://www.google.com/maps/a","https://maps.apple.com/"}){
    check(TravelNative.mapProvider(s)!=null,"rejected known map "+s);
  }
  for(String s:new String[]{"javascript:1","amapuri://x","https://surl.amap.com.evil.example/x","https://x@surl.amap.com/x","https://surl.amap.com:444/x","https://google.com/notmaps","http://surl.amap.com/x","https://surl.amap.com\\@example.com/x"}){
    check(TravelNative.mapProvider(s)==null,"accepted bad map "+s);
  }
  check(TravelNative.externalToken("ABCD-_01ABCD-_01ABCD-_01ABCD-_01"),"public token accepted");
  check(!TravelNative.externalToken("abcdefghijklmnopqrstuvwxyz012345#"),"token suffix blocked");
  check(!TravelNative.externalToken("a"),"short token blocked");
  check(TravelNative.uuid("ffffffff-1111-2222-3333-000000000000"),"trip key");
  check(!TravelNative.uuid("../travel"),"non-trip key rejected");
  check(TravelNative.inaccessible("denied")&&TravelNative.inaccessible("missing")&&TravelNative.inaccessible("login"),"revocations invalidate cache");
  check(!TravelNative.inaccessible("network"),"transient failures preserve cache");
  System.out.println("Travel (clock/map/date/token/cache/identity) contracts OK");
 }
}
