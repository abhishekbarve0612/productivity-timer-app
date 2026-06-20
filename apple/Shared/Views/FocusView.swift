import SwiftUI

/// Distraction-free "focus" surface — a screensaver for your timer.
///
/// On macOS this is hosted in a borderless, screensaver-level overlay window
/// (see `FocusWindow`), so entering focus blacks out the whole display and
/// leaves only the timer. On iOS it's a `fullScreenCover`.
///
/// The ring, the time, and a dim wall clock in the corner stay visible at all
/// times. The transport controls and the exit button fade away when the pointer
/// goes idle and return the instant it moves — and on macOS the cursor hides
/// too. The phase-tinted glow behind the ring breathes slowly while running and
/// holds still when paused (disabled under Reduce Motion).
struct FocusView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Called to leave focus. macOS tears the overlay window down; iOS just
    /// flips `store.focusMode`. Kept as a closure so the view doesn't need to
    /// know which presentation it's in.
    var onExit: () -> Void

    @State private var chromeShown = true
    @State private var idleTask: Task<Void, Never>?
    @State private var breathing = false
    #if os(macOS)
    @State private var cursorHidden = false
    #endif

    private var engine: TimerEngine { store.engine }
    private var color: Color { Theme.accent(for: store.mode, phase: engine.phase) }
    private var running: Bool { engine.isRunning }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            glow
            centerpiece
            chrome
        }
        .environment(\.colorScheme, .dark)
        .contentShape(Rectangle())
        .onTapGesture { wake() }                  // touch (iOS) / click to reveal
        .onContinuousHover { phase in
            if case .active = phase { wake() }     // pointer movement (macOS/iPad)
        }
        #if os(macOS)
        .onExitCommand(perform: leave)             // ESC
        #endif
        .onAppear { wake(); breathing = running }
        .onDisappear { idleTask?.cancel(); showCursor() }
        .onChange(of: running) { _, isRunning in breathing = isRunning }
    }

    // MARK: - Layers

    /// A soft, low-contrast accent glow that slowly breathes while the timer
    /// runs — the only thing on screen that moves, so it reads as ambient rather
    /// than as a distraction.
    private var glow: some View {
        RadialGradient(
            colors: [color.opacity(0.18), .clear],
            center: .center, startRadius: 0, endRadius: 540
        )
        .blendMode(.screen)
        .scaleEffect(breathing ? 1.08 : 0.9)
        .opacity(running ? 1 : 0.45)
        .animation(
            reduceMotion || !running
                ? .easeOut(duration: 0.6)
                : .easeInOut(duration: 4).repeatForever(autoreverses: true),
            value: breathing
        )
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private var centerpiece: some View {
        VStack(spacing: 26) {
            Text(store.phaseText.uppercased())
                .font(.system(.footnote, design: .rounded).weight(.semibold))
                .tracking(4)
                .foregroundStyle(.white.opacity(0.40))

            TimerRing(
                progress: engine.progress,
                color: color,
                dimmed: store.mode == .stopwatch && !running,
                scale: 1.6
            ) {
                Text(store.timeText)
                    .font(.system(size: 112, weight: .ultraLight, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .contentTransition(.numericText())
            }

            if !store.label.isEmpty {
                Text(store.label)
                    .font(.system(.title3, design: .rounded))
                    .foregroundStyle(.white.opacity(0.50))
            }
        }
    }

    /// Corners + transport. Wall clock stays; the rest fades with the pointer.
    private var chrome: some View {
        VStack {
            HStack(alignment: .top) {
                Button(action: leave) {
                    Label("Exit Focus", systemImage: "arrow.down.right.and.arrow.up.left")
                        .font(.system(.callout, design: .rounded))
                        .foregroundStyle(.white.opacity(0.75))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(.white.opacity(0.08), in: Capsule())
                }
                .buttonStyle(.plain)
                .opacity(chromeShown ? 1 : 0)

                Spacer()

                WallClock(showSeconds: store.settings.showClockSeconds)
            }

            Spacer()

            TimerControls(
                isRunning: running,
                showSkip: store.mode == .pomodoro,
                color: color,
                onToggle: engine.toggle,
                onReset: store.resetTimer,
                onSkip: engine.skip
            )
            .opacity(chromeShown ? 1 : 0)
            .offset(y: chromeShown ? 0 : 14)
            .padding(.bottom, 44)
        }
        .padding(28)
        .animation(.easeInOut(duration: 0.35), value: chromeShown)
    }

    // MARK: - Idle behaviour

    /// Reveal the chrome + cursor, then arm a timer to hide them again.
    private func wake() {
        chromeShown = true
        showCursor()
        idleTask?.cancel()
        idleTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.5))
            guard !Task.isCancelled else { return }
            chromeShown = false
            hideCursor()
        }
    }

    private func leave() {
        idleTask?.cancel()
        showCursor()
        onExit()
    }

    private func hideCursor() {
        #if os(macOS)
        guard !cursorHidden else { return }
        cursorHidden = true
        NSCursor.hide()
        #endif
    }

    private func showCursor() {
        #if os(macOS)
        guard cursorHidden else { return }
        cursorHidden = false
        NSCursor.unhide()
        #endif
    }
}
