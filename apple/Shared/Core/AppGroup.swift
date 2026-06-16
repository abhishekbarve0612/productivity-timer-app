import Foundation

/// Identifiers shared across the app, widget extension, and Live Activity.
///
/// An **App Group** is the only way separate processes (the main app and the
/// widget/Live-Activity extension run in *different* processes) can share data.
/// The shared `UserDefaults` suite below is the channel we use to publish the
/// current timer state so the widgets can render it without the app running.
///
/// > Tinker: if you change your bundle prefix in `project.yml`, update these to
/// > match, and enable the **App Groups** capability for *both* targets in Xcode
/// > with the same `group.…` identifier. Mismatched IDs are the #1 reason a
/// > widget shows stale or empty data.
enum AppGroup {
    /// Must match the App Group capability added to every target.
    static let identifier = "group.app.tempo"

    /// Shared defaults suite used to publish `TimerSnapshot` to widgets.
    static var defaults: UserDefaults {
        UserDefaults(suiteName: identifier) ?? .standard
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
