import Foundation

/// Global app preferences. Port of `AppSettings`, plus a couple of native-only
/// toggles (`keepScreenAwake`, `hapticsEnabled`) that don't exist on the web.
struct AppSettings: Codable, Equatable, Sendable {
    var soundEnabled: Bool
    var notificationsEnabled: Bool
    var showClockSeconds: Bool
    /// Default minutes for countdown ("timer") mode.
    var timerMinutes: Int
    /// Relative size of the timer ring (range `0.8…1.6`, `1` = default).
    var timerScale: Double

    // MARK: Native-only

    /// Prevent the display from sleeping while a timer is running.
    /// (Solves the "screen turns off" pain point.)
    var keepScreenAwake: Bool
    /// Fire haptic feedback on phase transitions (iPhone only).
    var hapticsEnabled: Bool

    static let scaleMin = 0.8
    static let scaleMax = 1.6

    static let `default` = AppSettings(
        soundEnabled: true,
        notificationsEnabled: false,
        showClockSeconds: false,
        timerMinutes: 10,
        timerScale: 1,
        keepScreenAwake: true,
        hapticsEnabled: true
    )
}
