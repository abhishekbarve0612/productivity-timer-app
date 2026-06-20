import Foundation

/// Identifiers and storage shared across the app, widget extension, and Live
/// Activity.
///
/// ## Why this no longer uses an App Group container by default
/// An App Group is the classic way two processes (the app and its widget
/// extension) share `UserDefaults`. But on recent macOS, the *first* access to
/// a group container triggers the modal **"… would like to access data from
/// other apps"** privacy prompt. Because the app loads its entire persisted
/// state synchronously on the main thread at launch (`AppStore.init`), that
/// prompt blocked the main thread before the window could appear — the app
/// looked like it launched (Dock icon) but showed nothing.
///
/// The app's own settings/history/presets never actually needed to be shared,
/// so we store them in the normal per-app `UserDefaults` (`.standard`, which on
/// a sandboxed app is the app's private container — no prompt, no blocking).
///
/// The only data the widget genuinely needs is the live `TimerSnapshot`, and a
/// macOS desktop widget that reads shared state is a secondary feature. If you
/// want it later, set `useAppGroup = true` *and* keep the App Groups capability
/// on both targets — accept that it reintroduces the one-time privacy prompt.
enum AppGroup {
    /// Must match the App Groups capability if `useAppGroup` is enabled.
    static let identifier = "group.com.abhishekbarve.tempo"

    /// Flip to `true` to route storage through the shared App Group container
    /// (needed for live widget data; reintroduces the macOS privacy prompt).
    static let useAppGroup = false

    /// Defaults suite used for all persisted state.
    static var defaults: UserDefaults {
        guard useAppGroup, let suite = UserDefaults(suiteName: identifier) else {
            return .standard
        }
        return suite
    }

    /// Storage keys live in one place so the writer (app) and readers
    /// (widgets) never disagree on a string literal.
    enum Key {
        static let snapshot = "tempo.timer.snapshot"
        static let settings = "tempo.settings"
        static let pomodoro = "tempo.pomodoro"
        static let presets = "tempo.presets"
        static let history = "tempo.history"
        static let checklist = "tempo.checklist"
        static let label = "tempo.label"
        static let mode = "tempo.mode"
    }
}
