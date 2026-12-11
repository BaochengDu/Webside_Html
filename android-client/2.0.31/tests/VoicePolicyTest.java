package com.dubaocheng.toolkit;
import java.util.Arrays;
final class VoicePolicyTest {
    static void eq(Object want,Object actual) {
        if (!want.equals(actual)) throw new AssertionError("expected "+want+" got "+actual);
    }
    static void split(String in,String... parts) {eq(Arrays.asList(parts),Arrays.asList(VoicePolicy.split(in)));}
    public static void main(String[] args) {
        split("还行，正常上班。你呢？今天过得怎样？","还行，正常上班。","你呢？","今天过得怎样？");
        split("行。好吗？第三句。第四句。","行。","好吗？","第三句。第四句。");
        split("Version 2.0.29. How's today?","Version 2.0.29.","How's today?");
        split("看这里（这段不用拆。）。下一句。","看这里（这段不用拆。）。","下一句。");
        split("写 `file.js`。 下一句。","写 `file.js`。 下一句。");
        split("就一句。","就一句。");
        eq("",VoicePolicy.kind(29,"今天天气怎么样"));
        eq("",VoicePolicy.kind(9,"别给我发语音"));
        eq("",VoicePolicy.kind(9,"don't send audio"));
        eq("egg",VoicePolicy.kind(30,"今天天气怎么样"));
        eq("requested",VoicePolicy.kind(30,"能不能发条语音"));
        eq("requested",VoicePolicy.kind(5,"我想听听你的声音"));
        eq("requested",VoicePolicy.kind(2,"send an audio note"));
        eq(1,VoicePolicy.nextCount(30));
        eq(30,VoicePolicy.nextCount(29));
        System.out.println("Voice policy tests passed");
    }
}

