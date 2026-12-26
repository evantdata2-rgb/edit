# Validation report — source migration

## Checked in the Linux workspace
- Original supplied Node test: passed.
- New Node engine suite: passed (frame math, deduplicated resources, escaped XML, ten-clip 30s output, timecode ranges, invalid input, speed and optical-flow markup, clip order and audio-range planning, English and Malayalam command parser).
- Panel JavaScript syntax: passed.
- Deterministic mocked DOM/WK message bridge test: passed (demo, command review, seek confirmation, scan progress routes, pause/resume, save, microphone route). Not a browser rendering or native SDK test.
- Demo FCPXML XML parse: passed (well-formed, ten clip elements). Not DTD-schema or FCP import validation.
- All plist and entitlements parse with Python plistlib; generated project ID references resolved.
- Browser-based panel integration test included, but not run successfully: Playwright installed, Chromium executable missing in this Linux workspace. Run `node Tests/panel.test.js` on a host with Playwright/Chromium. The test mocks the native bridge, not Final Cut Pro.

## Release gates — not run
- macOS Xcode compilation (Apple SDK unavailable here), SDK-template comparison, app signing and extension registration.
- Native view creation, layout, event observers, actual playhead move, FCPXML drag/drop and XML import with real FCP.
- Audio decoding, silence thresholds on sample with audio, cancellation and pause, microphone permissions/availability and source transcription/temporary-file cleanup.
- Retiming and audio sync inspection in FCP. Verify FCPXML DTD and drop target acceptance.
- Security/privacy, sandbox resource access, performance profiling with large footage, package signing/notarization.
- No DMG/installer or release uploaded. Original archive kept unchanged.
