import SwiftUI

/// The main screen — the SwiftUI port of `tempo-app.tsx`'s layout.
///
/// Reads the shared `AppStore` from the environment. Because both the store and
/// its `engine` are `@Observable`, simply *reading* `store.engine.displaySec`
/// here subscribes this view to changes — every tick redraws the time, with no
/// manual subscription code. `@Bindable` gives us two-way `$` bindings into the
/// store for the mode switcher and the label field.
struct RootView: View {
    @Environment(AppStore.self) private var store

    @State private var showChecklist = false
    @State private var showSettings = false
    @State private var showHistory = false

    private let quickMinutes = [5, 10, 15, 25, 45, 60]

    private var engine: TimerEngine { store.engine }
    private var color: Color { Theme.accent(for: store.mode, phase: engine.phase) }

    var body: some View {
        @Bindable var store = store

        VStack(spacing: 20) {
            header

            Spacer(minLength: 0)

            ModeSwitcher(mode: $store.mode)

            TextField("Add a session label…", text: $store.label)
                .textFieldStyle(.plain)
                .multilineTextAlignment(.center)
                .font(.headline)
                .frame(maxWidth: 320)

            TimerRing(
                progress: engine.progress,
                color: color,
                dimmed: store.mode == .stopwatch && !engine.isRunning,
                scale: store.settings.timerScale
            ) {
                Text(store.phaseText.uppercased())
                    .font(.caption.weight(.semibold))
                    .tracking(2)
                    .foregroundStyle(.secondary)
                Text(store.timeText)
                    .font(.system(size: 56, weight: .light, design: .rounded))
                    .monospacedDigit()
                if store.mode == .pomodoro {
                    CycleDots(total: store.pomodoro.sessionsBeforeLongBreak,
                              completed: engine.cycleCount, color: color)
                        .padding(.top, 8)
                }
            }

            TimerControls(
                isRunning: engine.isRunning,
                showSkip: store.mode == .pomodoro,
                color: color,
                onToggle: engine.toggle,
                onReset: store.resetTimer,
                onSkip: engine.skip
            )

            modeOptions

            Button {
                store.focusMode = true
            } label: {
                Label("Focus", systemImage: "arrow.up.left.and.arrow.down.right")
                    .font(.subheadline)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)

            Spacer(minLength: 0)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        #if os(iOS)
        .background(Color(.systemBackground))
        #endif
        .fullScreenCoverCompat(isPresented: $store.focusMode) {
            FocusView()
        }
        .sheet(isPresented: $showChecklist) { ChecklistView() }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .sheet(isPresented: $showHistory) { HistoryView() }
    }

    private var header: some View {
        HStack {
            WallClock(showSeconds: store.settings.showClockSeconds)
            Spacer()
            HStack(spacing: 4) {
                toolbarButton("checklist", "Tasks") { showChecklist = true }
                    .overlay(alignment: .topTrailing) {
                        if !store.checklist.isEmpty {
                            Circle().fill(color).frame(width: 6, height: 6).offset(x: -6, y: 6)
                        }
                    }
                toolbarButton("clock.arrow.circlepath", "History") { showHistory = true }
                toolbarButton("gearshape", "Settings") { showSettings = true }
            }
        }
    }

    private func toolbarButton(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.body)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .frame(width: 36, height: 36)
        .accessibilityLabel(label)
    }

    @ViewBuilder private var modeOptions: some View {
        switch store.mode {
        case .pomodoro:
            PresetBar(presets: store.allPresets, activeId: store.activePresetId,
                      color: color, onApply: store.applyPreset)
        case .timer:
            QuickMinutesBar(options: quickMinutes, selected: store.settings.timerMinutes,
                            isRunning: engine.isRunning, color: color) { m in
                store.settings.timerMinutes = m
            }
        case .stopwatch:
            EmptyView()
        }
    }
}

// MARK: - Cross-platform full-screen cover

extension View {
    /// `fullScreenCover` exists only on iOS; on macOS fall back to a sheet.
    @ViewBuilder
    func fullScreenCoverCompat<Content: View>(
        isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        #if os(iOS)
        fullScreenCover(isPresented: isPresented, content: content)
        #else
        sheet(isPresented: isPresented, content: content)
        #endif
    }
}
