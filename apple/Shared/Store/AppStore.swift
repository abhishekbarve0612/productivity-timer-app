import Foundation
import Observation
#if canImport(WidgetKit)
import WidgetKit
#endif

/// The top-level app state — the SwiftUI equivalent of `tempo-app.tsx`.
///
/// It owns every persisted value (settings, presets, checklist, history, …),
/// holds the `TimerEngine`, and wires the engine's callbacks to the native
/// side effects: publishing snapshots for widgets, keeping the screen awake,
/// driving the Live Activity, and scheduling notifications.
///
/// Inject one instance at the app root with `.environment(store)` and read it
/// anywhere with `@Environment(AppStore.self)`. See `docs/01-architecture.md`.
@MainActor
@Observable
final class AppStore {
    let engine = TimerEngine()

    // MARK: Persisted state (each `didSet` writes through to the App Group)
    var mode: TimerMode { didSet { engine.mode = mode; Persisted.save(mode, key: AppGroup.Key.mode) } }
    var pomodoro: PomodoroSettings { didSet { engine.pomodoro = pomodoro; Persisted.save(pomodoro, key: AppGroup.Key.pomodoro) } }
    var settings: AppSettings { didSet { didChangeSettings(oldValue) } }
    var label: String { didSet { engine.label = label; Persisted.save(label, key: AppGroup.Key.label) } }
    var checklist: [ChecklistItem] { didSet { Persisted.save(checklist, key: AppGroup.Key.checklist) } }
    var customPresets: [Preset] { didSet { Persisted.save(customPresets, key: AppGroup.Key.presets) } }
    var history: [SessionRecord] { didSet { Persisted.save(history, key: AppGroup.Key.history) } }

    // MARK: Transient UI state (not persisted)
    var focusMode = false

    /// Tracks whether a countdown was running, to choose start-vs-update for
    /// the Live Activity and to schedule notifications only on transitions.
    private var wasRunningCountdown = false

    init() {
        mode = Persisted.load(TimerMode.self, key: AppGroup.Key.mode, default: .pomodoro)
        pomodoro = Persisted.load(PomodoroSettings.self, key: AppGroup.Key.pomodoro, default: .default)
        settings = Persisted.load(AppSettings.self, key: AppGroup.Key.settings, default: .default)
        label = Persisted.load(String.self, key: AppGroup.Key.label, default: "")
        checklist = Persisted.load([ChecklistItem].self, key: AppGroup.Key.checklist, default: [])
        customPresets = Persisted.load([Preset].self, key: AppGroup.Key.presets, default: [])
        history = Persisted.load([SessionRecord].self, key: AppGroup.Key.history, default: [])

        configureEngine()
        observeNotificationActions()
    }

    // MARK: Derived

    var doneCount: Int { checklist.filter(\.done).count }
    var allPresets: [Preset] { Preset.builtIns + customPresets }
    var activePresetId: String? { allPresets.first { $0.matches(pomodoro) }?.id }

    var timeText: String { Formatting.time(engine.displaySec) }
    var phaseText: String { mode == .pomodoro ? engine.phase.label : mode.label }

    // MARK: Engine wiring

    private func configureEngine() {
        engine.mode = mode
        engine.pomodoro = pomodoro
        engine.timerMinutes = settings.timerMinutes
        engine.label = label

        engine.onComplete = { [weak self] info in self?.handleComplete(info) }
        engine.onTransition = { [weak self] snapshot in self?.handleTransition(snapshot) }

        // Publish an initial snapshot so widgets have something on first launch.
        handleTransition(engine.snapshot)
    }

    private func handleComplete(_ info: TimerComplete) {
        let record = SessionRecord(
            mode: info.mode,
            phase: info.phase,
            label: label.trimmingCharacters(in: .whitespaces),
            durationSec: info.durationSec,
            itemsCompleted: (info.phase == .work || info.mode != .pomodoro) ? doneCount : 0
        )
        history.append(record)

        if settings.soundEnabled { Sound.chime() }
        if settings.hapticsEnabled { Haptics.play(.success) }
    }

    private func handleTransition(_ snapshot: TimerSnapshot) {
        // 1. Publish for widgets / menu bar and refresh their timelines.
        Persisted.save(snapshot, key: AppGroup.Key.snapshot)
        reloadWidgets()

        // 2. Keep the screen awake only while actively running.
        ScreenWake.shared.setActive(settings.keepScreenAwake && snapshot.isRunning)

        // 3. Live Activity + scheduled notification for running countdowns.
        let runningCountdown = snapshot.isRunning && snapshot.mode != .stopwatch
        if runningCountdown {
            if wasRunningCountdown {
                LiveActivityController.shared.update(snapshot: snapshot)
            } else {
                LiveActivityController.shared.start(snapshot: snapshot)
            }
            scheduleCompletionNotification(snapshot)
        } else {
            LiveActivityController.shared.end()
            NotificationManager.shared.cancelScheduled()
        }
        wasRunningCountdown = runningCountdown
    }

    private func scheduleCompletionNotification(_ snapshot: TimerSnapshot) {
        guard settings.notificationsEnabled, let deadline = snapshot.deadline else { return }
        let title = "\(snapshot.headline) complete"
        let body = label.isEmpty ? "Tempo" : label
        NotificationManager.shared.scheduleCompletion(
            at: deadline,
            title: title,
            body: body,
            withSound: settings.soundEnabled
        )
    }

    private func reloadWidgets() {
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }

    // MARK: Settings side effects

    private func didChangeSettings(_ old: AppSettings) {
        Persisted.save(settings, key: AppGroup.Key.settings)
        if settings.timerMinutes != old.timerMinutes { engine.timerMinutes = settings.timerMinutes }
        if settings.notificationsEnabled && !old.notificationsEnabled {
            Task { await NotificationManager.shared.requestAuthorization() }
        }
    }

    // MARK: Notification action buttons

    private func observeNotificationActions() {
        NotificationCenter.default.addObserver(
            forName: .tempoNotificationAction, object: nil, queue: .main
        ) { [weak self] note in
            guard let action = note.object as? String else { return }
            Task { @MainActor in self?.handleNotificationAction(action) }
        }
    }

    private func handleNotificationAction(_ action: String) {
        switch action {
        case NotificationManager.Action.startBreak: engine.start()
        case NotificationManager.Action.skipBreak: engine.skip()
        case NotificationManager.Action.stop: engine.reset()
        default: break // default tap just opens the app
        }
    }

    // MARK: Intents from the UI

    /// Reset that also logs a stopwatch session, mirroring `handleReset` on web.
    func resetTimer() {
        let cleared = engine.reset()
        if mode == .stopwatch && cleared >= 1 {
            history.append(SessionRecord(
                mode: .stopwatch,
                phase: nil,
                label: label.trimmingCharacters(in: .whitespaces),
                durationSec: cleared,
                itemsCompleted: doneCount
            ))
        }
    }

    func applyPreset(_ p: Preset) {
        pomodoro.work = p.work
        pomodoro.shortBreak = p.shortBreak
        pomodoro.longBreak = p.longBreak
        pomodoro.sessionsBeforeLongBreak = p.sessionsBeforeLongBreak
    }

    func savePreset(named name: String) {
        customPresets.append(Preset(
            name: name,
            work: pomodoro.work,
            shortBreak: pomodoro.shortBreak,
            longBreak: pomodoro.longBreak,
            sessionsBeforeLongBreak: pomodoro.sessionsBeforeLongBreak
        ))
    }

    func renamePreset(id: String, to name: String) {
        if let i = customPresets.firstIndex(where: { $0.id == id }) { customPresets[i].name = name }
    }

    func deletePreset(id: String) {
        customPresets.removeAll { $0.id == id }
    }

    // Checklist
    func addItem(_ text: String) { checklist.append(ChecklistItem(text: text)) }
    func toggleItem(id: String) {
        if let i = checklist.firstIndex(where: { $0.id == id }) { checklist[i].done.toggle() }
    }
    func deleteItem(id: String) { checklist.removeAll { $0.id == id } }
    func clearChecklist() { checklist.removeAll() }
}
