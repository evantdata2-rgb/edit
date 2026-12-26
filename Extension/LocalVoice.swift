import AVFoundation
import Speech
import Foundation

/// Voice input is opt-in. If Malayalam on-device recognition is unavailable,
/// typed commands remain usable; there is no network fallback.
final class LocalVoice {
    var onText: ((String)->Void)?
    var onState: ((Bool,String,Bool)->Void)?
    private let audioEngine = AVAudioEngine()
    private var recognizer:SFSpeechRecognizer?
    private var request:SFSpeechAudioBufferRecognitionRequest?
    private var task:SFSpeechRecognitionTask?
    private var token = UUID()
    private var installed = false
    private var starting = false

    func start() {
        guard !starting,task == nil else{return}
        guard let recognizer = SFSpeechRecognizer(locale:Locale(identifier:"ml-IN")),recognizer.isAvailable,
              recognizer.supportsOnDeviceRecognition else {
            onState?(false,"On-device Malayalam speech is unavailable on this Mac. Type commands instead.",true);return
        }
        self.recognizer = recognizer;starting=true;token=UUID();let current = token
        onState?(true,"Requesting local microphone and speech access…",false)
        SFSpeechRecognizer.requestAuthorization { [weak self] auth in
            DispatchQueue.main.async {
                guard let self = self,self.token==current else{return}
                guard auth == .authorized else{self.finish("Speech recognition permission denied.",error:true);return}
                AVCaptureDevice.requestAccess(for:.audio) { [weak self] allowed in
                    DispatchQueue.main.async {
                        guard let self = self,self.token==current else{return}
                        guard allowed else {self.finish("Microphone permission denied.",error:true);return}
                        self.record(recognizer,current:current)
                    }
                }
            }
        }
    }
    private func record(_ recognizer:SFSpeechRecognizer,current:UUID) {
        let req = SFSpeechAudioBufferRecognitionRequest()
        req.requiresOnDeviceRecognition = true;req.shouldReportPartialResults=true
        request=req
        let node = audioEngine.inputNode
        let format=node.outputFormat(forBus:0)
        guard format.channelCount>0,format.sampleRate>0 else{finish("No microphone input.",error:true);return}
        node.installTap(onBus:0,bufferSize:1024,format:format){buffer,_ in req.append(buffer)}
        installed=true
        audioEngine.prepare()
        do {try audioEngine.start()} catch {finish(error.localizedDescription,error:true);return}
        starting=false
        onState?(true,"Listening on-device. Stop and review the recognized command.",false)
        task=recognizer.recognitionTask(with:req){[weak self] result,error in
            DispatchQueue.main.async {
                guard let self = self,self.token==current else{return}
                if let result=result {self.onText?(result.bestTranscription.formattedString)}
                if let error=error {self.finish(error.localizedDescription,error:true)}
                else if result?.isFinal==true {self.finish("Review recognized text before applying.",error:false)}
            }
        }
    }
    func stop(){if starting || task != nil || installed {finish("Microphone stopped. Review the recognized text.",error:false)}}
    private func finish(_ message:String,error:Bool){
        token=UUID();starting=false
        if audioEngine.isRunning {audioEngine.stop()}
        if installed {audioEngine.inputNode.removeTap(onBus:0);installed=false}
        request?.endAudio();task?.cancel();request=nil;task=nil;recognizer=nil
        onState?(false,message,error)
    }
}
