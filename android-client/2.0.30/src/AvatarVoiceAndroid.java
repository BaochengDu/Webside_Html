package com.dubaocheng.toolkit;

import android.content.Context;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.media.AudioAttributes;
import android.media.MediaPlayer;
import android.os.Handler;
import android.os.Looper;
import android.util.Base64;
import android.view.Gravity;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;
import org.json.JSONArray;
import org.json.JSONObject;

import java.io.File;
import java.io.FileOutputStream;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.Random;
import java.util.UUID;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

final class AvatarVoiceAndroid {
    private static final String PEER = "ai:avatar";
    private static final String PREFIX = "[[tongchat-ai-voice:v1]]";
    private static final String KIND = "_tongchatSpeechKind";
    private static final Handler MAIN = new Handler(Looper.getMainLooper());
    private static final ExecutorService IO = Executors.newSingleThreadExecutor();
    private static final Random RANDOM = new Random();
    private static MediaPlayer player;
    private static String playing;

    static void submitted(ChatUi ui, String peer, String owner, String user, JSONObject pending) {
        if (!PEER.equals(peer) || owner.isEmpty()) return;
        String key = "avatar_voice_send_count@" + owner;
        int n = VoicePolicy.nextCount(ui.local.getInt(key, 0));
        ui.local.edit().putInt(key,n).apply();
        try { pending.put(KIND,VoicePolicy.kind(n,user)); } catch (Exception ignored) {}
    }

    static String pace(final ChatUi ui, final String owner, String peer, JSONObject pending, String reply) {
        if (!PEER.equals(peer) || owner.isEmpty()) return reply;
        final long session = ui.a.api.chatGeneration();
        String[] parts = VoicePolicy.split(reply);
        int delay=0;
        for (int i=1; i<parts.length; i++) {
            final String part=parts[i];
            delay += 2000+RANDOM.nextInt(3001);
            MAIN.postDelayed(new Runnable() {
                public void run() { append(ui, owner, session, part, true); }
            },delay);
        }
        final String kind=pending.optString(KIND);
        if (!kind.isEmpty()) {
            final int pick=RANDOM.nextInt(1000000);
            MAIN.postDelayed(new Runnable() {
                public void run() { fetch(ui,owner,session,kind,pick); }
            }, Math.max(delay+1000, (kind.equals("requested")?10000:7000)+RANDOM.nextInt(6001)));
        }
        return parts[0];
    }

    private static boolean same(ChatUi ui,String owner,long session) {
        return session==ui.a.api.chatGeneration() && owner.equals(ui.a.api.username());
    }

    private static void append(ChatUi ui,String owner,long session,String body,boolean upload) {
        if (!same(ui,owner,session)) return;
        JSONObject row=ChatUi.localMessage(body,false,System.currentTimeMillis());
        ui.disk.ingest(owner,PEER,new JSONArray().put(row),false,upload);
        if (upload) ui.onSignedIn();
        if (PEER.equals(ui.activePeer) && "chat".equals(ui.detailMode) && !ui.sending) ui.reloadHistory(true);
    }

    private static void fetch(final ChatUi ui,final String owner,final long session,final String kind,final int pick) {
        if (!same(ui,owner,session)) return;
        IO.execute(new Runnable() {
            public void run() {
                File file = null;
                try {
                    if (!same(ui,owner,session)) return;
                    JSONObject result=ui.a.api.get("/api/avatar-voice?kind="+kind+"&pick="+pick);
                    if (!same(ui,owner,session) || result==null || !"audio/mpeg".equals(result.optString("mime"))) return;
                    int ms=result.optInt("duration_ms");
                    String audio=result.optString("audio_b64"), transcript=result.optString("transcript").trim();
                    if (ms<=0 || ms>60000 || transcript.isEmpty() || transcript.length()>1200 || audio.isEmpty() || audio.length()>1024*1024) return;
                    byte[] bytes=Base64.decode(audio,Base64.DEFAULT);
                    if (bytes.length<32) return;
                    File dir=directory(ui.a,owner);
                    if (dir==null || (!dir.isDirectory() && !dir.mkdirs())) return;
                    String id=UUID.randomUUID().toString();
                    file=new File(dir,id+".mp3");
                    try (FileOutputStream out=new FileOutputStream(file)) {out.write(bytes);}
                    final File saved=file;
                    final String body=PREFIX+new JSONObject().put("file",id).put("ms",ms).put("transcript",transcript);
                    MAIN.post(new Runnable() {
                        public void run() {
                            if (!same(ui,owner,session)) {saved.delete();return;}
                            try {append(ui,owner,session,body,false);}
                            catch(RuntimeException e){saved.delete();}
                        }
                    });
                } catch (Exception ignored) {if(file!=null)file.delete();}
            }
        });
    }

    static String preview(String body) {return localAudio(body)?"[语音]":body;}

    static boolean localAudio(String body) {return body!=null && body.startsWith(PREFIX);}

    private static File directory(Context c,String owner) {
        try {
            byte[] digest=MessageDigest.getInstance("SHA-256").digest(owner.getBytes(StandardCharsets.UTF_8));
            String id=Base64.encodeToString(digest,Base64.URL_SAFE|Base64.NO_WRAP|Base64.NO_PADDING);
            return new File(new File(c.getCacheDir(),"avatar-ai-voice"),id);
        } catch (Exception e) { return null; }
    }

    static View bubble(final ChatUi ui,JSONObject msg) {
        if (!PEER.equals(ui.activePeer) || msg.optBoolean("mine")) return null;
        String body=msg.optString("body");
        if (!localAudio(body)) return null;
        JSONObject v;
        try {v=new JSONObject(body.substring(PREFIX.length()));}catch(Exception e){v=new JSONObject();}
        final String transcript=v.optString("transcript").trim();
        String id=v.optString("file");
        File dir=directory(ui.a,ui.a.api.username());
        final File file=(dir!=null && id.matches("[a-f0-9-]{36}"))?new File(dir,id+".mp3"):null;
        int sec=Math.max(1,(v.optInt("ms")+999)/1000);

        Context c=ui.a;
        LinearLayout stack=new LinearLayout(c);
        stack.setOrientation(LinearLayout.VERTICAL);
        TextView label=text(c,"Bowen 分身 · AI合成",11,ui.muted());
        stack.addView(label);
        LinearLayout bar=new LinearLayout(c);
        bar.setGravity(Gravity.CENTER_VERTICAL);
        stack.addView(bar);
        final TextView speech=text(c,"◖))  "+sec+"″",16,ui.ink());
        speech.setTypeface(null,Typeface.BOLD);
        speech.setContentDescription("播放或停止 AI 合成语音，"+sec+" 秒");
        speech.setPadding(ui.dp(13),ui.dp(6),ui.dp(13),ui.dp(6));
        speech.setBackground(shape(ui.card(),ui.dp(13)));
        bar.addView(speech);
        speech.setOnClickListener(new View.OnClickListener(){
            public void onClick(View view){play(ui.a,file);}
        });

        final TextView words=text(c,transcript,14,ui.ink());
        words.setMaxWidth(ui.dp(235));
        words.setTextIsSelectable(true);
        words.setVisibility(View.GONE);
        if (!transcript.isEmpty()) {
            TextView convert=text(c,"转文字",10,ui.ink());
            convert.setGravity(Gravity.CENTER);
            convert.setContentDescription("转文字，显示或隐藏");
            convert.setBackground(shape((ui.muted() & 0x00ffffff)|0x23000000,ui.dp(16)));
            LinearLayout.LayoutParams p=new LinearLayout.LayoutParams(ui.dp(41),ui.dp(30));
            p.leftMargin=ui.dp(7);
            bar.addView(convert,p);
            convert.setOnClickListener(new View.OnClickListener(){
                public void onClick(View view){words.setVisibility(words.getVisibility()==View.VISIBLE?View.GONE:View.VISIBLE);}
            });
        }
        int ink=ui.ink();
        int gray=android.graphics.Color.red(ink)>145?0xff303037:0xffeeeeef;
        words.setBackground(shape(gray,ui.dp(11)));
        words.setPadding(ui.dp(11),ui.dp(7),ui.dp(11),ui.dp(7));
        LinearLayout.LayoutParams transcriptLayout=new LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.WRAP_CONTENT,LinearLayout.LayoutParams.WRAP_CONTENT);
        transcriptLayout.topMargin=ui.dp(5);
        stack.addView(words,transcriptLayout);
        return stack;
    }

    private static TextView text(Context context,String title,int size,int color){
        TextView view=new TextView(context);
        view.setText(title);
        view.setTextSize(size);
        view.setTextColor(color);
        return view;
    }

    private static GradientDrawable shape(int color,int radius) {
        GradientDrawable d=new GradientDrawable();
        d.setColor(color);
        d.setCornerRadius(radius);
        return d;
    }

    static void stop() {
        MediaPlayer old=player;
        player=null;
        playing=null;
        if(old!=null)try{old.release();}catch(RuntimeException ignored){}
    }

    private static void play(final Context c,File file) {
        if(file==null || !file.isFile()){Toast.makeText(c,"这条语音缓存已清理，可以查看文字。",Toast.LENGTH_SHORT).show();return;}
        String path=file.getAbsolutePath();
        if(path.equals(playing)){stop();return;}
        stop();
        try {
            final MediaPlayer p=new MediaPlayer();
            player=p;playing=path;
            p.setAudioAttributes(new AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA).setContentType(AudioAttributes.CONTENT_TYPE_SPEECH).build());
            p.setDataSource(path);
            p.setOnPreparedListener(new MediaPlayer.OnPreparedListener(){public void onPrepared(MediaPlayer m){if(player==m)m.start();}});
            p.setOnCompletionListener(new MediaPlayer.OnCompletionListener(){public void onCompletion(MediaPlayer m){if(player==m)stop();}});
            p.setOnErrorListener(new MediaPlayer.OnErrorListener(){public boolean onError(MediaPlayer m,int w,int e){if(player==m){stop();Toast.makeText(c,"语音暂时无法播放。",Toast.LENGTH_SHORT).show();}return true;}});
            p.prepareAsync();
        }catch(Exception e){stop();Toast.makeText(c,"语音暂时无法播放。",Toast.LENGTH_SHORT).show();}
    }
}
