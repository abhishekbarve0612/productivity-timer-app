import Foundation
#if canImport(ActivityKit)
import ActivityKit
#endif

/// Describes the data model for the Live Activity (lock screen + Dynamic Island).
///
/// `ActivityAttributes` splits data in two:
/// - **static** fields (here, the things that don't change for the life of the
///   activity) live on the attributes struct itself;
/// - **dynamic** fields live in the nested `ContentState`, which you push
///   updates to while the activity is alive.
///
/// This type must compile in *both* the app target (which starts/updates the
/// activity) and the widget extension target (which renders it), so it lives in
/// `Shared/`. See `docs/05-live-activity.md`.
#if canImport(ActivityKit) && os(iOS)
struct TimerActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        /// "Focus", "Short Break", … shown as the activity's headline.
        var headline: String
        /// Optional session label the user typed.
        var label: String
        /// When the running segment reaches zero. Drives the self-updating
        /// `Text(timerInterval:)` so we rarely need to push updates.
        var deadline: Date
        /// Whether the timer is paused (we freeze the display when paused).
        var isRunning: Bool
        /// 0…1 progress used by the ring, captured at update time.
        var progress: Double
    }

    /// Static for the life of the activity: which mode started it.
    var modeRawValue: String
}
#endif
