import AppKit
import AVFoundation
import CoreMedia
import WebKit
import ProExtensionHost

/// The SDK's public host interface is used exclusively. No private APIs or simulated keystrokes.
@objc(HIJLANExtensionViewController)
final class ExtensionViewController: NSViewController, WKNavigationDelegate, FCPXTimelineObserver {
    private var web: WKWebView!
    private let drag = DraftDragView()
    private var host: FCPXHost?
    private var timeline: FCPXTimeline?
    private var draft = ""
    private var selected = Set<String>()
    private var ready = false
    private var observing = false
    private var readingMedia = false
    private var scanJob: AudioScanJob?
    private let voice = LocalVoice()
    private let transcriber = FileTranscriber()
    private lazy var bridge = ScriptBridge(self)

    override func loadView() {
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 720, height: 780))
        let configuration = WKWebViewConfiguration()
        configuration.userContentController.add(bridge, name: "host")
        configuration.websiteDataStore = .nonPersistent()
        web = WKWebView(frame: .zero, configuration: configuration)
        web.navigationDelegate = self
        web.translatesAutoresizingMaskIntoConstraints = false
        drag.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(web); root.addSubview(drag)
        NSLayoutConstraint.activate([
            web.topAnchor.constraint(equalTo: root.topAnchor),
            web.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            web.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            web.bottomAnchor.constraint(equalTo: drag.topAnchor),
            drag.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            drag.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            drag.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            drag.heightAnchor.constraint(equalToConstant: 48)
        ])
        view = root
        preferredContentSize = NSSize(width: 720, height: 780)
        if let url = Bundle(for: Self.self).url(forResource: "index", withExtension: "html") {
            web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        } else {
            web.loadHTMLString("<p>HIJLAN resources are missing. Check Copy Bundle Resources in Xcode.</p>", baseURL: nil)
        }
        transcriber.onState = { [weak self] active, message, error in self?.send(["type":"transcribeState","active":active,"message":message,"error":error]) }
        transcriber.onResult = { [weak self] text,words in self?.send(["type":"transcript","text":text,"words":words]) }
        voice.onText = { [weak self] text in self?.send(["type":"voice","text":text]) }
        voice.onState = { [weak self] recording, message, error in
            self?.send(["type":"voiceState","recording":recording,"message":message,"error":error])
        }
    }
    override func viewWillAppear() {
        super.viewWillAppear()
        host = ProExtensionHostSingleton() as? FCPXHost
        timeline = host?.timeline
        if !observing, let timeline = timeline { timeline.add(self); observing = true }
        updateHost()
    }
    override func viewWillDisappear() {
        super.viewWillDisappear()
        if observing { timeline?.remove(self); observing = false }
        scanJob?.stop(); voice.stop(); transcriber.stop()
    }
    deinit { if observing { timeline?.remove(self) }; scanJob?.stop(); voice.stop(); transcriber.stop() }

    func activeSequenceChanged() { DispatchQueue.main.async { [weak self] in self?.updateHost() } }
    func playheadTimeChanged() { DispatchQueue.main.async { [weak self] in self?.updateHost() } }
    func sequenceTimeRangeChanged() { DispatchQueue.main.async { [weak self] in self?.updateHost() } }
    private func updateHost() {
        let time = timeline?.playheadTime() ?? .invalid
        let valid = time.isNumeric && time.seconds.isFinite
        send(["type":"host", "connected":host != nil, "name":host?.name ?? "Final Cut Pro", "valid":valid, "seconds":valid ? time.seconds : 0])
    }
    private func send(_ value: [String:Any]) {
        guard ready, let data = try? JSONSerialization.data(withJSONObject: value, options: [.fragmentsAllowed]),
              let json = String(data: data, encoding: .utf8) else { return }
        // Serializing back into a JS object prevents interpolation of source-media names.
        web.evaluateJavaScript("window.receive("+json+")", completionHandler:nil)
    }
    private func status(_ message: String, error: Bool = false) { send(["type":"status","message":message,"error":error]) }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = navigationAction.request.url, url.isFileURL,
              url.lastPathComponent == "index.html",
              url.deletingLastPathComponent().standardizedFileURL.path == Bundle(for: Self.self).resourceURL?.standardizedFileURL.path else {
            decisionHandler(.cancel); return
        }
        decisionHandler(.allow)
    }
    fileprivate func receive(_ message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame, message.frameInfo.request.url?.isFileURL == true,
              let data = message.body as? [String:Any], let type = data["type"] as? String else { return }
        switch type {
        case "ready": ready = true; updateHost()
        case "pick", "demo": if !readingMedia && scanJob == nil { choose(demo: type == "demo") }
        case "draft":
            let xml = data["xml"] as? String ?? ""
            draft = (xml.utf8.count <= 8_000_000 && (xml.isEmpty || xml.hasPrefix("<?xml"))) ? xml : ""
            drag.xml = draft
        case "save": save()
        case "copy":
            guard !draft.isEmpty else {return}
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(draft, forType: .string)
            status("FCPXML copied as text.")
        case "seek":
            guard let seconds = data["seconds"] as? Double, seconds.isFinite, seconds >= 0, seconds < 864000,
                  let timeline = timeline, timeline.playheadTime().isNumeric else {status("Open an active Final Cut Pro sequence.", error:true);return}
            let actual = timeline.movePlayhead(to: CMTime(seconds:seconds, preferredTimescale:60000))
            if actual.isNumeric { status(String(format:"Playhead moved to %.3fs.",actual.seconds)) }
            else { status("Final Cut Pro rejected the playhead request.",error:true) }; updateHost()
        case "scan": scan(data)
        case "pause": scanJob?.pause()
        case "resume": scanJob?.resume()
        case "stop": scanJob?.stop()
        case "mic": if !transcriber.running { voice.start() } else {status("Stop transcription first.",error:true)}
        case "micStop": voice.stop()
        case "transcribe":
            guard let urlString=data["url"] as? String,selected.contains(urlString),let url=URL(string:urlString),
                  let locale=data["locale"] as? String,["ml-IN","en-US"].contains(locale) else{status("Select a source first.",error:true);return}
            voice.stop()
            transcriber.start(url:url,locale:locale)
        case "transcribeStop": transcriber.stop()
        case "copyTranscript":
            if let text=data["text"] as? String,text.utf8.count<1_000_000 {
                NSPasteboard.general.clearContents();NSPasteboard.general.setString(text,forType:.string);status("Transcript copied.")
            }
        case "presetSave":
            guard let values = data["values"] as? [String:Any],
                  let head = values["head"] as? Int, let tail = values["tail"] as? Int,
                  let fixed = values["fixed"] as? Int, let speed = values["speed"] as? Int,
                  let flow = values["flow"] as? Bool, head >= 0, tail >= 0, fixed >= 0, (1...400).contains(speed) else {status("Invalid preset.",error:true);return}
            UserDefaults.standard.set(["head":head,"tail":tail,"fixed":fixed,"speed":speed,"flow":flow], forKey:"HIJLAN.Preset")
            status("Preset saved locally.")
        case "presetLoad": send(["type":"preset","values":UserDefaults.standard.dictionary(forKey:"HIJLAN.Preset") as Any? ?? NSNull()])
        default: break
        }
    }
    private func choose(demo: Bool) {
        var urls: [URL] = []
        if demo {
            guard let url = Bundle(for: Self.self).url(forResource:"sample",withExtension:"mp4") else {status("Demo file missing.",error:true);return}
            urls = [url]
        } else {
            let panel = NSOpenPanel(); panel.allowsMultipleSelection = true
            panel.canChooseDirectories = false; panel.allowedFileTypes = ["mov","mp4","m4v"]
            guard panel.runModal() == .OK else {return}; urls = panel.urls
        }
        readingMedia = true; status("Reading media metadata…")
        let local = urls
        DispatchQueue.global(qos:.userInitiated).async { [weak self] in
            let result = Result { try local.map(MediaInspector.read) }
            DispatchQueue.main.async {
                guard let self = self else {return}; self.readingMedia = false
                switch result {
                case .success(let files):
                    self.selected = Set(files.compactMap{$0["url"] as? String})
                    self.send(["type":"files","files":files,"demo":demo])
                case .failure(let error): self.status(error.localizedDescription,error:true)
                }
            }
        }
    }
    private func save() {
        guard !draft.isEmpty else {status("Prepare a draft first.",error:true);return}
        let panel = NSSavePanel(); panel.nameFieldStringValue = "HIJLAN-Draft.fcpxml"
        panel.allowedFileTypes = ["fcpxml"]
        guard panel.runModal() == .OK, let url = panel.url else {return}
        do { try draft.write(to:url,atomically:true,encoding:.utf8); status("Saved. Import this FCPXML into a test library.") }
        catch {status(error.localizedDescription,error:true)}
    }
    private func scan(_ data: [String:Any]) {
        guard scanJob == nil, let files = data["files"] as? [[String:Any]], !files.isEmpty,
              files.count <= 1000, let threshold = data["threshold"] as? Double, (-70 ... -6).contains(threshold),
              let gap = data["gap"] as? Double, (0.2 ... 10).contains(gap),
              files.allSatisfy({ f in if let s = f["url"] as? String {return selected.contains(s)};return false }) else {
            send(["type":"scanStopped","message":"Invalid media or analysis settings.","error":true]);return
        }
        let job = AudioScanJob(); scanJob = job
        DispatchQueue.global(qos:.userInitiated).async { [weak self] in
            let result = Result { try job.run(files:files,threshold:threshold,gap:gap) { fraction, message in
                DispatchQueue.main.async { [weak self] in self?.send(["type":"progress","progress":fraction,"message":message]) }
            } }
            DispatchQueue.main.async {
                guard let self = self else {return};self.scanJob = nil
                switch result {
                case .success(let segments): self.send(["type":"scanDone","segments":segments])
                case .failure(let error): self.send(["type":"scanStopped","message":error.localizedDescription,"error":!job.isStopped])
                }
            }
        }
    }
}
private final class ScriptBridge: NSObject, WKScriptMessageHandler {
    weak var owner: ExtensionViewController?
    init(_ owner: ExtensionViewController) { self.owner = owner }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) { owner?.receive(message) }
}
