import Foundation

/// The three top-level timer experiences, mirroring the web app.
///
/// - `pomodoro`: alternating focus / break phases with cycle tracking.
/// - `timer`: a plain countdown of a fixed number of minutes.
/// - `stopwatch`: counts up from zero.
enum TimerMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case pomodoro
    case timer
    case stopwatch

    var id: String { rawValue }

    /// Human label shown in the UI (matches `modeLabel` in the web app).
    var label: String {
        switch self {
        case .pomodoro: return "Pomodoro"
        case .timer: return "Timer"
        case .stopwatch: return "Stopwatch"
        }
    }
}

/// The phase a Pomodoro session is currently in.
enum PomodoroPhase: String, Codable, CaseIterable, Sendable {
    case work
    case shortBreak
    case longBreak

    /// Label shown in the timer ring (matches `phaseLabel` in the web app).
    var label: String {
        switch self {
        case .work: return "Focus"
        case .shortBreak: return "Short Break"
        case .longBreak: return "Long Break"
        }
    }

    /// Whether this phase counts as "focus time" for history/stats.
    var isFocus: Bool { self == .work }
}
