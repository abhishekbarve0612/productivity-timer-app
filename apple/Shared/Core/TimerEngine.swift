import Foundation
import Observation

/// Information passed to `onComplete` when a segment finishes.
struct TimerComplete {
    let mode: TimerMode
    let phase: PomodoroPhase?
    let durationSec: Int
}

/// The timer's brain — a faithful port of the web app's `use-timer.ts`.
///
/// ## Why deadline-based?
/// We never decrement a counter on a tick. Instead, when the timer starts we
/// record a `deadline` (`Date`) and every tick we compute `deadline - now`.
/// This is immune to drift, dropped ticks, and the app being backgrounded:
/// when you come back, the math is simply correct. The web app does the same.
///
/// ## `@Observable`
/// The `@Observable` macro (iOS 17 / macOS 14) makes every stored property a
/// dependency that SwiftUI tracks automatically — mutate `remaining` in a tick
/// and any view reading it re-renders. No `@Published`, no `ObservableObject`.
/// See `docs/02-timer-engine.md` and `docs/08-swiftui-primer.md`.
@MainActor
@Observable
final class TimerEngine {

    // MARK: Inputs (set by the store as settings change)
    var mode: TimerMode = .pomodoro { didSet { if mode != oldValue { modeChanged() } } }
    var pomodoro: PomodoroSettings = .default { didSet { syncIdle() } }
    var timerMinutes: Int = AppSettings.default.timerMinutes { didSet { syncIdle() } }

    // MARK: Observable state
    private(set) var isRunning = false
    private(set) var phase: PomodoroPhase = .work
    private(set) var cycleCount = 0
    private(set) var remaining = PomodoroSettings.default.work * 60
    private(set) var elapsed = 0

    // MARK: Callbacks (wired by the store)
    /// Fired once when a segment reaches zero.
    var onComplete: ((TimerComplete) -> Void)?
    /// Fired on every *transition* (start/pause/skip/phase change) — not on
    /// every tick. The store uses it to publish a `TimerSnapshot` and drive
    /// screen-wake / Live Activity / notifications.
    var onTransition: ((TimerSnapshot) -> Void)?

    // MARK: Private timing state
    private var deadline = Date()
    private var stopwatchBase = Date()
    private var ticker: Timer?

    // MARK: Derived values

    /// Total seconds in the current segment (0 for the open-ended stopwatch).
    var targetSec: Int {
        switch mode {
        case .stopwatch: return 0
        case .timer: return max(1, timerMinutes * 60)
        case .pomodoro: return pomodoro.durationSeconds(for: phase)
        }
    }

    /// Seconds to show (counts up for stopwatch, down otherwise).
    var displaySec: Int { mode == .stopwatch ? elapsed : remaining }

    /// 0…1 progress for the ring.
    var progress: Double {
        if mode == .stopwatch { return Double(elapsed % 60) / 60 }
        guard targetSec > 0 else { return 0 }
        return min(1, Double(targetSec - remaining) / Double(targetSec))
    }

    /// Current immutable picture for widgets / Live Activity / menu bar.
    var snapshot: TimerSnapshot {
        TimerSnapshot(
            mode: mode,
            phase: phase,
            isRunning: isRunning,
            label: label,
            deadline: isRunning && mode != .stopwatch ? deadline : nil,
            remainingSec: remaining,
            targetSec: targetSec,
            elapsedSec: elapsed,
            cycleCount: cycleCount,
            sessionsBeforeLongBreak: pomodoro.sessionsBeforeLongBreak
        )
    }

    /// Label is owned by the store but mirrored here so `snapshot` carries it.
    var label = ""

    // MARK: Controls

    func start() {
        guard !isRunning else { return }
        if mode == .stopwatch {
            stopwatchBase = Date().addingTimeInterval(-Double(elapsed))
        } else {
            let secs = remaining > 0 ? remaining : targetSec
            remaining = secs
            deadline = Date().addingTimeInterval(Double(secs))
        }
        isRunning = true
        startTicking()
        emit()
    }

    func pause() {
        guard isRunning else { return }
        stopTicking()
        if mode == .stopwatch {
            elapsed = Int(Date().timeIntervalSince(stopwatchBase))
        } else {
            remaining = max(0, Int(deadline.timeIntervalSinceNow.rounded(.up)))
        }
        isRunning = false
        emit()
    }

    func toggle() { isRunning ? pause() : start() }

    /// Resets the current segment. For the stopwatch, returns the elapsed
    /// seconds that were cleared so the caller can log a session.
    @discardableResult
    func reset() -> Int {
        stopTicking()
        let wasRunning = isRunning
        isRunning = false
        if mode == .stopwatch {
            let cleared = wasRunning ? Int(Date().timeIntervalSince(stopwatchBase)) : elapsed
            elapsed = 0
            stopwatchBase = Date()
            emit()
            return cleared
        }
        remaining = targetSec
        emit()
        return 0
    }

    /// Skip the current Pomodoro phase (no-op in other modes).
    func skip() {
        guard mode == .pomodoro else { return }
        advancePomodoro()
    }

    // MARK: Ticking

    private func startTicking() {
        ticker?.invalidate()
        // 0.2s cadence matches the web app — smooth without being wasteful.
        ticker = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        tick()
    }

    private func stopTicking() {
        ticker?.invalidate()
        ticker = nil
    }

    private func tick() {
        if mode == .stopwatch {
            elapsed = Int(Date().timeIntervalSince(stopwatchBase))
            return
        }
        let msLeft = deadline.timeIntervalSinceNow
        if msLeft <= 0 {
            remaining = 0
            stopTicking()
            if mode == .timer {
                onComplete?(TimerComplete(mode: .timer, phase: nil, durationSec: targetSec))
                isRunning = false
                emit()
            } else {
                handleCountdownComplete()
            }
            return
        }
        remaining = Int(msLeft.rounded(.up))
    }

    private func handleCountdownComplete() {
        onComplete?(TimerComplete(
            mode: .pomodoro,
            phase: phase,
            durationSec: pomodoro.durationSeconds(for: phase)
        ))
        advancePomodoro()
    }

    private func advancePomodoro() {
        let current = phase
        var nextPhase: PomodoroPhase
        var nextCycle = cycleCount
        let autoStart: Bool

        if current == .work {
            nextCycle += 1
            nextPhase = nextCycle >= pomodoro.sessionsBeforeLongBreak ? .longBreak : .shortBreak
            autoStart = pomodoro.autoStartBreaks
        } else {
            nextPhase = .work
            if current == .longBreak { nextCycle = 0 }
            autoStart = pomodoro.autoStartWork
        }

        phase = nextPhase
        cycleCount = nextCycle
        let nextTarget = pomodoro.durationSeconds(for: nextPhase)
        remaining = nextTarget

        if autoStart {
            deadline = Date().addingTimeInterval(Double(nextTarget))
            isRunning = true
            startTicking()
        } else {
            stopTicking()
            isRunning = false
        }
        emit()
    }

    // MARK: Reactions to input changes

    /// Keep idle countdowns in sync when settings change (e.g. preset applied).
    private func syncIdle() {
        if !isRunning && mode != .stopwatch {
            remaining = targetSec
            emit()
        }
    }

    /// Reset transient state when the mode switches.
    private func modeChanged() {
        stopTicking()
        isRunning = false
        elapsed = 0
        switch mode {
        case .pomodoro:
            phase = .work
            cycleCount = 0
            remaining = pomodoro.work * 60
        case .timer:
            remaining = max(1, timerMinutes * 60)
        case .stopwatch:
            break
        }
        emit()
    }

    private func emit() { onTransition?(snapshot) }
}
