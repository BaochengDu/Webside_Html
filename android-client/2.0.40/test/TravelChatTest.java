package com.dubaocheng.toolkit;
final class TravelChatTest {
 public static void main(String[] args){
  String id="581b0771-fe53-43dc-b30c-05d860bd0000", mark="[[trip:"+id+"]]";
  if(!id.equals(TravelNative.chatTripId(mark)))throw new AssertionError("legacy");
  if(TravelNative.chatTripId("Hi "+mark)!=null||TravelNative.chatTripId("[[trip:not-id]]")!=null||TravelNative.chatTripId(null)!=null)throw new AssertionError("ordinary text");
  if(!"12月17日".equals(TravelNative.chatDate("2026-12-17","2026-12-17")))throw new AssertionError("same date");
  if(!"12月17日 – 12月19日".equals(TravelNative.chatDate("2026-12-17","2026-12-19")))throw new AssertionError("range");
  if(!TravelNative.chatDate("2026-12-19","2026-12-17").isEmpty())throw new AssertionError("backwards");
  if(!"2026年12月31日 – 2027年1月1日".equals(TravelNative.chatDate("2026-12-31","2027-01-01")))throw new AssertionError("year cross");
  System.out.println("Travel chat marker and dates passed");
 }
}
