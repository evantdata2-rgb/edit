# Apple SDK template integration (recommended if generated project differs)

On an actual Mac, use the official SDK installer; its template provides the authoritative SDK-specific build settings. Create a macOS App project with the name HIJLAN Studio, choose Swift and AppKit. Add a target using File > New > Target > macOS > Final Cut Pro Workflow Extension. Choose the containing app under Embed in Application.

1. Add every file from `Extension/*.swift` to the extension target only. Remove the template's duplicate principal view controller file from target membership. Use `HIJLANExtensionViewController` as the value of **ProExtensionPrincipalViewControllerClass** under **NSExtension** (the Swift principal declares this explicit Objective-C runtime name). Keep any other SDK-generated extension plist keys; merge the minimum-size dictionary and usage descriptions from this package.
2. Add `Resources/index.html`, `engine.js`, `panel.js`, and `sample.mp4` as individual files to Copy Bundle Resources in the extension target, not a blue folder reference. Ensure they're directly in the extension bundle's resource directory.
3. Preserve all SDK template framework link, embedding, runpath and extension settings. Do not redistribute Apple's SDK. Merge the supplied sandbox entitlements (do not remove template requirements).
4. Optionally replace the app's template delegate/main UI with Container/App.swift; if doing so remove the template's duplicate entry point. Add usage strings to app Info.plist.
5. Set signing for both, then build when authorized. Verify physical embed, app registration, host detection and acceptance tests in README.

The generated project is convenient but has not been compiled against an installed Apple SDK. The template approach avoids reconstructing SDK-version-specific settings.
