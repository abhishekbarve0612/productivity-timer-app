import SwiftUI

/// Centralised colours and a couple of shared style helpers, so the look stays
/// consistent and is easy to retheme in one place. See `docs/07-ui-views.md`.
enum Theme {
    /// Accent colour per Pomodoro phase (and per non-pomodoro mode).
    static func accent(for mode: TimerMode, phase: PomodoroPhase) -> Color {
        switch mode {
        case .stopwatch: return .blue
        case .timer: return .indigo
        case .pomodoro:
            switch phase {
            case .work: return .orange
            case .shortBreak: return .green
            case .longBreak: return .teal
            }
        }
    }
}

/// A frosted, rounded "card" background used by sheets and bars.
struct CardBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

extension View {
    func card() -> some View { modifier(CardBackground()) }
}
