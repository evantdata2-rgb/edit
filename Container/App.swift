import AppKit
import Darwin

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
        let w = NSWindow(contentRect:NSRect(x:0,y:0,width:480,height:290),styleMask:[.titled,.closable,.miniaturizable],backing:.buffered,defer:false)
        window=w;w.title="HIJLAN Studio";w.isReleasedWhenClosed=false;w.center()
        let root=NSStackView();root.orientation = .vertical;root.alignment = .leading;root.spacing=14
        let title=NSTextField(labelWithString:"HIJLAN Studio");title.font = .systemFont(ofSize:29,weight:.semibold)
        let subtitle=NSTextField(wrappingLabelWithString:"A local-first editing workflow for Final Cut Pro.")
        let guide=NSTextField(wrappingLabelWithString:"Install this app in Applications and launch it once. Open Final Cut Pro, then select HIJLAN Studio from its workflow extensions menu. Work in a test library until the extension and XML imports are verified.")
        let launch=NSButton(title:"Open Final Cut Pro",target:self,action:#selector(openFCP))
        launch.bezelStyle = .rounded
        [title,subtitle,guide,launch].forEach{root.addArrangedSubview($0)}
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
                print(valid ? "HIJLAN_LAUNCH_OK" : "HIJLAN_LAUNCH_FAILED")
                fflush(stdout)
                exit(valid ? EXIT_SUCCESS : EXIT_FAILURE)
            }
        }
    }
    @objc private func openFCP() {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier:"com.apple.FinalCut") else {
            let alert=NSAlert();alert.messageText="Final Cut Pro is not installed.";alert.runModal();return
        }
        NSWorkspace.shared.openApplication(at:url,configuration:NSWorkspace.OpenConfiguration(),completionHandler:nil)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool {true}
}
