import SwiftUI

/// Start/pause, reset, and (Pomodoro-only) skip buttons.
struct TimerControls: View {
    var isRunning: Bool
    var showSkip: Bool
    var color: Color
    var onToggle: () -> Void
    var onReset: () -> Void
    var onSkip: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            Button(action: onReset) {
                Image(systemName: "arrow.counterclockwise")
                    .font(.title3)
                    .frame(width: 48, height: 48)
            }
            .buttonStyle(.bordered)
            .clipShape(Circle())
            .accessibilityLabel("Reset")

            Button(action: onToggle) {
                Image(systemName: isRunning ? "pause.fill" : "play.fill")
                    .font(.title)
                    .frame(width: 72, height: 72)
            }
            .buttonStyle(.borderedProminent)
            .tint(color)
            .clipShape(Circle())
            .accessibilityLabel(isRunning ? "Pause" : "Start")

            Button(action: onSkip) {
                Image(systemName: "forward.fill")
                    .font(.title3)
                    .frame(width: 48, height: 48)
            }
            .buttonStyle(.bordered)
            .clipShape(Circle())
            .opacity(showSkip ? 1 : 0)
            .disabled(!showSkip)
            .accessibilityLabel("Skip")
        }
    }
}
