package com.dubaocheng.toolkit;

import java.util.Calendar;
import java.util.GregorianCalendar;
import java.util.Locale;
import java.util.TimeZone;

/** Small timezone-independent ISO calendar date; Android app supports API 24. */
final class CivilDate {
 private static final long DAY=86_400_000L;
 private static final TimeZone UTC=TimeZone.getTimeZone("UTC");
 private final long ordinal;
 private final int year,month,day;
 private CivilDate(Calendar c){ordinal=c.getTimeInMillis()/DAY;year=c.get(Calendar.YEAR);month=c.get(Calendar.MONTH)+1;day=c.get(Calendar.DAY_OF_MONTH);}
 static CivilDate of(int y,int m,int d){
  if(y<1||y>9999)throw new IllegalArgumentException("year");
  GregorianCalendar c=new GregorianCalendar(UTC,Locale.ROOT);c.setGregorianChange(new java.util.Date(Long.MIN_VALUE));c.clear();c.setLenient(false);c.set(y,m-1,d,0,0,0);
  return new CivilDate(c);
 }
 static CivilDate parse(String s){
  if(s==null||!s.matches("[0-9]{4}-[0-9]{2}-[0-9]{2}"))throw new IllegalArgumentException("date");
  return of(Integer.parseInt(s.substring(0,4)),Integer.parseInt(s.substring(5,7)),Integer.parseInt(s.substring(8,10)));
 }
 static CivilDate now(){Calendar c=Calendar.getInstance();return of(c.get(Calendar.YEAR),c.get(Calendar.MONTH)+1,c.get(Calendar.DAY_OF_MONTH));}
 CivilDate plusDays(int n){
  GregorianCalendar c=new GregorianCalendar(UTC,Locale.ROOT);c.setGregorianChange(new java.util.Date(Long.MIN_VALUE));c.setTimeInMillis((ordinal+n)*DAY);return new CivilDate(c);
 }
 boolean isBefore(CivilDate other){return ordinal<other.ordinal;}
 boolean isAfter(CivilDate other){return ordinal>other.ordinal;}
 long daysUntil(CivilDate other){return other.ordinal-ordinal;}
 int getYear(){return year;}
 int getMonthValue(){return month;}
 int getDayOfMonth(){return day;}
 @Override public String toString(){return String.format(Locale.ROOT,"%04d-%02d-%02d",year,month,day);}
}
