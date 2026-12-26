import Foundation
import AVFoundation
import Speech

/// On-device-only source transcription. A temporary local audio extract is
/// deleted after completion/cancel; the source file is untouched.
final class FileTranscriber {
    var onState: ((Bool,String,Bool)->Void)?
    var onResult: ((String,[[String:Any]])->Void)?
    private var token = UUID()
    private var exporter: AVAssetExportSession?
    private var task: SFSpeechRecognitionTask?
    private var recognizer: SFSpeechRecognizer?
    private var tempURL: URL?
    private(set) var running = false

    func start(url:URL, locale:String) {
        guard !running else{return}
        guard let rec = SFSpeechRecognizer(locale:Locale(identifier:locale)),rec.isAvailable,rec.supportsOnDeviceRecognition else {
            onState?(false,"Local speech recognition is unavailable for this language on this Mac.",true);return
        }
        let asset=AVURLAsset(url:url)
        guard !asset.tracks(withMediaType:.audio).isEmpty else {onState?(false,"This source has no audio track.",true);return}
        guard let export=AVAssetExportSession(asset:asset,presetName:AVAssetExportPresetAppleM4A) else{onState?(false,"Cannot extract source audio.",true);return}
        running=true;token=UUID();let current=token
        recognizer=rec;exporter=export
        let out=FileManager.default.temporaryDirectory.appendingPathComponent("hijlan-"+UUID().uuidString).appendingPathExtension("m4a")
        tempURL=out;export.outputURL=out;export.outputFileType = .m4a
        onState?(true,"Requesting local speech permission…",false)
        SFSpeechRecognizer.requestAuthorization { [weak self] auth in
            DispatchQueue.main.async {
                guard let self=self,self.token==current else{return}
                guard auth == .authorized else{self.finish("Speech permission denied.",error:true);return}
                self.onState?(true,"Extracting local audio…",false)
                export.exportAsynchronously {
                    DispatchQueue.main.async {
                        guard self.token==current else{try? FileManager.default.removeItem(at:out);return}
                        guard export.status == .completed else{self.finish(export.error?.localizedDescription ?? "Audio extract failed.",error:true);return}
                        self.recognize(rec,url:out,token:current)
                    }
                }
            }
        }
    }
    private func recognize(_ rec:SFSpeechRecognizer,url:URL,token current:UUID) {
        let req=SFSpeechURLRecognitionRequest(url:url);req.requiresOnDeviceRecognition=true;req.shouldReportPartialResults=true
        onState?(true,"Transcribing locally…",false)
        task=rec.recognitionTask(with:req){[weak self] result,error in
            DispatchQueue.main.async {
                guard let self=self,self.token==current else{return}
                if let t=result?.bestTranscription {
                    let words:[[String:Any]]=t.segments.map{["text":$0.substring,"start":$0.timestamp,"duration":$0.duration]}
                    self.onResult?(t.formattedString,words)
                }
                if let error=error{self.finish(error.localizedDescription,error:true)}
                else if result?.isFinal==true{self.finish("Transcript ready. Review accuracy before using it.",error:false)}
            }
        }
    }
    func stop(){if running{finish("Transcription stopped. Partial text may remain.",error:false)}}
    private func finish(_ message:String,error:Bool) {
        token=UUID();running=false;exporter?.cancelExport();task?.cancel();task=nil;exporter=nil;recognizer=nil
        if let tempURL=tempURL{try? FileManager.default.removeItem(at:tempURL)};tempURL=nil
        onState?(false,message,error)
    }
}
