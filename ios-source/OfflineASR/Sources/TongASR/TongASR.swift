import Foundation
import SherpaOnnxC

public enum TongASRError: LocalizedError {
    case invalidAudio, initialization, noResult
    public var errorDescription:String?{
        switch self{case .invalidAudio:return "没有可识别的音频。";case .initialization:return "本地识别模型初始化失败。";case .noResult:return "没有识别到文字，请再试一次。"}
    }
}
public final class TongASR {
    let recognizer:OpaquePointer
    public init(model:String,tokens:String)throws{
        let empty=""
        func construct(_ modelPtr:UnsafePointer<CChar>,_ tokensPtr:UnsafePointer<CChar>,_ cpu:UnsafePointer<CChar>,_ cjk:UnsafePointer<CChar>,_ method:UnsafePointer<CChar>,_ blank:UnsafePointer<CChar>)->OpaquePointer?{
            var config=SherpaOnnxOnlineRecognizerConfig()
            config.feat_config.sample_rate=16000
            config.feat_config.feature_dim=80
            config.model_config.zipformer2_ctc.model=modelPtr
            config.model_config.tokens=tokensPtr
            config.model_config.provider=cpu
            config.model_config.modeling_unit=cjk
            config.model_config.model_type=blank
            config.model_config.num_threads=2
            config.model_config.debug=0
            config.decoding_method=method
            config.max_active_paths=4
            config.enable_endpoint=0
            config.rule1_min_trailing_silence=2.4
            config.rule2_min_trailing_silence=0.75
            config.rule3_min_utterance_length=20
            return SherpaOnnxCreateOnlineRecognizer(&config)
        }
        let ptr=model.withCString{m in tokens.withCString{t in "cpu".withCString{cpu in "cjkchar".withCString{cjk in "greedy_search".withCString{method in empty.withCString{blank in construct(m,t,cpu,cjk,method,blank)}}}}}}
        guard let ptr else{throw TongASRError.initialization}
        recognizer=ptr
    }
    deinit{SherpaOnnxDestroyOnlineRecognizer(recognizer)}
    public func recognize(_ samples:[Float],sampleRate:Int=16000)throws->String{
        guard sampleRate==16000,samples.count>=4000,samples.count<=16000*60 else{throw TongASRError.invalidAudio}
        guard let stream=SherpaOnnxCreateOnlineStream(recognizer) else{throw TongASRError.initialization}
        defer{SherpaOnnxDestroyOnlineStream(stream)}
        samples.withUnsafeBufferPointer{buffer in
            guard let base=buffer.baseAddress else{return}
            for i in stride(from:0,to:buffer.count,by:1600){
                let n=min(1600,buffer.count-i)
                SherpaOnnxOnlineStreamAcceptWaveform(stream,Int32(sampleRate),base.advanced(by:i),Int32(n))
                while SherpaOnnxIsOnlineStreamReady(recognizer,stream) != 0{SherpaOnnxDecodeOnlineStream(recognizer,stream)}
            }
        }
        let pad=Array(repeating:Float(0),count:9600)
        pad.withUnsafeBufferPointer{SherpaOnnxOnlineStreamAcceptWaveform(stream,16000,$0.baseAddress,Int32($0.count))}
        SherpaOnnxOnlineStreamInputFinished(stream)
        while SherpaOnnxIsOnlineStreamReady(recognizer,stream) != 0{SherpaOnnxDecodeOnlineStream(recognizer,stream)}
        guard let result=SherpaOnnxGetOnlineStreamResult(recognizer,stream) else{throw TongASRError.noResult}
        defer{SherpaOnnxDestroyOnlineRecognizerResult(result)}
        guard let raw=result.pointee.text else{throw TongASRError.noResult}
        let text=String(cString:raw).trimmingCharacters(in:.whitespacesAndNewlines)
        guard !text.isEmpty else{throw TongASRError.noResult}
        return text
    }
}
