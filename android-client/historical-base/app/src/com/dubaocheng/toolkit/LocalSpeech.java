package com.dubaocheng.toolkit;
import android.content.res.AssetManager;
import com.k2fsa.sherpa.onnx.OnlineModelConfig;
import com.k2fsa.sherpa.onnx.OnlineRecognizer;
import com.k2fsa.sherpa.onnx.OnlineRecognizerConfig;
import com.k2fsa.sherpa.onnx.OnlineStream;

public final class LocalSpeech {
    private LocalSpeech(){}
    /** Signed 16 kHz little-endian mono PCM. Model is included in the APK. */
    public static synchronized String recognize(AssetManager assets,byte[] pcm) throws Exception {
        if(pcm==null||pcm.length<8000||pcm.length>32000*180||pcm.length%2!=0)throw new IllegalArgumentException("音频长度不支持");
        float[] frames=new float[pcm.length/2+9600];
        for(int i=0;i<pcm.length/2;i++)frames[i]=(short)((pcm[i*2]&255)|(pcm[i*2+1]<<8))/32768f;
        OnlineModelConfig model=new OnlineModelConfig();
        model.getZipformer2Ctc().setModel("asr/model.int8.onnx");
        model.setTokens("asr/tokens.txt");
        model.setModelingUnit("cjkchar");model.setNumThreads(2);
        OnlineRecognizerConfig config=new OnlineRecognizerConfig();config.setModelConfig(model);config.setEnableEndpoint(false);
        OnlineRecognizer recognizer=new OnlineRecognizer(assets,config);
        try{
            OnlineStream stream=recognizer.createStream("");
            try{
                stream.acceptWaveform(frames,16000);stream.inputFinished();
                while(recognizer.isReady(stream)){
                    if(Thread.interrupted())throw new InterruptedException();
                    recognizer.decode(stream);
                }
                return recognizer.getResult(stream).getText().trim();
            }finally{stream.release();}
        }finally{recognizer.release();}
    }
}
