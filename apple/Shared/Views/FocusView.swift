import SwiftUI

/// Distraction-free full-screen timer. On iOS this is a `fullScreenCover`; on
/// macOS it falls back to a large sheet (see `fullScreenCoverCompat`).
struct FocusView: View {
    @Environment(AppStore.self) private var store
    private var engine: TimerEngine { store.engine }
    private var color: Color { Theme.accent(for: store.mode, phase: engine.phase) }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 28) {
                if !store.label.isEmpty {
                    Text(store.label)
                        .font(.title3)
                        .foregroundStyle(.white.opacity(0.7))
                }

                TimerRing(
                    progress: engine.progress,
                    color: color,
                    dimmed: store.mode == .stopwatch && !engine.isRunning,
                    scale: max(store.settings.timerScale, 1.2)
                ) {
                    Text(store.phaseText.uppercased())
                        .font(.caption.weight(.semibold)).tracking(2)
                        .foregroundStyle(.white.opacity(0.6))
                    Text(store.timeText)
                        .font(.system(size: 72, weight: .ultraLight, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                }

                TimerControls(
                    isRunning: engine.isRunning,
                    showSkip: store.mode == .pomodoro,
                    color: color,
                    onToggle: engine.toggle,
                    onReset: store.resetTimer,
                    onSkip: engine.skip
                )
            }
            .padding()

            VStack {
                HStack {
                    Spacer()
                    Button {
                        store.focusMode = false
                    } label: {
                        Image(systemName: "xmark")
                            .font(.title3)
                            .foregroundStyle(.white.opacity(0.6))
                            .padding()
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }
        }
        .preferredColorScheme(.dark)
    }
}
