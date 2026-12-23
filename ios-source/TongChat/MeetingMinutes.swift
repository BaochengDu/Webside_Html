import SwiftUI
import AVFoundation
import AVKit
import UniformTypeIdentifiers
import UIKit

// Native meeting workbench. The only remote transport is the authenticated
// TongAPI subtitleRequest already used by VideoSubtitles.swift.
struct MeetingResult:Codable,Equatable{
    struct Action:Codable,Equatable{let task:String;let owner:String;let due:String}
    let title:String;let summary:String;let topics:[String];let decisions:[String];let actions:[Action];let open:[String]
    func markdown()->String{
        func list(_ rows:[String])->String{rows.isEmpty ? "- 未明确提及":rows.map{"- "+$0}.joined(separator:"\n")}
        let tasks=actions.map{"\($0.task)｜负责人："+($0.owner.isEmpty ? "未明确":$0.owner)+"｜截止："+($0.due.isEmpty ? "未明确":$0.due)}
        return "# "+title+"\n\n## 摘要\n"+summary+"\n\n## 讨论要点\n"+list(topics)+"\n\n## 决议\n"+list(decisions)+"\n\n## 行动事项\n"+list(tasks)+"\n\n## 待确认问题\n"+list(open)+"\n"
    }
}
private struct MinutesCue:Decodable{let start:Double;let end:Double;let text:String}
private struct MinutesReceipt:Decodable{
    let cues:[MinutesCue]?;let minutes:MeetingResult?;let settlement_state:String?
    let charge_quanta:String?;let balance_quanta:String?;let units_per_coin:String?
}
private struct MinutesQuote:Codable{
    let quote_token:String;let max_quanta:String;let units_per_coin:String;let expires_at:String
    var amount:Int64?{Int64(max_quanta)}
    var units:Int64?{Int64(units_per_coin)}
    var expires:Date?{let f=ISO8601DateFormatter();f.formatOptions=[.withInternetDateTime,.withFractionalSeconds];return f.date(from:expires_at) ?? ISO8601DateFormatter().date(from:expires_at)}
    var valid:Bool{guard let amount,let units,let expires else{return false};return amount>=0 && amount<=3_600_000_000_000_000 && units>0 && expires>Date() && !quote_token.isEmpty && quote_token.count<=16000}
}
private enum MinutesKind:String,Codable{case audio,minutes}
private struct MinutesJob:Codable{
    let id:String;let kind:MinutesKind;let offset:Double;let duration:Double
    var quote:MinutesQuote
    func route(_ op:String)->String{
        var c=URLComponents()
        c.path=kind == .audio ? "/api/subtitle-baidu":"/api/subtitle-translate"
        c.queryItems=[.init(name:"billing",value:"precise"),.init(name:"price",value:"site_fixed_v1"),.init(name:"op",value:op)]
        if kind == .minutes{c.queryItems?.append(.init(name:"tool",value:"minutes"))}
        return c.string!
    }
}
private struct MinutesJournal:Codable{
    var transcript=""
    var requirements=""
    var reviewed=false
    var minutes=""
    var title=""
    var audioConsumed=false
    var pending:MinutesJob?
    var lastCharge=""
}
private enum MinutesPayload{
    case audio(URL,Int)
    case text(String,String)
    var metadata:[String:Any]{switch self{
        case let .audio(_,size):return ["counts":[size]]
        case let .text(t,r):return ["counts":r.isEmpty ? [t.utf16.count]:[t.utf16.count,r.utf16.count]]
    }}
}
private struct MinutesPlanned{var job:MinutesJob;let payload:MinutesPayload}
private struct MinutesConfirmation:Identifiable{let id=UUID();let title:String;let detail:String}
enum MeetingFormatting{
    static func money(_ amount:Int64,units:Int64)->String{
        guard amount>=0,units>0 else{return "未知"}
        var raw=Decimal(amount)/Decimal(units),round=Decimal();NSDecimalRound(&round,&raw,4,.up)
        return NSDecimalNumber(decimal:round).stringValue+" 潼币"
    }
    static func stamp(_ t:Double)->String{
        let n=Int(max(0,min(36000,t.isFinite ? t:0)).rounded(.down))
        return String(format:"%02d:%02d",n/60,n%60)
    }
    static func normalized(_ transcript:String,_ requirements:String)throws->(String,String){
        let t=transcript.trimmingCharacters(in:.whitespacesAndNewlines),r=requirements.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !t.isEmpty,t.utf16.count<=12000,!t.contains("\0") else{throw APIError(code:0,detail:"逐字稿不可为空且不超过12000字符，请分批整理。")}
        guard r.utf16.count<=600,!r.contains("\0") else{throw APIError(code:0,detail:"编写要求最多600字符。")}
        return (t,r)
    }
}
struct MeetingTextDocument:FileDocument{
    static var markdownType:UTType{UTType(filenameExtension:"md",conformingTo:.text) ?? .plainText}
    static var readableContentTypes:[UTType]{[.plainText,markdownType]}
    var data:Data
    init(_ text:String){data=Data(text.utf8)}
    init(configuration:ReadConfiguration)throws{data=configuration.file.regularFileContents ?? Data()}
    func fileWrapper(configuration:WriteConfiguration)throws->FileWrapper{FileWrapper(regularFileWithContents:data)}
}
private struct MeetingAudioPart{let url:URL;let size:Int;let start:Double;let duration:Double}
private struct MeetingAudioInput{let folder:URL;let source:URL;let title:String;let duration:Double;let pieces:[MeetingAudioPart]}
private enum MeetingLocalAudio{
    static let rate=16000
    static let limit=35*1024*1024
    static let maxSeconds=600.0
    static let maxPCM=19_232_000
    static func readText(_ original:URL)throws->String{
        let access=original.startAccessingSecurityScopedResource();defer{if access{original.stopAccessingSecurityScopedResource()}}
        let size=try original.resourceValues(forKeys:[.fileSizeKey]).fileSize ?? 0
        guard size>0,size<=256*1024 else{throw APIError(code:0,detail:"请选择小于256KB的 TXT 或 Markdown 逐字稿。")}
        let d=try Data(contentsOf:original)
        guard let text=String(data:d,encoding:.utf8) ?? String(data:d,encoding:.utf16) else{throw APIError(code:0,detail:"文字文件不是UTF-8或UTF-16。")}
        let clean=text.trimmingCharacters(in:CharacterSet(charactersIn:"\u{FEFF}"))
        guard clean.utf16.count<=12000 else{throw APIError(code:0,detail:"逐字稿超过12000字符，请拆分后导入。")}
        return clean
    }
    static func open(_ original:URL)throws->MeetingAudioInput{
        let access=original.startAccessingSecurityScopedResource();defer{if access{original.stopAccessingSecurityScopedResource()}}
        let v=try original.resourceValues(forKeys:[.fileSizeKey,.isRegularFileKey])
        guard v.isRegularFile==true,let size=v.fileSize,size>0,size<=limit else{throw APIError(code:0,detail:"请选择不超过35 MB的会议录音。")}
        let folder=FileManager.default.temporaryDirectory.appendingPathComponent("TongChatMeeting-"+UUID().uuidString,isDirectory:true)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true,attributes:[.protectionKey:FileProtectionType.completeUntilFirstUserAuthentication])
        do{
            let ext=original.pathExtension.lowercased()
            let local=folder.appendingPathComponent("audio."+(ext.range(of:"^[a-z0-9]{1,8}$",options:.regularExpression) != nil ? ext:"m4a"))
            try FileManager.default.copyItem(at:original,to:local)
            let file=try AVAudioFile(forReading:local),from=file.processingFormat
            let duration=Double(file.length)/from.sampleRate
            guard duration.isFinite,duration>=1,duration<=maxSeconds+0.05 else{throw APIError(code:0,detail:"录音时长须为1秒至10分钟。")}
            guard let to=AVAudioFormat(commonFormat:.pcmFormatInt16,sampleRate:Double(rate),channels:1,interleaved:true),
                  let converter=AVAudioConverter(from:from,to:to),
                  let out=AVAudioPCMBuffer(pcmFormat:to,frameCapacity:8192)else{throw APIError(code:0,detail:"录音无法转换16k单声道。")}
            var pcm=Data(),readError:Error?,ended=false,empty=0
            while true{
                try Task.checkCancellation()
                out.frameLength=0;var err:NSError?
                let status=converter.convert(to:out,error:&err){requested,flag in
                    let remaining=max(0,file.length-file.framePosition)
                    if ended || remaining==0{ended=true;flag.pointee = .endOfStream;return nil}
                    let count=AVAudioFrameCount(min(Int64(max(1,requested)),remaining))
                    guard let inbuf=AVAudioPCMBuffer(pcmFormat:from,frameCapacity:count)else{readError=APIError(code:0,detail:"音频内存不足。");flag.pointee = .endOfStream;ended=true;return nil}
                    do{try file.read(into:inbuf,frameCount:count);if inbuf.frameLength==0{ended=true;flag.pointee = .endOfStream;return nil};flag.pointee = .haveData;return inbuf}
                    catch{readError=error;ended=true;flag.pointee = .endOfStream;return nil}
                }
                if let readError{throw readError};if let err{throw err}
                if out.frameLength>0{
                    guard let words=out.int16ChannelData?[0] else{throw APIError(code:0,detail:"PCM输出不可用。")}
                    pcm.append(Data(bytes:words,count:Int(out.frameLength)*2));empty=0
                    guard pcm.count<=maxPCM else{throw APIError(code:0,detail:"音频超过10分钟。")}
                }else{empty+=1}
                if status == .endOfStream{break}
                if status == .error || empty>8{throw APIError(code:0,detail:"音频解码未完成。")}
            }
            guard pcm.count>=rate*2,pcm.count%2==0 else{throw APIError(code:0,detail:"无有效可识别的录音。")}
            // 72–89s nearby low energy split, same bounded 3.2MB provider contract as Web.
            var pieces:[MeetingAudioPart]=[],start=0
            let frames=pcm.count/2
            func point(_ i:Int)->Double{let a=i*2;let x=Int16(bitPattern:UInt16(pcm[a])|UInt16(pcm[a+1])<<8);return Double(x)}
            while start<frames{
                var end=min(start+82*rate,frames)
                if end<frames{
                    let upper=min(frames-1,start+89*rate),lower=start+72*rate
                    var best=Double.greatestFiniteMagnitude
                    if lower<=upper{for at in stride(from:lower,through:upper,by:1600){
                        var energy=0.0
                        for j in stride(from:max(start,at-800),to:min(frames,at+800),by:8){let x=point(j);energy+=x*x}
                        if energy<best{best=energy;end=at}
                    }}
                }
                let sub=pcm.subdata(in:(start*2)..<(end*2))
                guard sub.count<=3_200_000,sub.count>0 else{throw APIError(code:0,detail:"录音分段失败。")}
                let dst=folder.appendingPathComponent("segment-\(pieces.count).pcm")
                try sub.write(to:dst,options:[.atomic,.completeFileProtectionUntilFirstUserAuthentication])
                pieces.append(MeetingAudioPart(url:dst,size:sub.count,start:Double(start)/Double(rate),duration:Double(end-start)/Double(rate)))
                start=end
            }
            return MeetingAudioInput(folder:folder,source:local,title:original.lastPathComponent,duration:Double(frames)/Double(rate),pieces:pieces)
        }catch{try? FileManager.default.removeItem(at:folder);throw error}
    }
}
@MainActor private final class MeetingWorkspace:ObservableObject{
    @Published var journal=MinutesJournal()
    @Published var busy=false
    @Published var note=""
    @Published var confirmation:MinutesConfirmation?
    @Published var ready=false
    @Published var player:AVPlayer?
    let store:Store
    let scope:String
    let key="meeting-minutes-journal-v1"
    private var input:MeetingAudioInput?
    private var planned:[MinutesPlanned]=[]
    var pending:Bool{journal.pending != nil}
    var hasRemaining:Bool{!planned.isEmpty}
    var locked:Bool{busy || pending || hasRemaining || confirmation != nil}
    init(store:Store){self.store=store;scope=store.scope;journal=DiskCache.read(MinutesJournal.self,scope,key,persistent:true) ?? MinutesJournal();if pending{note="上次任务尚未确认。请查询原任务，不要重新付费。"}}
    deinit{if let dir=input?.folder{try? FileManager.default.removeItem(at:dir)}}
    func save(){guard !scope.isEmpty,store.scope==scope else{return};DiskCache.save(journal,scope,key,persistent:true)}
    func persistPending(_ job:MinutesJob)->Bool{DiskCache.read(MinutesJournal.self,scope,key,persistent:true)?.pending?.id==job.id}
    func setTranscript(_ text:String){guard !locked else{return};journal.transcript=text;journal.reviewed=false;save()}
    func setRequirements(_ text:String){guard !locked else{return};journal.requirements=text;save()}
    func setReviewed(_ x:Bool){guard !locked else{return};journal.reviewed=x;save()}
    func setResult(_ text:String){guard !locked else{return};journal.minutes=text;save()}
    func importText(_ url:URL)async{
        guard !locked,store.scope==scope else{return};busy=true;defer{busy=false}
        do{let text=try await Task.detached{try MeetingLocalAudio.readText(url)}.value;guard store.scope==scope else{return};journal.transcript=text;journal.reviewed=false;save();note="文字已导入，请核对逐字稿。"}catch{note=error.localizedDescription}
    }
    func pick(_ url:URL)async{
        guard !locked,store.scope==scope else{return};busy=true;note="正在本机读取和分段录音…";defer{busy=false}
        do{
            let fresh=try await Task.detached(priority:.userInitiated){try MeetingLocalAudio.open(url)}.value
            guard store.scope==scope else{try? FileManager.default.removeItem(at:fresh.folder);return}
            player?.pause();if let dir=input?.folder{try? FileManager.default.removeItem(at:dir)}
            input=fresh;ready=true;player=AVPlayer(url:fresh.source);journal.title=fresh.title;journal.audioConsumed=false;journal.reviewed=false;save();note="录音准备完毕。可先试听，再查看百度识别价格。"
        }catch{note=error.localizedDescription}
    }
    private func newJob(_ kind:MinutesKind,offset:Double=0,duration:Double=0)->MinutesJob{
        MinutesJob(id:UUID().uuidString.lowercased(),kind:kind,offset:offset,duration:duration,quote:MinutesQuote(quote_token:"",max_quanta:"0",units_per_coin:"1",expires_at:""))
    }
    private func quote(_ item:MinutesPlanned)async throws->MinutesPlanned{
        var item=item
        let d=try await store.api.subtitleRequest(path:item.job.route("quote"),id:item.job.id,quote:nil,json:item.payload.metadata,binary:nil,timeout:20)
        let q=try JSONDecoder().decode(MinutesQuote.self,from:d)
        guard q.valid else{throw APIError(code:0,detail:"无法确认价格，未上传任何内容。")}
        item.job.quote=q;return item
    }
    func quoteAudio()async{
        guard !locked,!journal.audioConsumed,let input,store.scope==scope else{return};busy=true;defer{busy=false}
        do{
            var rows:[MinutesPlanned]=[]
            for (i,p) in input.pieces.enumerated(){guard store.scope==scope else{return};note="正在取得识别价格 \(i+1)/\(input.pieces.count)，未上传录音。";rows.append(try await quote(MinutesPlanned(job:newJob(.audio,offset:p.start,duration:p.duration),payload:.audio(p.url,p.size))))}
            try requestConfirmation(rows,.audio)
        }catch{note=error.localizedDescription}
    }
    func quoteMinutes()async{
        guard !locked,journal.reviewed,store.scope==scope else{return};busy=true;defer{busy=false}
        do{let (t,r)=try MeetingFormatting.normalized(journal.transcript,journal.requirements)
            let q=try await quote(MinutesPlanned(job:newJob(.minutes),payload:.text(t,r)))
            try requestConfirmation([q],.minutes)
        }catch{note=error.localizedDescription}
    }
    private func requestConfirmation(_ rows:[MinutesPlanned],_ kind:MinutesKind)throws{
        guard let units=rows.first?.job.quote.units,rows.allSatisfy({$0.job.quote.units==units})else{throw APIError(code:0,detail:"无法核对计费单位。")}
        var sum:Int64=0
        for row in rows{guard let price=row.job.quote.amount else{throw APIError(code:0,detail:"报价缺失。")};let (n,overflow)=sum.addingReportingOverflow(price);guard !overflow else{throw APIError(code:0,detail:"费用超出范围。")};sum=n}
        planned=rows
        confirmation=MinutesConfirmation(title:kind == .audio ? "确认识别会议录音":"确认生成会议纪要",detail:"本次最终报价上限："+MeetingFormatting.money(sum,units:units)+"。\n"+(kind == .audio ? "确认后将分段音频上传到百度识别普通话；请确认有权处理录音。":"确认后仅将已核对逐字稿及编写要求发送到 DeepSeek，不发送录音。")+(kind == .minutes && !journal.minutes.isEmpty ? "\n新结果将替换现有纪要，请先导出旧稿。":"")+"\n仅成功部分结算，确认前可取消。")
        note="已取得价格，未提交。"
    }
    func cancelQuote(){confirmation=nil;planned=[];note="已取消未提交的任务。"}
    func execute()async{
        guard !busy,!pending,!planned.isEmpty,store.scope==scope else{return}
        confirmation=nil;busy=true;defer{busy=false}
        while !planned.isEmpty,store.scope==scope{
            var row=planned[0]
            do{
                if !row.job.quote.valid || (row.job.quote.expires?.timeIntervalSinceNow ?? 0)<5{
                    let next=try await quote(row)
                    guard let n=next.job.quote.amount,let old=row.job.quote.amount,n<=old,next.job.quote.units==row.job.quote.units else{note="剩余任务价格已变化，未提交；请重新确认。";return}
                    row=next;planned[0]=row
                }
                let bytes:Data?,json:[String:Any]?
                switch row.payload{
                    case let .audio(url,size):
                        let raw=try Data(contentsOf:url);guard raw.count==size,size>0,size<=3_200_000,size%2==0 else{throw APIError(code:0,detail:"本地录音分段已失效，未上传。")};bytes=raw;json=nil
                    case let .text(t,r):
                        bytes=nil;json=r.isEmpty ? ["transcript":t]:["transcript":t,"requirements":r]
                }
                journal.pending=row.job
                if row.job.kind == .audio{journal.audioConsumed=true}
                save()
                guard persistPending(row.job) else{journal.pending=nil;throw APIError(code:0,detail:"无法安全保存原任务编号，未提交。")}
                note=row.job.kind == .audio ? "正在识别本段录音，请稍候…":"正在根据已确认的逐字稿生成纪要…"
                let result=try await store.api.subtitleRequest(path:row.job.route("run"),id:row.job.id,quote:row.job.quote.quote_token,json:json,binary:bytes,timeout:85)
                try apply(JSONDecoder().decode(MinutesReceipt.self,from:result),row.job)
                finish(row.job)
            }catch{
                if journal.pending?.id==row.job.id{
                    if let e=error as? APIError,[400,401,402,403,413,429].contains(e.code){
                        journal.pending=nil;save();note="本段未发起："+e.localizedDescription+"。请重新确认剩余任务。"
                    }else{await recoverInternal();if pending{note="原任务暂未确认，请查询原任务，不能重新提交。"}}
                }else{note=error.localizedDescription}
                return
            }
        }
        note="已完成，可核对内容并导出。";await balance()
    }
    private func apply(_ result:MinutesReceipt,_ job:MinutesJob)throws{
        guard journal.pending?.id==job.id,store.scope==scope else{throw APIError(code:0,detail:"登录账号已改变。")}
        if job.kind == .audio{
            guard let cues=result.cues,!cues.isEmpty,cues.count<=2000 else{throw APIError(code:0,detail:"原任务转写结果尚未确认。")}
            let words=cues.filter{$0.start.isFinite && $0.end.isFinite && $0.end>$0.start && !$0.text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty}.map{"["+MeetingFormatting.stamp(job.offset+max(0,min(job.duration,$0.start)))+"] "+$0.text.trimmingCharacters(in:.whitespacesAndNewlines)}.joined(separator:"\n")
            guard !words.isEmpty else{throw APIError(code:0,detail:"转写格式错误，请查原任务。")}
            let separator=journal.transcript.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty ? "":"\n\n"
            journal.transcript += separator+words
            journal.reviewed=false
        }else{
            guard let m=result.minutes,!m.title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty,!m.summary.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else{throw APIError(code:0,detail:"会议纪要结果尚未确认。")}
            journal.minutes=m.markdown()
        }
        if let a=result.charge_quanta.flatMap(Int64.init),let units=result.units_per_coin.flatMap(Int64.init),units>0{
            journal.lastCharge="最近成功段实扣 "+MeetingFormatting.money(a,units:units)
        }
    }
    private func finish(_ job:MinutesJob){journal.pending=nil;save();if planned.first?.job.id==job.id{planned.removeFirst()};note=job.kind == .audio ? "逐字稿已追加，请核对姓名及内容。":"纪要已生成，请核对后编辑/导出。"}
    func recover()async{guard pending,!busy,store.scope==scope else{return};busy=true;defer{busy=false};await recoverInternal();await balance()}
    private func recoverInternal()async{
        guard let job=journal.pending,store.scope==scope else{return}
        do{
            let raw=try await store.api.subtitleRequest(path:job.route("status"),id:job.id,quote:job.quote.quote_token,json:[:],binary:nil,timeout:25)
            let r=try JSONDecoder().decode(MinutesReceipt.self,from:raw)
            if r.cues != nil || r.minutes != nil{try apply(r,job);finish(job);return}
            switch r.settlement_state{
                case "released","not_launched":journal.pending=nil;save();note="原任务已确认未结算，请再次确认剩余任务。"
                case "paid_result_expired":finish(job);note="原任务已结算但结果过期，不会重复提交。"
                default:note="原任务仍未确认，请稍后查询。"
            }
        }catch{note="暂时无法查询原任务，保留原编号，不会重复提交。"}
    }
    func quoteRemaining()async{
        guard !busy,!pending,!planned.isEmpty,store.scope==scope else{return};busy=true;defer{busy=false}
        do{
            var rows:[MinutesPlanned]=[]
            for item in planned{var fresh=item;fresh.job=newJob(item.job.kind,offset:item.job.offset,duration:item.job.duration);rows.append(try await quote(fresh))}
            try requestConfirmation(rows,rows[0].job.kind)
        }catch{note=error.localizedDescription}
    }
    func cancelUnsent(){guard !busy,!pending else{return};planned=[];confirmation=nil;note="已取消尚未提交的任务；已有逐字稿和纪要保留。"}
    func clearDraft(){guard !locked else{return};journal.transcript="";journal.requirements="";journal.minutes="";journal.reviewed=false;save();note="本机草稿已清空，已结算任务不受影响。"}
    private func balance()async{if let a=try? await store.api.account(),store.scope==scope{store.rememberAccount(a)}}
}
struct MeetingMinutesView:View{
    @StateObject private var model:MeetingWorkspace
    @State private var importer=false
    @State private var isAudio=true
    @State private var exporter=false
    @State private var document=MeetingTextDocument("")
    @State private var fileName="会议纪要.md"
    @State private var fileType:UTType = MeetingTextDocument.markdownType
    @State private var clear=false
    @State private var replaceText=false
    @State private var preview=true
    @State private var error=""
    init(store:Store){_model=StateObject(wrappedValue:MeetingWorkspace(store:store))}
    var body:some View{
        Form{
            Section("① 录音转写（选填）"){
                Button{isAudio=true;importer=true}label:{Label("导入会议录音",systemImage:"waveform")}.disabled(model.locked)
                if !model.journal.title.isEmpty{Text(model.journal.title).font(.caption).foregroundStyle(.secondary)}
                if let player=model.player{
                    HStack{Button{player.play()}label:{Label("试听录音",systemImage:"play.circle")}.buttonStyle(.borderless);Button{player.pause()}label:{Label("暂停",systemImage:"pause.circle")}.buttonStyle(.borderless)}
                }
                Button{Task{await model.quoteAudio()}}label:{Label("获取百度逐字稿识别价格",systemImage:"text.bubble")}.disabled(model.locked || !model.ready || model.journal.audioConsumed)
                Text("MP3、M4A、WAV 等，1秒至10分钟、最多35MB；确认价格后才上传音频识别普通话。请勿上传涉密或无权处理的录音。").font(.caption).foregroundStyle(.secondary)
                if let c=model.store.account?.balance_cents{Text("当前余额 "+coins(c)+" 潼币").font(.footnote)}
            }
            Section("② 核对逐字稿"){
                Button{if model.journal.transcript.isEmpty{isAudio=false;importer=true}else{replaceText=true}}label:{Label("导入已有 TXT / Markdown 逐字稿",systemImage:"doc.text")}.disabled(model.locked)
                TextEditor(text:Binding(get:{model.journal.transcript},set:{model.setTranscript($0)})).frame(minHeight:180).disabled(model.locked)
                Text("\(model.journal.transcript.utf16.count) / 12000 字符 · 可直接粘贴、编辑；语音识别会追加带时间的逐字稿。").font(.caption).foregroundStyle(.secondary)
                Toggle("我已核对逐字稿（姓名、术语、数字等）",isOn:Binding(get:{model.journal.reviewed},set:{model.setReviewed($0)})).disabled(model.locked || model.journal.transcript.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                Button{export("会议逐字稿.txt",model.journal.transcript,.plainText)}label:{Label("保存逐字稿 TXT",systemImage:"square.and.arrow.up")}.disabled(model.journal.transcript.isEmpty || model.busy)
            }
            Section("③ DeepSeek 整理会议纪要"){
                TextField("编写要求（选填）：重点、读者、姓名/术语更正…",text:Binding(get:{model.journal.requirements},set:{model.setRequirements($0)}),axis:.vertical).lineLimit(3...6).disabled(model.locked)
                Text("\(model.journal.requirements.utf16.count) / 600 字符").font(.caption).foregroundStyle(.secondary)
                Button{Task{await model.quoteMinutes()}}label:{Label("获取生成纪要价格",systemImage:"sparkles")}.disabled(model.locked || !model.journal.reviewed || model.journal.transcript.isEmpty)
                Text("确认后仅发逐字稿与编写要求，按成功生成结算。请人工确认决议、负责人及截止时间。").font(.caption).foregroundStyle(.secondary)
            }
            if !model.note.isEmpty || model.busy || model.pending || model.hasRemaining{
                Section("处理状态"){
                    if model.busy{ProgressView()}
                    if !model.note.isEmpty{Text(model.note).font(.footnote)}
                    if !model.journal.lastCharge.isEmpty{Text(model.journal.lastCharge).font(.caption)}
                    if model.pending{Button("查询原任务（不重复提交）"){Task{await model.recover()}}.disabled(model.busy)}
                    if model.hasRemaining && !model.pending && model.confirmation==nil{Button("重新确认剩余任务价格"){Task{await model.quoteRemaining()}}.disabled(model.busy);Button("取消未提交任务"){model.cancelUnsent()}.disabled(model.busy)}
                }
            }
            Section("④ 纪要预览与导出"){
                if model.journal.minutes.isEmpty{Text("生成后显示摘要、讨论要点、决议、行动事项和待确认问题。").font(.caption).foregroundStyle(.secondary)}
                else{
                    Picker("显示方式",selection:$preview){Text("预览").tag(true);Text("编辑").tag(false)}.pickerStyle(.segmented)
                    if preview{
                        VStack(alignment:.leading,spacing:7){
                            ForEach(Array(model.journal.minutes.components(separatedBy:.newlines).enumerated()),id:\.offset){_,line in
                                if line.hasPrefix("# "){Text(String(line.dropFirst(2))).font(.title2.bold())}
                                else if line.hasPrefix("## "){Text(String(line.dropFirst(3))).font(.headline).padding(.top,6)}
                                else if !line.isEmpty{Text(line).font(.body).textSelection(.enabled)}
                            }
                        }.frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,6)
                    }else{TextEditor(text:Binding(get:{model.journal.minutes},set:{model.setResult($0)})).frame(minHeight:200).disabled(model.locked)}
                    Button{UIPasteboard.general.string=model.journal.minutes}label:{Label("复制纪要",systemImage:"doc.on.doc")}
                    Button{export("会议纪要.md",model.journal.minutes,MeetingTextDocument.markdownType)}label:{Label("保存 Markdown",systemImage:"square.and.arrow.up")}
                    Button{let plain=model.journal.minutes.replacingOccurrences(of:"(?m)^#{1,4}\\s+",with:"",options:.regularExpression);export("会议纪要.txt",plain,.plainText)}label:{Label("保存 TXT",systemImage:"square.and.arrow.up")}
                }
                if !error.isEmpty{Text(error).font(.caption).foregroundStyle(themeDanger)}
            }
            Section{Button("清空本机草稿",role:.destructive){clear=true}.disabled(model.locked)}
        }
        .tongThemeList().navigationTitle("转写会议纪要").toolbar(.hidden,for:.tabBar).navigationBarBackButtonHidden(model.busy)
        .fileImporter(isPresented:$importer,allowedContentTypes:isAudio ? [.audio,.mp3,.wav,.mpeg4Audio]:[.plainText,MeetingTextDocument.markdownType],allowsMultipleSelection:false){item in do{if let url=try item.get().first{if isAudio{Task{await model.pick(url)}}else{Task{await model.importText(url)}}}}catch{self.error=error.localizedDescription}}
        .fileExporter(isPresented:$exporter,document:document,contentType:fileType,defaultFilename:fileName){r in if case .failure(let e)=r{error=e.localizedDescription}}
        .alert(item:$model.confirmation){c in Alert(title:Text(c.title),message:Text(c.detail),primaryButton:.default(Text("确认提交")){Task{await model.execute()}},secondaryButton:.cancel(Text("取消")){model.cancelQuote()})}
        .confirmationDialog("导入将替换当前逐字稿。继续吗？",isPresented:$replaceText){Button("导入文字"){isAudio=false;importer=true}}
        .confirmationDialog("清空当前本机草稿？",isPresented:$clear){Button("清空",role:.destructive){model.clearDraft()}}
        .onDisappear{model.player?.pause();model.save()}
    }
    private func export(_ name:String,_ text:String,_ type:UTType){fileName=name;fileType=type;document=MeetingTextDocument(text);exporter=true}
}

