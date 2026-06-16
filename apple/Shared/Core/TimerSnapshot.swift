import Foundation

/// An immutable, codable picture of the timer at a moment in time.
///
/// This is the **single value the app publishes for everyone else to read** —
/// home-screen widgets, lock-screen widgets, the menu-bar extra, and the Live
/// Activity all render from a `TimerSnapshot` rather than touching the live
/// `TimerEngine` (which lives in a different process for the widgets).
///
/// The trick that makes widgets update *without* waking the app: instead of a
/// frozen number we publish a **deadline** (`Date`). SwiftUI's
/// `Text(timerInterval:)` and `ProgressView(timerInterval:)` count down to a
/// `Date` entirely on their own, so a running timer animates smoothly on the
/// lock screen with zero timeline refreshes. See `docs/06-widgets.md`.
struct TimerSnapshot: Codable, Equatable, Sendable {
    var mode: TimerMode
    var phase: PomodoroPhase?
    var isRunning: Bool
    var label: String

    /// When the current segment will hit zero (only meaningful while running
    /// in a countdown mode). For stopwatch this is the start instant instead.
    var deadline: Date?
    /// Seconds remaining captured at write time (used when paused, and as the
    /// value the menu bar shows between live ticks).
    var remainingSec: Int
    /// Total seconds for the current segment, for progress rings.
    var targetSec: Int
    /// Stopwatch elapsed seconds at write time.
    var elapsedSec: Int

    var cycleCount: Int
    var sessionsBeforeLongBreak: Int

    /// A neutral "nothing running" snapshot used as a default.
    static let idle = TimerSnapshot(
        mode: .pomodoro,
        phase: .work,
        isRunning: false,
        label: "",
        deadline: nil,
        remainingSec: PomodoroSettings.default.work * 60,
        targetSec: PomodoroSettings.default.work * 60,
        elapsedSec: 0,
        cycleCount: 0,
        sessionsBeforeLongBreak: PomodoroSettings.default.sessionsBeforeLongBreak
    )

    /// Label shown above the time (phase for pomodoro, mode otherwise).
    var headline: String {
        if mode == .pomodoro, let phase { return phase.label }
        return mode.label
    }

    /// Seconds to display right now. For a running countdown we derive it from
    /// the deadline so a freshly-read snapshot is never stale.
    var displaySeconds: Int {
        switch mode {
        case .stopwatch:
            return elapsedSec
        default:
            if isRunning, let deadline {
                return max(0, Int(deadline.timeIntervalSinceNow.rounded(.up)))
            }
            return remainingSec
        }
    }

    var progress: Double {
        guard targetSec > 0 else { return 0 }
        if mode == .stopwatch { return Double(elapsedSec % 60) / 60 }
        return min(1, Double(targetSec - displaySeconds) / Double(targetSec))
    }
}
