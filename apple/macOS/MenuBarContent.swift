import SwiftUI

/// The menu-bar label: a live `MM:SS` next to a phase-tinted dot while running,
/// or just the app glyph when idle.
///
/// The label reads the `@Observable` engine's state directly (`isRunning`,
/// `displaySec`, `phase`), so SwiftUI re-renders it whenever the engine ticks —
/// no separate timer needed.
///
/// IMPORTANT: do **not** wrap this in a `TimelineView` (or any self-invalidating
/// view). In a `MenuBarExtra` with `.menuBarExtraStyle(.window)`, a label that
/// continuously requests updates drives SwiftUI into an infinite
/// `requestUpdate → setImage → requestUpdate` loop: it re-renders the
/// status-bar button image forever, pinning the main thread (memory ballooned to
/// ~1 GB) so the app window never draws. The engine's own observation is enough.
struct MenuBarLabel: View {
    @Environment(AppStore.self) private var store
    private var engine: TimerEngine { store.engine }

    var body: some View {
        if engine.isRunning {
            HStack(spacing: 4) {
                Image(systemName: "circle.fill")
                    .font(.system(size: 7))
                    .foregroundStyle(Theme.accent(for: store.mode, phase: engine.phase))
                Text(Formatting.time(engine.displaySec)).monospacedDigit()
            }
        } else {
            Image(systemName: "timer")
        }
    }
}

/// The panel shown when the menu-bar item is clicked: phase, time, and the full
/// set of controls — so you never have to open the main window to drive a session.
struct MenuBarContent: View {
    @Environment(AppStore.self) private var store
    private var engine: TimerEngine { store.engine }
    private var color: Color { Theme.accent(for: store.mode, phase: engine.phase) }

    var body: some View {
        @Bindable var store = store

        VStack(spacing: 14) {
            Picker("", selection: $store.mode) {
                ForEach(TimerMode.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            VStack(spacing: 2) {
                Text(store.phaseText.uppercased())
                    .font(.caption2.weight(.semibold)).tracking(1.5)
                    .foregroundStyle(.secondary)
                Text(store.timeText)
                    .font(.system(size: 44, weight: .light, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(color)
            }

            if store.mode == .pomodoro {
                CycleDots(total: store.pomodoro.sessionsBeforeLongBreak,
                          completed: engine.cycleCount, color: color)
            }

            TimerControls(
                isRunning: engine.isRunning,
                showSkip: store.mode == .pomodoro,
                color: color,
                onToggle: engine.toggle,
                onReset: store.resetTimer,
                onSkip: engine.skip
            )

            Divider()

            HStack {
                Button("Open Window") {
                    NSApp.activate(ignoringOtherApps: true)
                    NSApp.windows.first?.makeKeyAndOrderFront(nil)
                }
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
            }
            .font(.caption)
        }
        .padding(16)
        .frame(width: 260)
    }
}
