package com.dubaocheng.toolkit;

import java.util.ArrayList;
import java.util.regex.Pattern;

final class VoicePolicy {
    private static final Pattern ASK = Pattern.compile("(?is)(想听|想聽|听听|聽聽|听一下|聽一下|发(?:给我)?|發(?:給我)?|回|来|來|用|可以|能不能|能否|可不可以|说|說|读|讀).{0,7}(语音|語音|声音|聲音|出声|出聲)|(?:voice|audio).{0,12}(?:reply|please|note)|(?:send|reply|speak).{0,14}(?:voice|audio)|^(?:语音|語音|voice)[!！?？ ]*$");
    private static final Pattern NO = Pattern.compile("(?is)(别|別|不要|不用|不想|无需|無需|不必).{0,8}(语音|語音|声音|聲音)|(?:no|not|don't).{0,10}(?:voice|audio)");
    private VoicePolicy() {}
    static String kind(int count, String user) {
        if (!NO.matcher(user).find() && ASK.matcher(user.trim()).find()) return "requested";
        return count == 30 ? "egg" : "";
    }
    static int nextCount(int before) { return before >= 0 && before < 30 ? before+1 : 1; }
    static String[] split(String original) {
        if (original.isEmpty() || original.indexOf('`') != -1) return new String[]{original};
        ArrayList<String> parts = new ArrayList<>();
        int start = 0;
        int parens = 0;
        for (int i=0; i<original.length() && parts.size()<2; i++) {
            char c=original.charAt(i);
            if (c=='(' || c=='（' || c=='[' || c=='【' || c=='“' || c=='「') parens++;
            if ((c==')' || c=='）' || c==']' || c=='】' || c=='”' || c=='」') && parens>0) parens--;
            if (parens != 0) continue;
            boolean stop="。！？!?".indexOf(c)>=0 || (c=='.' && i+1<original.length() && Character.isWhitespace(original.charAt(i+1)));
            if (!stop) continue;
            while(i+1<original.length() && "。！？!?".indexOf(original.charAt(i+1))>=0) i++;
            String chunk=original.substring(start,i+1).trim();
            String remainder=original.substring(i+1).trim();
            if (chunk.isEmpty() || remainder.isEmpty()) continue;
            parts.add(chunk);
            start=i+1;
        }
        parts.add(original.substring(start).trim());
        return parts.toArray(new String[parts.size()]);
    }
}

