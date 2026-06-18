import Foundation

/// Durations and auto-start behaviour for Pomodoro mode.
/// Direct port of `PomodoroSettings` from the web app (`lib/tempo/types.ts`).
struct PomodoroSettings: Codable, Equatable, Sendable {
    /// Focus length, in minutes.
    var work: Int
    /// Short break length, in minutes.
    var shortBreak: Int
    /// Long break length, in minutes.
    var longBreak: Int
    /// Number of work sessions completed before a long break is offered.
    var sessionsBeforeLongBreak: Int
    /// Automatically begin a break the moment a focus session ends.
    var autoStartBreaks: Bool
    /// Automatically begin the next focus session when a break ends.
    var autoStartWork: Bool

    static let `default` = PomodoroSettings(
        work: 25,
        shortBreak: 5,
        longBreak: 15,
        sessionsBeforeLongBreak: 4,
        autoStartBreaks: false,
        autoStartWork: false
    )

    /// Duration of a given phase in **seconds** (the engine works in seconds).
    func durationSeconds(for phase: PomodoroPhase) -> Int {
        switch phase {
        case .work: return work * 60
        case .shortBreak: return shortBreak * 60
        case .longBreak: return longBreak * 60
        }
    }
}
