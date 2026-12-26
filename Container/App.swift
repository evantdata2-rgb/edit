import AppKit
import Darwin
import UniformTypeIdentifiers

@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    // This project deliberately has no storyboard or main nib. Create and retain
    // the delegate explicitly so LaunchServices and the command-line both start UI.
    static func main() {
        let application = NSApplication.shared
        let delegate = AppDelegate()
        application.setActivationPolicy(.regular)
        application.delegate = delegate
        withExtendedLifetime(delegate) { application.run() }
    }

    private var window: NSWindow!
    private var checkingLaunch: Bool { CommandLine.arguments.contains("--hijlan-launch-check") }
    func applicationDidFinishLaunching(_ notification: Notification) {
        let w = NSWindow(contentRect:NSRect(x:0,y:0,width:540,height:360),styleMask:[.titled,.closable,.miniaturizable],backing:.buffered,defer:false)
        window=w;w.title="HIJLAN Studio";w.isReleasedWhenClosed=false;w.center()
        let root=NSStackView();root.orientation = .vertical;root.alignment = .leading;root.spacing=14
        let title=NSTextField(labelWithString:"HIJLAN Studio");title.font = .systemFont(ofSize:29,weight:.semibold)
        let subtitle=NSTextField(wrappingLabelWithString:"A local-first editing workflow for Final Cut Pro.")
        let guide=NSTextField(wrappingLabelWithString:"Install in Applications, then open Final Cut Pro. If Final Cut Pro was already running, quit and reopen it. On its left toolbar, click Extensions and select HIJLAN Studio. Work in a test library until the extension and XML imports are verified.")
        let launch=NSButton(title:"Open Final Cut Pro",target:self,action:#selector(openFCP))
        launch.bezelStyle = .rounded
        let choose=NSButton(title:"Choose Final Cut Pro…",target:self,action:#selector(chooseFCP))
        choose.bezelStyle = .rounded
        [title,subtitle,guide,launch,choose].forEach{root.addArrangedSubview($0)}
        root.translatesAutoresizingMaskIntoConstraints=false;w.contentView!.addSubview(root)
        NSLayoutConstraint.activate([root.leadingAnchor.constraint(equalTo:w.contentView!.leadingAnchor,constant:24),root.trailingAnchor.constraint(equalTo:w.contentView!.trailingAnchor,constant:-24),root.topAnchor.constraint(equalTo:w.contentView!.topAnchor,constant:26)])
        w.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
        if checkingLaunch {
            // Exercise the actual event loop and window creation from the signed app.
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                let extensionPath = Bundle.main.builtInPlugInsURL?
                    .appendingPathComponent("HIJLAN Studio Extension.appex")
                let ext = extensionPath.flatMap { Bundle(url: $0) }
                let extensionPoint = (ext?.infoDictionary?["NSExtension"] as? [String: Any])?["NSExtensionPointIdentifier"] as? String
                let valid = self.window.isVisible
                    && NSApp.delegate === self
                    && extensionPoint == "com.apple.FinalCut.WorkflowExtension"
                    && Self.isFinalCut(identifier: "com.apple.FinalCut", name: nil)
                    && Self.isFinalCut(identifier: nil, name: "Final Cut Pro Trial")
                    && !Self.isFinalCut(identifier: "com.apple.FinalCut.WorkflowExtension", name: "HIJLAN Studio")
                print(valid ? "HIJLAN_LAUNCH_OK" : "HIJLAN_LAUNCH_FAILED")
                fflush(stdout)
                exit(valid ? EXIT_SUCCESS : EXIT_FAILURE)
            }
        }
    }
    // LaunchServices lookups may miss a relocated, renamed, or currently running app.
    // Never equate a nil lookup with "not installed."
    private static let finalCutIDs = ["com.apple.FinalCut", "com.apple.FinalCutPro", "com.apple.FinalCutTrial", "com.apple.FinalCutProTrial"]
    private static func isFinalCut(identifier: String?, name: String?) -> Bool {
        if let id=identifier, finalCutIDs.contains(where: { $0.caseInsensitiveCompare(id) == .orderedSame }) {
            return true
        }
        let normalized=(name ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return ["final cut pro","final cut pro trial"].contains(normalized)
    }
    @objc private func openFCP() {
        let workspace=NSWorkspace.shared
        if let running=workspace.runningApplications.first(where: {
            Self.isFinalCut(identifier: $0.bundleIdentifier, name: $0.localizedName)
        }) {
            if running.activate(options: []) { return }
            if let url=running.bundleURL { launchFCP(url); return }
        }
        for identifier in Self.finalCutIDs {
            if let url=workspace.urlForApplication(withBundleIdentifier: identifier) {
                launchFCP(url); return
            }
        }
        let applications=[URL(fileURLWithPath: "/Applications",isDirectory:true),
                          FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications",isDirectory:true)]
        for folder in applications {
            for name in ["Final Cut Pro.app","Final Cut Pro Trial.app"] {
                let url=folder.appendingPathComponent(name,isDirectory:true)
                if let bundle=Bundle(url:url),
                   Self.isFinalCut(identifier: bundle.bundleIdentifier,
                                   name: url.deletingPathExtension().lastPathComponent) {
                    launchFCP(url); return
                }
            }
        }
        // Let the user locate the original application without granting broad disk access.
        chooseFCP()
    }
    @objc private func chooseFCP() {
        let panel=NSOpenPanel()
        panel.title="Select Final Cut Pro"
        panel.message="Choose your installed Final Cut Pro.app. If it is already open, you can switch to it manually."
        panel.prompt="Open"
        panel.allowedContentTypes=[.applicationBundle]
        panel.canChooseDirectories=false
        panel.canChooseFiles=true
        panel.allowsMultipleSelection=false
        panel.directoryURL=URL(fileURLWithPath:"/Applications",isDirectory:true)
        panel.beginSheetModal(for:window) { [weak self] response in
            guard response == .OK, let self=self, let url=panel.url else { return }
            guard let bundle=Bundle(url:url),
                  Self.isFinalCut(identifier:bundle.bundleIdentifier,name:url.deletingPathExtension().lastPathComponent) else {
                self.showMessage("Please choose Final Cut Pro.app", "The selected application does not appear to be Final Cut Pro. Choose the installed app or open it manually.")
                return
            }
            self.launchFCP(url)
        }
    }
    private func launchFCP(_ url: URL) {
        let config=NSWorkspace.OpenConfiguration()
        config.activates=true
        NSWorkspace.shared.openApplication(at:url,configuration:config) { [weak self] _,error in
            if let error=error {
                DispatchQueue.main.async {
                    self?.showMessage("Could not open Final Cut Pro", error.localizedDescription + "\nYou can open Final Cut Pro manually and use its Extensions button.")
                }
            }
        }
    }
    private func showMessage(_ title:String,_ detail:String) {
        let alert=NSAlert()
        alert.messageText=title
        alert.informativeText=detail
        alert.addButton(withTitle:"OK")
        alert.beginSheetModal(for:window,completionHandler:nil)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool {true}
}
