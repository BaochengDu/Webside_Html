import SwiftUI
@preconcurrency import AVFoundation
import AVKit
import UniformTypeIdentifiers
import CoreMedia
import AudioToolbox

// Native video subtitle workbench: uploaded data is only user-confirmed PCM/text.
enum SubtitleLanguage:String,CaseIterable,Identifiable,Codable{
    case en,ja,ko,es,fr
    var id:String{rawValue}
    var label:String{switch self{case .en:return "英语";case .ja:return "日语";case .ko:return "韩语";case .es:return "西班牙语";case .fr:return "法语"}}
}
struct SubtitleLine:Codable,Identifiable,Equatable{
    var id=UUID()
    var start:Double
    var end:Double
    var text:String
    var translations:[String:String]=[:]
}
final class SubtitleNoRedirect:NSObject,URLSessionTaskDelegate{
    func urlSession(_ session:URLSession,task:URLSessionTask,willPerformHTTPRedirection response:HTTPURLResponse,newRequest request:URLRequest,completionHandler:@escaping (URLRequest?)->Void){completionHandler(nil)}
}
private struct SubtitleRemoteCue:Decodable{let start:Double;let end:Double;let text:String}
private struct SubtitleReceipt:Decodable{
    let cues:[SubtitleRemoteCue]?
    let translations:[String]?
    let charge_quanta:String?
    let units_per_coin:String?
    let settlement_state:String?
}
private struct SubtitleQuote:Codable{
    let quote_token:String
    let max_quanta:String
    let units_per_coin:String
    let expires_at:String
    var expiry:Date?{
        let f=ISO8601DateFormatter();f.formatOptions=[.withInternetDateTime,.withFractionalSeconds]
        return f.date(from:expires_at) ?? ISO8601DateFormatter().date(from:expires_at)
    }
    var amount:Int64?{Int64(max_quanta)}
    var units:Int64?{Int64(units_per_coin)}
    var valid:Bool{
        guard let amount,let units,let expiry else{return false}
        return amount>=0 && amount<=3_600_000_000_000_000 && units>0 && !quote_token.isEmpty && quote_token.count<=16000 && expiry>Date()
    }
}
private enum SubtitleJobKind:String,Codable{case audio,translation}
private struct SubtitleJob:Codable{
    let id:String
    let kind:SubtitleJobKind
    var quote:SubtitleQuote
    let start:Double
    let duration:Double
    let target:SubtitleLanguage?
    let lines:[UUID]
    func path(_ op:String)->String{
        var q=URLComponents()
        q.path=kind == .audio ? "/api/subtitle-baidu":"/api/subtitle-translate"
        q.queryItems=[.init(name:"billing",value:"precise"),.init(name:"price",value:"site_fixed_v1"),.init(name:"op",value:op)]
        if kind == .translation{q.queryItems?.append(.init(name:"style",value:"workbench"))}
        return q.string!
    }
}
private struct SubtitleJournal:Codable{
    var lines:[SubtitleLine]=[]
    var pending:SubtitleJob?
    var title=""
    var duration:Double=0
    var language:SubtitleLanguage = .en
    var charged:String=""
}
private enum SubtitlePayload{
    case pcm(URL,Int)
    case texts(SubtitleLanguage,[String])
    var dimensions:[String:Any]{switch self{
        case let .pcm(_,size):return ["counts":[size]]
        case let .texts(lang,words):return ["target":lang.rawValue,"counts":[words.map{$0.utf16.count}]]
    }}
}
private struct SubtitlePlanned{
    var job:SubtitleJob
    let payload:SubtitlePayload
}
private struct SubtitleConfirmation:Identifiable{
    let id=UUID()
    let title:String
    let detail:String
}
struct SubtitleFileDocument:FileDocument{
    static var srtType:UTType{UTType(filenameExtension:"srt") ?? .plainText}
    static var readableContentTypes:[UTType]{[srtType]}
    var data:Data
    init(text:String){data=Data(text.utf8)}
    init(configuration:ReadConfiguration)throws{data=configuration.file.regularFileContents ?? Data()}
    func fileWrapper(configuration:WriteConfiguration)throws->FileWrapper{FileWrapper(regularFileWithContents:data)}
}
enum SubtitleFormatting{
    static func time(_ value:Double)->String{
        let ms=Int((max(0,min(36000,value.isFinite ? value:0))*1000).rounded())
        return String(format:"%02d:%02d:%02d,%03d",ms/3600000,(ms/60000)%60,(ms/1000)%60,ms%1000)
    }
    static func srt(_ lines:[SubtitleLine],language:SubtitleLanguage,dual:Bool,duration:Double)throws->String{
        let rows=lines.filter{!$0.text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty}
        guard !rows.isEmpty else{throw APIError(code:0,detail:"没有可导出的字幕。")}
        guard rows.allSatisfy({$0.start.isFinite && $0.end.isFinite && $0.start>=0 && $0.end>$0.start && ($0.end-$0.start)>=0.001 && (duration<=0 || $0.end<=duration+0.001)}) else{throw APIError(code:0,detail:"请修正字幕起止时间，结束须大于开始且不超出视频。")}
        return rows.sorted{$0.start==$1.start ? $0.end<$1.end:$0.start<$1.start}.enumerated().map{i,line in
            let original=line.text.trimmingCharacters(in:.whitespacesAndNewlines)
            let translated=dual ? (line.translations[language.rawValue] ?? "").trimmingCharacters(in:.whitespacesAndNewlines):""
            return "\(i+1)\n\(time(line.start)) --> \(time(line.end))\n\(original)"+(translated.isEmpty ? "":"\n"+translated)
        }.joined(separator:"\n\n")+"\n"
    }
    static func price(_ amount:Int64,units:Int64)->String{
        guard amount>=0,units>0 else{return "未知"}
        var raw=Decimal(amount)/Decimal(units), rounded=Decimal()
        NSDecimalRound(&rounded,&raw,4,.up)
        return NSDecimalNumber(decimal:rounded).stringValue+" 潼币"
    }
    // JS uses UTF-16 String.length, not Swift grapheme count.
    static func translationGroups(_ lines:[SubtitleLine],_ lang:SubtitleLanguage)throws->[[(UUID,String)]]{
        let chosen=lines.compactMap{line -> (UUID,String)? in
            let words=line.text.trimmingCharacters(in:.whitespacesAndNewlines)
            guard !words.isEmpty,(line.translations[lang.rawValue] ?? "").trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else{return nil}
            return (line.id,words)
        }
        guard chosen.count<=1500,chosen.allSatisfy({$0.1.utf16.count<=600}),chosen.reduce(0,{$0+$1.1.utf16.count})<=60000 else{throw APIError(code:0,detail:"每条最多600字符、每次最多1500条或60000字符。请分批或缩短字幕。")}
        var list:[[(UUID,String)]]=[],batch:[(UUID,String)]=[],count=0
        for entry in chosen{
            let n=entry.1.utf16.count
            if !batch.isEmpty && (batch.count>=25 || count+n>4000){list.append(batch);batch=[];count=0}
            batch.append(entry);count+=n
        }
        if !batch.isEmpty{list.append(batch)}
        return list
    }
}
private struct PickedSubtitleVideo{
    let url:URL
    let title:String
    let duration:Double
    let folder:URL
}
private struct SubtitlePCMPart{
    let url:URL;let size:Int;let start:Double;let duration:Double
}
private enum SubtitleLocalMedia{
    static let maxBytes=260*1024*1024
    static let maxSeconds:Double=3600
    static let rate=16000
    static let partBytes=3_200_000
    static func pick(_ original:URL)async throws->PickedSubtitleVideo{
        let scope=original.startAccessingSecurityScopedResource()
        defer{if scope{original.stopAccessingSecurityScopedResource()}}
        let values=try original.resourceValues(forKeys:[.fileSizeKey,.isRegularFileKey])
        guard values.isRegularFile==true,let bytes=values.fileSize,bytes>0,bytes<=maxBytes else{throw APIError(code:0,detail:"请选择不超过260 MB的视频文件。")}
        let folder=FileManager.default.temporaryDirectory.appendingPathComponent("TongChatSubtitles-"+UUID().uuidString,isDirectory:true)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true,attributes:[.protectionKey:FileProtectionType.completeUntilFirstUserAuthentication])
        do{
            let format=original.pathExtension.lowercased()
            let video=folder.appendingPathComponent("source."+(format.range(of:"^[a-z0-9]{1,8}$",options:.regularExpression) != nil ? format:"mov"))
            try FileManager.default.copyItem(at:original,to:video)
            let asset=AVURLAsset(url:video)
            let length=try await asset.load(.duration).seconds
            let audio=try await asset.loadTracks(withMediaType:.audio)
            let image=try await asset.loadTracks(withMediaType:.video)
            guard length.isFinite,length>0,length<=maxSeconds,!audio.isEmpty,!image.isEmpty else{throw APIError(code:0,detail:"请选择含声音、时长不超过60分钟的视频。")}
            return PickedSubtitleVideo(url:video,title:original.lastPathComponent,duration:length,folder:folder)
        }catch{try? FileManager.default.removeItem(at:folder);throw error}
    }
    static func extract(_ source:PickedSubtitleVideo)async throws->[SubtitlePCMPart]{
        let audioURL=source.folder.appendingPathComponent("audio.m4a")
        try? FileManager.default.removeItem(at:audioURL)
        let asset=AVURLAsset(url:source.url)
        guard let exporter=AVAssetExportSession(asset:asset,presetName:AVAssetExportPresetAppleM4A) else{throw APIError(code:0,detail:"无法读取该视频的音轨，建议 H.264/AAC MP4。")}
        exporter.outputURL=audioURL
        exporter.outputFileType = .m4a
        try await withCheckedThrowingContinuation{(continuation:CheckedContinuation<Void,Error>) in
            exporter.exportAsynchronously{
                if exporter.status == .completed{continuation.resume()}
                else{continuation.resume(throwing:exporter.error ?? APIError(code:0,detail:"无法提取视频音频。"))}
            }
        }
        defer{try? FileManager.default.removeItem(at:audioURL)}
        try Task.checkCancellation()
        let file=try AVAudioFile(forReading:audioURL)
        let from=file.processingFormat
        guard let to=AVAudioFormat(commonFormat:.pcmFormatInt16,sampleRate:Double(rate),channels:1,interleaved:true),
              let converter=AVAudioConverter(from:from,to:to),
              let output=AVAudioPCMBuffer(pcmFormat:to,frameCapacity:8192) else{throw APIError(code:0,detail:"音频不能转换成16k单声道格式。")}
        var pcm=Data(),parts:[SubtitlePCMPart]=[],samples:Int64=0,inputError:Error?,ended=false
        func flush(_ length:Int)throws{
            guard length>0,length%2==0,length<=partBytes,length<=pcm.count else{throw APIError(code:0,detail:"音频分段格式错误。")}
            let chunk=Data(pcm.prefix(length));pcm.removeFirst(length)
            let url=source.folder.appendingPathComponent("pcm-\(parts.count).raw")
            try chunk.write(to:url,options:[.atomic,.completeFileProtectionUntilFirstUserAuthentication])
            let frames=Int64(chunk.count/2)
            parts.append(SubtitlePCMPart(url:url,size:chunk.count,start:Double(samples)/Double(rate),duration:Double(frames)/Double(rate)))
            samples+=frames
            guard parts.count<=37,samples<=Int64(rate)*3601 else{throw APIError(code:0,detail:"提取后的音频超出60分钟限制。")}
        }
        var producedAgain=0
        while true{
            try Task.checkCancellation()
            output.frameLength=0
            var convertError:NSError?
            let status=converter.convert(to:output,error:&convertError){requested,flag in
                let remaining=max(0,file.length-file.framePosition)
                if ended || remaining==0{ended=true;flag.pointee = .endOfStream;return nil}
                let count=AVAudioFrameCount(min(Int64(max(1,requested)),remaining))
                guard let input=AVAudioPCMBuffer(pcmFormat:from,frameCapacity:count) else{
                    inputError=APIError(code:0,detail:"音频内存不足。");ended=true;flag.pointee = .endOfStream;return nil
                }
                do{
                    try file.read(into:input,frameCount:count)
                    if input.frameLength==0{ended=true;flag.pointee = .endOfStream;return nil}
                    flag.pointee = .haveData;return input
                }catch{inputError=error;ended=true;flag.pointee = .endOfStream;return nil}
            }
            if let e=inputError{throw e}
            if let e=convertError{throw e}
            if output.frameLength>0{
                guard let words=output.int16ChannelData?[0] else{throw APIError(code:0,detail:"16位音频输出不可用。")}
                pcm.append(Data(bytes:words,count:Int(output.frameLength)*2))
                while pcm.count>=partBytes{try flush(partBytes)}
                producedAgain=0
            }else{producedAgain+=1}
            if status == .endOfStream{break}
            if status == .error || producedAgain>8{throw APIError(code:0,detail:"音频重采样未完成。")}
        }
        if !pcm.isEmpty{try flush(pcm.count)}
        guard !parts.isEmpty else{throw APIError(code:0,detail:"视频没有可以识别的音频。")}
        return parts
    }
}
@MainActor private final class SubtitleWorkspace:ObservableObject{
    @Published var journal=SubtitleJournal()
    @Published var busy=false
    @Published var note=""
    @Published var confirmation:SubtitleConfirmation?
    @Published var player:AVPlayer?
    @Published var dual=true
    @Published var page=0
    let store:Store
    let scope:String
    let key="video-subtitles-journal-v1"
    private var picked:PickedSubtitleVideo?
    private var parts:[SubtitlePCMPart]=[]
    private var planned:[SubtitlePlanned]=[]
    var hasRemaining:Bool{!planned.isEmpty}
    var pending:Bool{journal.pending != nil}
    var ready:Bool{picked != nil}
    var locked:Bool{busy || pending || confirmation != nil || hasRemaining}
    init(store:Store){
        self.store=store;scope=store.scope
        journal=DiskCache.read(SubtitleJournal.self,scope,key,persistent:true) ?? SubtitleJournal()
        if journal.pending != nil{note="发现上次尚未确认的任务。请先查询原任务，不会重新扣费。"}
    }
    deinit{if let folder=picked?.folder{try? FileManager.default.removeItem(at:folder)}}
    func save(){
        guard store.scope==scope,!scope.isEmpty else{return}
        DiskCache.save(journal,scope,key,persistent:true)
    }
    func persistedPending(_ job:SubtitleJob)->Bool{
        DiskCache.read(SubtitleJournal.self,scope,key,persistent:true)?.pending?.id==job.id
    }
    func pick(_ url:URL)async{
        guard !busy,!pending,planned.isEmpty,store.scope==scope else{return}
        busy=true;note="正在准备本地视频…";defer{busy=false}
        do{
            let next=try await Task.detached(priority:.userInitiated){try await SubtitleLocalMedia.pick(url)}.value
            guard store.scope==scope else{try? FileManager.default.removeItem(at:next.folder);return}
            player?.pause()
            if let old=picked{try? FileManager.default.removeItem(at:old.folder)}
            picked=next;parts=[];player=AVPlayer(url:next.url)
            journal=SubtitleJournal(lines:[],pending:nil,title:next.title,duration:next.duration,language:journal.language,charged:"")
            page=0;save();note="已读取视频。识别前先取最终价格，不会上传画面。"
        }catch{note=error.localizedDescription}
    }
    private func quote(_ item:SubtitlePlanned)async throws->SubtitlePlanned{
        var item=item
        let data=try await store.api.subtitleRequest(path:item.job.path("quote"),id:item.job.id,quote:nil,json:item.payload.dimensions,binary:nil,timeout:20)
        let q=try JSONDecoder().decode(SubtitleQuote.self,from:data)
        guard q.valid else{throw APIError(code:0,detail:"无法核对云端价格，未上传。")}
        item.job.quote=q;return item
    }
    private func newJob(kind:SubtitleJobKind,start:Double=0,duration:Double=0,target:SubtitleLanguage?=nil,lines:[UUID]=[])->SubtitleJob{
        SubtitleJob(id:UUID().uuidString.lowercased(),kind:kind,quote:SubtitleQuote(quote_token:"",max_quanta:"0",units_per_coin:"1",expires_at:""),start:start,duration:duration,target:target,lines:lines)
    }
    func prepareASR()async{
        guard ready,!locked,let picked,store.scope==scope else{return}
        guard journal.lines.isEmpty else{note="当前已有识别结果。请先导出或明确更换视频，避免重复付费。";return}
        busy=true;note="正在本机抽取16k音频，未上传…";defer{busy=false}
        do{
            if parts.isEmpty{parts=try await Task.detached(priority:.userInitiated){try await SubtitleLocalMedia.extract(picked)}.value}
            var list:[SubtitlePlanned]=[]
            for (i,p) in parts.enumerated(){
                guard store.scope==scope else{return}
                note="正在取得识别价格：\(i+1)/\(parts.count)；未上传音频。"
                list.append(try await quote(SubtitlePlanned(job:newJob(kind:.audio,start:p.start,duration:p.duration),payload:.pcm(p.url,p.size))))
            }
            try confirm(list,kind:.audio)
        }catch{note=error.localizedDescription}
    }
    func prepareTranslation()async{
        guard !locked,store.scope==scope else{return}
        busy=true;defer{busy=false}
        do{
            let lang=journal.language,groups=try SubtitleFormatting.translationGroups(journal.lines,lang)
            guard !groups.isEmpty else{note="当前语言没有待翻译的字幕。";return}
            var list:[SubtitlePlanned]=[]
            for (i,g) in groups.enumerated(){
                guard store.scope==scope else{return}
                note="正在取得翻译价格：\(i+1)/\(groups.count)；未上传字幕文字。"
                list.append(try await quote(SubtitlePlanned(job:newJob(kind:.translation,target:lang,lines:g.map{$0.0}),payload:.texts(lang,g.map{$0.1}))))
            }
            try confirm(list,kind:.translation)
        }catch{note=error.localizedDescription}
    }
    private func confirm(_ list:[SubtitlePlanned],kind:SubtitleJobKind)throws{
        guard let first=list.first,let units=first.job.quote.units,list.allSatisfy({$0.job.quote.units==units}) else{throw APIError(code:0,detail:"无法核对计费单位。")}
        var amount:Int64=0
        for item in list{guard let cost=item.job.quote.amount else{throw APIError(code:0,detail:"无法核对价格。")};let (value,overflow)=amount.addingReportingOverflow(cost);guard !overflow else{throw APIError(code:0,detail:"费用超出范围。")};amount=value}
        planned=list
        let privacy=kind == .audio ? "仅将提取的音频发送到百度云识别，不上传视频画面。":"仅将选定中文字幕发送到 DeepSeek 翻译，不上传音视频。"
        confirmation=SubtitleConfirmation(title:kind == .audio ? "确认云端字幕识别":"确认云端字幕翻译",detail:"本次最终报价上限："+SubtitleFormatting.price(amount,units:units)+"。\n"+privacy+"\n仅成功处理的部分结算。确认后才提交。")
        note="已取得价格，尚未提交。"
    }
    func cancelQuote(){confirmation=nil;planned=[];note="已取消，未提交或扣费。"}
    // Only refresh a never-started quote, retaining ID and accepted maximum.
    func execute()async{
        guard !busy,!pending,!planned.isEmpty,store.scope==scope else{return}
        confirmation=nil;busy=true;defer{busy=false}
        while !planned.isEmpty,store.scope==scope{
            var item=planned[0]
            do{
                if !item.job.quote.valid || (item.job.quote.expiry?.timeIntervalSinceNow ?? 0)<5{
                    let fresh=try await quote(item)
                    guard let newCost=fresh.job.quote.amount,let oldCost=item.job.quote.amount,newCost<=oldCost,fresh.job.quote.units==item.job.quote.units else{
                        note="剩余任务价格已变化，未提交该部分。请重新获取报价确认。";return
                    }
                    item=fresh;planned[0]=item
                }
                let bytes:Data?,json:[String:Any]?
                switch item.payload{
                    case let .pcm(url,size):
                        let data=try Data(contentsOf:url)
                        guard data.count==size,size<=SubtitleLocalMedia.partBytes,size%2==0 else{throw APIError(code:0,detail:"本地音频已失效，未上传。")}
                        bytes=data;json=nil
                    case let .texts(lang,strings):
                        bytes=nil;json=["target":lang.rawValue,"texts":strings]
                }
                journal.pending=item.job;save()
                guard persistedPending(item.job) else{journal.pending=nil;throw APIError(code:0,detail:"无法安全保存任务编号，本次未提交。")}
                note=item.job.kind == .audio ? "正在识别本段音频，视频画面不上传…":"正在翻译本段字幕，保留原任务编号…"
                let raw=try await store.api.subtitleRequest(path:item.job.path("run"),id:item.job.id,quote:item.job.quote.quote_token,json:json,binary:bytes,timeout:85)
                try apply(JSONDecoder().decode(SubtitleReceipt.self,from:raw),job:item.job)
                finish(item.job)
            }catch{
                // Known pre-launch rejections don't establish payment. Ambiguous outcomes
                // retain the original job, block new payments, and query status only.
                if journal.pending?.id==item.job.id{
                    if let e=error as? APIError,[400,401,403,402,413,429].contains(e.code){
                        journal.pending=nil;save();note="该段未能开始："+e.localizedDescription+"。如需继续，请重新确认剩余报价。"
                    }else{
                        await recoverInternal()
                        if journal.pending != nil{note="原任务尚未确认，请先查询原任务，不能重新提交。"}
                    }
                }else{note=error.localizedDescription}
                return
            }
        }
        note="已完成。请校对字幕后导出 SRT。"
        await updateBalance()
    }
    private func apply(_ receipt:SubtitleReceipt,job:SubtitleJob)throws{
        guard journal.pending?.id==job.id,store.scope==scope else{throw APIError(code:0,detail:"会话已改变。")}
        if job.kind == .audio{
            guard let rows=receipt.cues,!rows.isEmpty,rows.count<=2000 else{throw APIError(code:0,detail:"原任务结果尚不完整。")}
            let limit=min(journal.duration,job.start+job.duration)
            let new=rows.compactMap{row -> SubtitleLine? in
                guard row.start.isFinite,row.end.isFinite,!row.text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else{return nil}
                let a=min(limit,max(job.start,job.start+row.start)),b=min(limit,max(job.start,job.start+row.end))
                guard b>a else{return nil}
                return SubtitleLine(start:a,end:b,text:row.text)
            }
            guard !new.isEmpty else{throw APIError(code:0,detail:"字幕时间轴不可用。")}
            journal.lines.append(contentsOf:new)
            journal.lines.sort{$0.start==$1.start ? $0.end<$1.end:$0.start<$1.start}
        }else{
            guard let lang=job.target,let translations=receipt.translations,translations.count==job.lines.count,
                  translations.allSatisfy({!$0.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty}),
                  job.lines.allSatisfy({id in journal.lines.contains(where:{$0.id==id})}) else{throw APIError(code:0,detail:"原任务译文尚未确认。")}
            for (id,words) in zip(job.lines,translations){if let i=journal.lines.firstIndex(where:{$0.id==id}){journal.lines[i].translations[lang.rawValue]=words}}
            dual=true
        }
        if let s=receipt.charge_quanta,let amount=Int64(s),let u=receipt.units_per_coin,let units=Int64(u),units>0{
            journal.charged="最近成功段实际结算 "+SubtitleFormatting.price(amount,units:units)
        }
    }
    private func finish(_ job:SubtitleJob){
        journal.pending=nil;save()
        if planned.first?.job.id==job.id{planned.removeFirst()}
        if job.kind == .audio{note="已识别 \(journal.lines.count) 条，未完成段可继续。"}else{note="译文已获取，可编辑和导出。"}
    }
    func recover()async{guard !busy,pending,store.scope==scope else{return};busy=true;defer{busy=false};await recoverInternal();await updateBalance()}
    private func recoverInternal()async{
        guard let job=journal.pending,store.scope==scope else{return}
        do{
            let raw=try await store.api.subtitleRequest(path:job.path("status"),id:job.id,quote:job.quote.quote_token,json:[:],binary:nil,timeout:25)
            let r=try JSONDecoder().decode(SubtitleReceipt.self,from:raw)
            if r.cues != nil || r.translations != nil{try apply(r,job:job);finish(job);return}
            switch r.settlement_state{
                case "released","not_launched":
                    journal.pending=nil;save()
                    note="已确认原任务未结算。若要继续，请再次确认剩余报价。"
                case "paid_result_expired":
                    // It did charge; never re-send this segment automatically.
                    finish(job);note="原任务已结算但超过结果恢复期限。本段不会重复提交。"
                default:note="原任务仍在处理中或暂未确认，请稍后查询。"
            }
        }catch{note="原任务暂时无法查询，保留原编号，不会重复提交。"}
    }
    // Explicitly confirm remaining jobs again, including a renewed quote when expired.
    func quoteRemaining()async{
        guard !busy,!pending,!planned.isEmpty,store.scope==scope else{return}
        busy=true;defer{busy=false}
        do{
            var list:[SubtitlePlanned]=[]
            for item in planned{
                // A proven non-launched/released job must use a fresh, explicitly confirmed
                // request before retry, not an automatic duplicate of a settled job.
                var fresh=item
                let j=item.job
                fresh.job=newJob(kind:j.kind,start:j.start,duration:j.duration,target:j.target,lines:j.lines)
                list.append(try await quote(fresh))
            }
            try confirm(list,kind:list[0].job.kind)
        }catch{note=error.localizedDescription}
    }
    func abandonUnsent(){
        guard !busy,!pending else{return}
        planned=[];confirmation=nil;note="未开始的剩余段已取消，已成功的字幕保留。"
    }
    func updateBalance()async{
        if let current=try? await store.api.account(),store.scope==scope{store.rememberAccount(current)}
    }
    func seek(_ t:Double){guard t.isFinite,t>=0 else{return};player?.seek(to:CMTime(seconds:t,preferredTimescale:1000))}
    func setText(id:UUID,value:String,target:SubtitleLanguage?=nil){
        guard !locked,let i=journal.lines.firstIndex(where:{$0.id==id}) else{return}
        if let target{journal.lines[i].translations[target.rawValue]=value}
        else if journal.lines[i].text != value{journal.lines[i].text=value;journal.lines[i].translations=[:]}
        save()
    }
    func setTiming(id:UUID,start:Bool,time:Double){
        guard !locked,let i=journal.lines.firstIndex(where:{$0.id==id}) else{return}
        if start{journal.lines[i].start=time}else{journal.lines[i].end=time};save()
    }
    func setLanguage(_ value:SubtitleLanguage){guard !locked else{return};journal.language=value;save()}
    func delete(_ id:UUID){guard !locked else{return};journal.lines.removeAll{$0.id==id};if page*40>=journal.lines.count{page=max(0,(journal.lines.count-1)/40)};save()}
    func add(){
        guard !locked else{return}
        let now=player?.currentTime().seconds ?? 0
        let a=max(0,min(journal.duration,now.isFinite ? now:0))
        let b=journal.duration>0 ? min(journal.duration,a+3):a+3
        guard b>a else{return}
        journal.lines.append(SubtitleLine(start:a,end:b,text:""));page=max(0,(journal.lines.count-1)/40);save()
    }
}
struct VideoSubtitlesView:View{
    @StateObject private var model:SubtitleWorkspace
    @State private var pick=false
    @State private var change=false
    @State private var exporting=false
    @State private var document=SubtitleFileDocument(text:"")
    @State private var error=""
    init(store:Store){_model=StateObject(wrappedValue:SubtitleWorkspace(store:store))}
    var body:some View{
        Form{
            Section("选择视频"){
                Button{if model.journal.lines.isEmpty{pick=true}else{change=true}}label:{Label("从文件选择视频",systemImage:"film")}.disabled(model.locked)
                if !model.journal.title.isEmpty{Text(model.journal.title).font(.caption).foregroundStyle(.secondary)}
                if let player=model.player{
                    VideoPlayer(player:player).frame(minHeight:180)
                    TimelineView(.periodic(from:.now,by:0.35)){_ in
                        let t=player.currentTime().seconds
                        if t.isFinite,let line=model.journal.lines.first(where:{$0.start<=t && t<$0.end}){
                            VStack(spacing:3){Text(line.text).font(.headline);if model.dual,let tr=line.translations[model.journal.language.rawValue],!tr.isEmpty{Text(tr).font(.subheadline)}}.frame(maxWidth:.infinity).padding(8).background(themeLavender,in:RoundedRectangle(cornerRadius:10))
                        }
                    }
                }
                Text("建议 MP4（H.264/AAC）。不超过 260 MB、60 分钟。文件只在本机读取，云端识别仅传音频。").font(.caption).foregroundStyle(.secondary)
            }
            Section("百度云端普通话识别"){
                Button{Task{await model.prepareASR()}}label:{Label("获取识别价格",systemImage:"waveform.badge.magnifyingglass")}.disabled(model.locked || !model.ready || !model.journal.lines.isEmpty)
                Text("识别为带起止时间的中文字幕；价格确认后才上传音频。").font(.caption).foregroundStyle(.secondary)
                if let current=model.store.account?.balance_cents{Text("当前余额 "+coins(current)+" 潼币").font(.footnote)}
            }
            Section("DeepSeek 字幕翻译"){
                Picker("目标语言",selection:Binding(get:{model.journal.language},set:{model.setLanguage($0)})){ForEach(SubtitleLanguage.allCases){Text($0.label).tag($0)}}.disabled(model.locked)
                Toggle("双语字幕预览及导出",isOn:$model.dual)
                Button{Task{await model.prepareTranslation()}}label:{Label("获取翻译价格",systemImage:"character.bubble")}.disabled(model.locked || model.journal.lines.isEmpty)
                Text("只发送选定字幕文字，已翻译的句子不会重复提交。").font(.caption).foregroundStyle(.secondary)
            }
            if model.pending || model.hasRemaining || !model.note.isEmpty || model.busy{
                Section("处理状态"){
                    if model.busy{ProgressView()}
                    if !model.note.isEmpty{Text(model.note).font(.footnote)}
                    if !model.journal.charged.isEmpty{Text(model.journal.charged).font(.caption)}
                    if model.pending{Button("查询上次原任务"){Task{await model.recover()}}.disabled(model.busy)}
                    if model.hasRemaining && !model.pending && model.confirmation==nil{
                        Button("重新确认剩余任务价格"){Task{await model.quoteRemaining()}}.disabled(model.busy)
                        Button("取消未提交的剩余段",role:.cancel){model.abandonUnsent()}.disabled(model.busy)
                    }
                }
            }
            Section("字幕时间轴 · \(model.journal.lines.count) 条"){
                if model.journal.lines.isEmpty{Text("识别后可核对和修改原文、译文及起止时间。").foregroundStyle(.secondary)}
                Button{model.add()}label:{Label("添加字幕",systemImage:"plus")}.disabled(model.locked || (!model.ready && model.journal.duration<=0))
                let shown=Array(model.journal.lines.dropFirst(model.page*40).prefix(40))
                ForEach(shown){line in
                    VStack(alignment:.leading,spacing:8){
                        HStack{
                            Button{model.seek(line.start)}label:{Label(SubtitleFormatting.time(line.start),systemImage:"play.circle")}.buttonStyle(.plain).foregroundStyle(plum).disabled(!model.ready)
                            Spacer();Button(role:.destructive){model.delete(line.id)}label:{Image(systemName:"trash")}.buttonStyle(.plain).disabled(model.locked)
                        }
                        HStack{
                            Text("开始(s)").font(.caption)
                            TextField("开始",value:timing(line,true),format:.number.precision(.fractionLength(0...3))).keyboardType(.decimalPad)
                            Text("结束(s)").font(.caption)
                            TextField("结束",value:timing(line,false),format:.number.precision(.fractionLength(0...3))).keyboardType(.decimalPad)
                        }.disabled(model.locked)
                        TextField("中文字幕",text:words(line,nil),axis:.vertical).lineLimit(2...6).disabled(model.locked)
                        if model.dual{TextField("译文",text:words(line,model.journal.language),axis:.vertical).lineLimit(2...6).disabled(model.locked)}
                    }.padding(.vertical,4)
                }
                if model.journal.lines.count>40{
                    HStack{Button("上一页"){model.page-=1}.disabled(model.page==0);Spacer();Text("\(model.page+1)/\((model.journal.lines.count+39)/40)");Spacer();Button("下一页"){model.page+=1}.disabled((model.page+1)*40>=model.journal.lines.count)}
                }
            }
            Section("导出"){
                Button{do{document=SubtitleFileDocument(text:try SubtitleFormatting.srt(model.journal.lines,language:model.journal.language,dual:model.dual,duration:model.journal.duration));exporting=true}catch{self.error=error.localizedDescription}}label:{Label("保存 SRT 字幕",systemImage:"square.and.arrow.up")}.disabled(model.busy || model.journal.lines.isEmpty)
                Text("SRT 可在其他视频编辑器使用。本版本尚不支持 ASS 样式及烧录到视频。").font(.caption).foregroundStyle(.secondary)
                if !error.isEmpty{Text(error).foregroundStyle(themeDanger).font(.footnote)}
            }
        }
        .tongThemeList().navigationTitle("视频转字幕").toolbar(.hidden,for:.tabBar).navigationBarBackButtonHidden(model.busy)
        .fileImporter(isPresented:$pick,allowedContentTypes:[.movie,.mpeg4Movie,.quickTimeMovie],allowsMultipleSelection:false){result in
            do{if let url=try result.get().first{Task{await model.pick(url)}}}catch{self.error=error.localizedDescription}
        }
        .fileExporter(isPresented:$exporting,document:document,contentType:SubtitleFileDocument.srtType,defaultFilename:"潼Chat-字幕.srt"){r in
            if case .failure(let e)=r{error=e.localizedDescription}
        }
        .alert("更换视频？",isPresented:$change){Button("取消",role:.cancel){};Button("更换",role:.destructive){pick=true}}message:{Text("更换会清空当前字幕，请先保存成品。已结算的任务不会退款。")}
        .alert(item:$model.confirmation){c in Alert(title:Text(c.title),message:Text(c.detail),primaryButton:.default(Text("确认提交")){Task{await model.execute()}},secondaryButton:.cancel(Text("取消")){model.cancelQuote()})}
        .onDisappear{model.player?.pause();model.save()}
    }
    private func words(_ line:SubtitleLine,_ target:SubtitleLanguage?)->Binding<String>{
        Binding(get:{let now=model.journal.lines.first(where:{$0.id==line.id}) ?? line;return target.map{now.translations[$0.rawValue] ?? ""} ?? now.text},set:{model.setText(id:line.id,value:$0,target:target)})
    }
    private func timing(_ line:SubtitleLine,_ start:Bool)->Binding<Double>{
        Binding(get:{let now=model.journal.lines.first(where:{$0.id==line.id}) ?? line;return start ? now.start:now.end},set:{model.setTiming(id:line.id,start:start,time:$0)})
    }
}

