import Foundation

/// A saved Pomodoro configuration the user can switch between with one tap.
/// Port of `Preset` from the web app.
struct Preset: Codable, Equatable, Identifiable, Sendable {
    var id: String
    var name: String
    var work: Int
    var shortBreak: Int
    var longBreak: Int
    var sessionsBeforeLongBreak: Int
    /// `true` for the bundled presets that cannot be deleted.
    var builtIn: Bool

    init(
        id: String = UUID().uuidString,
        name: String,
        work: Int,
        shortBreak: Int,
        longBreak: Int,
        sessionsBeforeLongBreak: Int,
        builtIn: Bool = false
    ) {
        self.id = id
        self.name = name
        self.work = work
        self.shortBreak = shortBreak
        self.longBreak = longBreak
        self.sessionsBeforeLongBreak = sessionsBeforeLongBreak
        self.builtIn = builtIn
    }

    /// The five bundled presets, matching `BUILT_IN_PRESETS` in the web app.
    static let builtIns: [Preset] = [
        Preset(id: "classic", name: "Classic", work: 25, shortBreak: 5, longBreak: 15, sessionsBeforeLongBreak: 4, builtIn: true),
        Preset(id: "deep-work", name: "Deep Work", work: 50, shortBreak: 10, longBreak: 20, sessionsBeforeLongBreak: 3, builtIn: true),
        Preset(id: "short-burst", name: "Short Burst", work: 15, shortBreak: 3, longBreak: 10, sessionsBeforeLongBreak: 4, builtIn: true),
        Preset(id: "ultradian", name: "Ultradian", work: 90, shortBreak: 20, longBreak: 30, sessionsBeforeLongBreak: 2, builtIn: true),
        Preset(id: "52-17", name: "52 / 17", work: 52, shortBreak: 17, longBreak: 25, sessionsBeforeLongBreak: 3, builtIn: true),
    ]

    /// Whether this preset's durations match the given live settings.
    func matches(_ p: PomodoroSettings) -> Bool {
        work == p.work
            && shortBreak == p.shortBreak
            && longBreak == p.longBreak
            && sessionsBeforeLongBreak == p.sessionsBeforeLongBreak
    }
}
