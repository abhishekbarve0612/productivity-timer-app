import Foundation

/// A completed session written to history. Port of `SessionRecord`.
///
/// `completedAt` is stored as a Unix timestamp in **milliseconds** to stay
/// byte-compatible with the web app's records, should you ever sync them.
struct SessionRecord: Codable, Equatable, Identifiable, Sendable {
    var id: String
    var mode: TimerMode
    var phase: PomodoroPhase?
    var label: String
    /// Elapsed (stopwatch) or target (timer/pomodoro) duration in seconds.
    var durationSec: Int
    var itemsCompleted: Int
    /// Unix epoch milliseconds.
    var completedAt: Double

    init(
        id: String = UUID().uuidString,
        mode: TimerMode,
        phase: PomodoroPhase?,
        label: String,
        durationSec: Int,
        itemsCompleted: Int,
        completedAt: Double = Date().timeIntervalSince1970 * 1000
    ) {
        self.id = id
        self.mode = mode
        self.phase = phase
        self.label = label
        self.durationSec = durationSec
        self.itemsCompleted = itemsCompleted
        self.completedAt = completedAt
    }

    /// A record counts toward focus-time stats (matches `isFocusRecord`).
    var isFocus: Bool {
        if mode == .pomodoro { return phase == .work }
        return true
    }

    var completedDate: Date {
        Date(timeIntervalSince1970: completedAt / 1000)
    }
}
