package com.dubaocheng.toolkit;
import android.Manifest;
import android.app.Activity;
import android.content.pm.PackageManager;
import android.media.AudioRecord;
import android.media.AudioFormat;
import android.media.MediaRecorder;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import java.util.function.Consumer;

final class SpeechCapture {
    static final int PERMISSION=206;
    private final Activity host;
    private final Handler ui=new Handler(Looper.getMainLooper());
    private Job current;
    private boolean requesting;
    private static final class Job{
        final Runnable ready;
        final Consumer<String> done,error;
        volatile boolean end,discard;
        boolean started;
        Job(Runnable ready, Consumer<String> done,Consumer<String> error){this.ready=ready;this.done=done;this.error=error;}
    }
    SpeechCapture(Activity a){host=a;}
    void start(Runnable ready,Consumer<String> done,Consumer<String> error){
        if(current!=null||requesting||host.isFinishing()){error.accept("已有录音在进行");return;}
        current=new Job(ready,done,error);
        if(allowed()){focus();return;}
        requesting=true;
        try{host.requestPermissions(new String[]{Manifest.permission.RECORD_AUDIO},PERMISSION);}
        catch(RuntimeException e){requesting=false;failure(current,"无法请求录音权限");}
    }
    private boolean allowed(){return host.checkSelfPermission(Manifest.permission.RECORD_AUDIO)==PackageManager.PERMISSION_GRANTED;}
    void permission(){
        requesting=false;Job j=current;if(j==null)return;
        if(!allowed()){failure(j,"请在系统设置允许麦克风");return;}
        focus();ui.postDelayed(()->{if(current==j&&!j.started)failure(j,"回到聊天页后再试一次");},2800);
    }
    void focus(){Job j=current;if(j!=null&&!j.started&&!requesting&&host.hasWindowFocus()&&allowed()){j.started=true;new Thread(()->capture(j),"bowen-device-speech").start();}}
    void cancel(){Job j=current;current=null;if(j!=null){j.discard=true;j.end=true;}}
    void stop(){if(current!=null&&current.started)current.end=true;}
    void background(){Job j=current;if(!requesting&&j!=null){j.discard=true;j.end=true;failure(j,"录音已取消");}}
    private void failure(Job j,String s){if(j!=null&&current==j){current=null;j.error.accept(s);}}
    private void capture(Job j){
        AudioRecord active=null; int rate=0, size=0;short[] samples=null;
        String error=null;
        try{
            candidates:for(int source:new int[]{MediaRecorder.AudioSource.VOICE_RECOGNITION,MediaRecorder.AudioSource.MIC})
            for(int hz:new int[]{16000,48000,44100}){
                if(j.discard)break candidates;
                int required=AudioRecord.getMinBufferSize(hz,AudioFormat.CHANNEL_IN_MONO,AudioFormat.ENCODING_PCM_16BIT);
                if(required<1)continue;
                AudioRecord tryRecord=null;
                try{
                    tryRecord=new AudioRecord(source,hz,AudioFormat.CHANNEL_IN_MONO,AudioFormat.ENCODING_PCM_16BIT,Math.max(4096,required));
                    if(tryRecord.getState()!=AudioRecord.STATE_INITIALIZED)continue;
                    tryRecord.startRecording();
                    if(tryRecord.getRecordingState()!=AudioRecord.RECORDSTATE_RECORDING)continue;
                    active=tryRecord;tryRecord=null;rate=active.getSampleRate();break candidates;
                }catch(IllegalArgumentException|IllegalStateException ignored){}finally{if(tryRecord!=null)tryRecord.release();}
            }
            if(j.discard)return;
            if(active==null||rate<16000||rate>96000)throw new IllegalStateException();
            ui.post(()->{if(current==j&&!j.end)j.ready.run();});
            samples=new short[rate*20];short[] chunk=new short[1024];
            final long until=SystemClock.elapsedRealtime()+20_000;
            while(!j.end&&size<samples.length&&SystemClock.elapsedRealtime()<until){
                int count=active.read(chunk,0,Math.min(chunk.length,samples.length-size),AudioRecord.READ_NON_BLOCKING);
                if(count<0)throw new IllegalStateException();
                if(count==0){SystemClock.sleep(10);continue;}
                System.arraycopy(chunk,0,samples,size,count);
                size+=count;
            }
        }catch(SecurityException e){error="请确认安卓系统已开启麦克风权限";}
        catch(RuntimeException e){error="麦克风暂时不可用，检查权限或其他录音应用";}
        finally{if(active!=null){try{active.stop();}catch(RuntimeException ignored){}active.release();}}
        if(j.discard)return;
        if(error!=null||rate==0||size<rate/4){final String reason=error!=null?error:"录音太短，再说一句试试";ui.post(()->failure(j,reason));return;}
        try{
            String text=LocalSpeech.recognize(host.getAssets(),resample(samples,size,rate));
            ui.post(()->{if(current==j){if(text.isEmpty())failure(j,"没有听清，再说一句试试");else{current=null;j.done.accept(text);}}});
        }catch(Exception|LinkageError e){ui.post(()->failure(j,"本机转写失败，可以先打字"));}
    }
    static byte[] resample(short[] input,int count,int rate){
        final int n=(int)((long)count*16000/rate);
        byte[] result=new byte[n*2];
        for(int i=0;i<n;i++){
            int first=(int)((long)i*rate/16000),last=(int)(((long)i+1)*rate/16000);
            int sum=0;for(int p=first;p<last;p++)sum+=input[p];
            int value=sum/(last-first);
            result[i*2]=(byte)value;result[i*2+1]=(byte)(value>>8);
        }
        return result;
    }
}
