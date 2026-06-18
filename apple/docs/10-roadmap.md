# Roadmap — Medium-Priority Features

The **high-priority** features from our plan are implemented in this codebase:

- ✅ Keep screen awake while running (iOS + macOS) — [`03-screen-wake.md`](03-screen-wake.md)
- ✅ Live Activity: lock screen + Dynamic Island (iOS) — [`05-live-activity.md`](05-live-activity.md)
- ✅ Home-screen + lock-screen widgets (iOS) and desktop widgets (macOS) — [`06-widgets.md`](06-widgets.md)
- ✅ Scheduled notifications with action buttons + haptics — [`04-alerts.md`](04-alerts.md)
- ✅ Menu-bar live countdown with controls (macOS) — [`07-menu-bar-macos.md`](07-menu-bar-macos.md)
- ✅ Display-sleep prevention (macOS) — [`03-screen-wake.md`](03-screen-wake.md)

The **medium-priority** features below are documented here as clean extension
points rather than shipped, for two honest reasons: (1) several need a real
device and Apple Developer entitlements to validate, and this code was written
without a Mac in the loop; (2) keeping them out keeps the core small and
readable. Each comes with a concrete starting sketch so you can build it
incrementally while learning.

---

## 1. Siri Shortcuts / "Start my Pomodoro" (iOS + macOS) — App Intents

The modern way is the **App Intents** framework (no UI, works with Siri,
Shortcuts, and Spotlight). Add a new file to the app target:

```swift
import AppIntents

struct StartTimerIntent: AppIntent {
    static var title: LocalizedStringResource = "Start Tempo Timer"
    static var openAppWhenRun = true            // bring the app forward

    @MainActor
    func perform() async throws -> some IntentResult {
        // The app must be running to reach the live store. The simplest robust
        // approach: write an "intent" flag to the App Group, and have AppStore
        // act on it in `.onAppear` / scene-active.
        AppGroup.defaults.set("start", forKey: "tempo.pendingIntent")
        return .result()
    }
}

struct TempoShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: StartTimerIntent(),
                    phrases: ["Start my \(.applicationName) timer"])
    }
}
```

Then in `AppStore.init` (or a scene-phase observer) check
`tempo.pendingIntent` and call `engine.start()`. **Why a flag instead of calling
the engine directly?** An intent can run in a separate process; the App Group is
the reliable handoff — the same pattern the widgets already use.

> Validate on device; Siri phrases don't fire in the simulator reliably.

---

## 2. Picture-in-Picture floating timer (iOS) — AVKit

True PiP renders **video frames**, so a timer PiP means drawing the timer into a
pixel buffer and feeding it to an `AVSampleBufferDisplayLayer` driven by
`AVPictureInPictureController`. It's the most involved feature on this list.

Sketch of the moving parts:

```swift
import AVKit

final class TimerPiPController: NSObject {
    private let bufferLayer = AVSampleBufferDisplayLayer()
    private var pip: AVPictureInPictureController?

    func setup() {
        // 1. Configure AVAudioSession for .playback so PiP is allowed.
        // 2. Wrap bufferLayer in AVPictureInPictureController.ContentSource.
        // 3. Every ~1s, render the timer SwiftUI view → CGImage → CVPixelBuffer
        //    → CMSampleBuffer, and enqueue on bufferLayer.
    }
}
```

Steps to build it:
1. `ImageRenderer` (SwiftUI → `CGImage`) to rasterise a compact timer view.
2. Convert `CGImage` → `CVPixelBuffer` → `CMSampleBuffer` with a presentation
   timestamp.
3. `bufferLayer.enqueue(sampleBuffer)` on a `CADisplayLink` or 1 Hz timer.
4. Start PiP with `pip?.startPictureInPicture()`.

> **Recommendation:** on modern iOS the **Live Activity** already keeps the timer
> visible system-wide with far less code, so treat PiP as a "nice to have".
> Requires the `audio` background mode and a real device.

---

## 3. Focus Mode auto-enable during work sessions (iOS) — Focus filters

iOS can't *programmatically* turn on a Focus, but your app can publish a
**Focus filter** so the user wires "when Work Focus is on, do X" in Settings.
Add a `SetFocusFilterIntent`:

```swift
import AppIntents

struct WorkSessionFocusFilter: SetFocusFilterIntent {
    static var title: LocalizedStringResource = "Tempo Focus"
    @Parameter(title: "Auto-start focus") var autoStart: Bool

    func perform() async throws -> some IntentResult {
        AppGroup.defaults.set(autoStart, forKey: "tempo.focusFilterActive")
        return .result()
    }
}
```

Then react to the flag in `AppStore`. This is the Apple-blessed direction; there
is no API to force a Focus on.

---

## 4. iCloud sync of settings/history/presets — NSUbiquitousKeyValueStore

For small data (settings, presets, history), swap the App Group writes in
`Persisted` to also mirror into `NSUbiquitousKeyValueStore` (iCloud key-value,
1 MB limit) and observe its change notification:

```swift
let cloud = NSUbiquitousKeyValueStore.default
cloud.set(data, forKey: key); cloud.synchronize()

NotificationCenter.default.addObserver(
    forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
    object: cloud, queue: .main) { _ in /* reload into AppStore */ }
```

Add the **iCloud → Key-value storage** capability to both app targets. For
larger/relational data, graduate to **SwiftData + CloudKit** instead — that's a
bigger refactor of the `Persisted` layer.

> History can grow past the 1 MB KVS limit over time; cap it (e.g. last 500
> records) or move to SwiftData before relying on iCloud.

---

## 5. Global keyboard shortcuts (macOS)

In-app menu shortcuts are easy with `.keyboardShortcut`:

```swift
.commands {
    CommandMenu("Timer") {
        Button("Start / Pause") { store.engine.toggle() }
            .keyboardShortcut(.space, modifiers: [])
        Button("Reset") { store.resetTimer() }
            .keyboardShortcut("r")
    }
}
```

*System-wide* hotkeys (working when the app is in the background) need a
`KeyboardShortcuts`-style global monitor (`NSEvent.addGlobalMonitorForEvents`)
or a third-party package; that's a separate, optional addition.

---

## Suggested order to tackle these

1. **Global menu shortcuts (macOS)** — trivial, ~15 lines, all in-app.
2. **App Intents / Siri** — high value, moderate effort, teaches the App Group
   handoff pattern.
3. **iCloud KVS sync** — moderate, mostly in `Persisted`.
4. **Focus filter** — small, builds on App Intents.
5. **Picture-in-Picture** — save for last; most code, least marginal value given
   Live Activities already exist.
