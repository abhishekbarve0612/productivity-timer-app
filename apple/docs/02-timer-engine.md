# The Timer Engine

This is the heart of the app: `TimerEngine` in
`apple/Shared/Core/TimerEngine.swift`. It's a faithful, line-for-line port of
the web app's React hook in `hooks/use-timer.ts`. If you've read that hook, you
already understand 90% of this file — the rest is just Swift idioms. This doc
walks through the differences.

## `@Observable` — your new `useState`

In React you reach for `useState` and the component re-renders when you call the
setter. In SwiftUI 1.0 you used a class conforming to `ObservableObject` and
annotated each reactive field with `@Published`. That ceremony is gone. The
`@Observable` macro (iOS 17 / macOS 14) makes **every stored property** a tracked
dependency automatically:

```swift
@MainActor
@Observable
final class TimerEngine {
    private(set) var isRunning = false
    private(set) var phase: PomodoroPhase = .work
    private(set) var remaining = PomodoroSettings.default.work * 60
    private(set) var elapsed = 0
    ...
}
```

Mutate `remaining` inside a tick and any view that *reads* `remaining` re-renders
— nothing else does. There's no `@Published`, no `objectWillChange`, no manual
publisher wiring. Think of it as: the whole object is reactive, and SwiftUI is
smart enough to track exactly which properties each view touched.

A few notes for a React person:

- `private(set)` means "everyone can read this, only I can write it." It's how
  the engine keeps full control of its own state machine — views observe, they
  don't mutate. This mirrors how `use-timer.ts` returns `isRunning` but only the
  hook's internal callbacks call `setIsRunning`.
- `var mode: TimerMode = .pomodoro { didSet { ... } }` is a **property
  observer**. `didSet` runs after the value changes — it's the Swift equivalent
  of a `useEffect` keyed on that one value. Compare to the web hook's
  `useEffect(..., [mode])`.

## `@MainActor` in one paragraph

`@MainActor` on the class means "every method and property here runs on the main
thread." UI work has to happen on the main thread, and since this engine drives
the UI, pinning the whole type to the main actor saves you from sprinkling
thread hops everywhere. The one place it shows up explicitly is the timer
callback, which fires on an arbitrary thread and hops back:

```swift
ticker = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
    Task { @MainActor in self?.tick() }
}
```

`[weak self]` is the same idea as being careful with stale closures in React —
it avoids a retain cycle (the engine owning the timer that owns the engine). In
JS the garbage collector handles this; in Swift you opt out of strong capture
explicitly.

## Deadline-based timing (the important idea)

Neither the web hook nor this engine ever decrements a counter on each tick.
That would drift, and it breaks the instant the OS throttles or backgrounds you.
Instead, when a countdown starts we record a **deadline** — an absolute `Date` —
and every tick we just compute `deadline - now`:

```swift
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
```

```swift
private func tick() {
    if mode == .stopwatch {
        elapsed = Int(Date().timeIntervalSince(stopwatchBase))
        return
    }
    let msLeft = deadline.timeIntervalSinceNow
    if msLeft <= 0 {
        remaining = 0
        stopTicking()
        ...
    }
    remaining = Int(msLeft.rounded(.up))
}
```

This is the exact same logic as `use-timer.ts`, where `deadlineRef.current =
Date.now() + secs * 1000` and the tick does `const msLeft =
deadlineRef.current - Date.now()`. The stopwatch is the mirror image: it stores a
`stopwatchBase` start instant (the web's `baseRef`) and reports `now - base`.

**Why this survives backgrounding.** On the web, `setInterval` is throttled —
sometimes to once per minute — when a tab is hidden, so a tick-based countdown
would silently fall behind. On iOS the OS may suspend your process entirely. In
both cases the tick simply stops firing. But because the truth lives in an
absolute `Date`, the moment you come back the very next tick recomputes
`deadline - now` and the displayed time is *already correct* — no catch-up loop,
no drift. The `Timer` is only there to refresh the pixels; it is not the source
of truth.

The 0.2s cadence (`withTimeInterval: 0.2`) matches the web's `setInterval(tick,
200)` — smooth enough for a sweeping progress ring without burning cycles.

## The control surface: start / pause / reset / skip

These map one-to-one with the functions returned by `useTimer`:

| Swift method | Web equivalent | What it does |
|---|---|---|
| `start()` | `start` | Sets the deadline (or stopwatch base) and starts ticking. Guarded by `guard !isRunning`. |
| `pause()` | `pause` | Stops the timer and **freezes** `remaining`/`elapsed` from the deadline so they're accurate. |
| `toggle()` | `toggle` | `isRunning ? pause() : start()`. |
| `reset()` | `reset` | Clears the segment. Returns the stopwatch seconds it cleared so the caller can log a session. |
| `skip()` | `skip` | Pomodoro-only; jumps to the next phase via `advancePomodoro()`. |

Note `pause()` doesn't just stop the timer — it recomputes the frozen value so
that when you resume, `start()` finds a correct `remaining` to build a fresh
deadline from. `reset()` returns an `Int` and is marked `@discardableResult`,
which tells Swift "callers may ignore this return value without a warning" — the
Pomodoro/timer modes return `0`, the stopwatch returns the cleared elapsed
seconds, exactly like the web hook's `(): number`.

## `advancePomodoro` — the state machine

This is the most logic-dense method, and it's a direct translation of the web's
`advancePomodoro`:

```swift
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
```

Work → (short or long) break → work, counting completed work sessions until
`sessionsBeforeLongBreak`, then resetting the cycle after the long break.
`autoStartBreaks` / `autoStartWork` decide whether the next phase rolls
straight into a fresh deadline or waits for you. When a countdown hits zero,
`tick()` calls `handleCountdownComplete()`, which fires `onComplete` (for logging
the session) and then `advancePomodoro()`.

## Callbacks instead of a returned object

The React hook *returns* values and takes `onComplete` as an argument. The Swift
engine instead exposes two closure properties the store wires up:

```swift
var onComplete: ((TimerComplete) -> Void)?
var onTransition: ((TimerSnapshot) -> Void)?
```

- `onComplete` fires once when a segment reaches zero — same as the web's
  `onComplete`. The store uses it to append a `SessionRecord` and play a chime.
- `onTransition` is new and has no web equivalent. It fires on every *transition*
  (start, pause, skip, phase change) — **not** every tick — via the private
  `emit()` helper. The store's `handleTransition` (in
  `apple/Shared/Store/AppStore.swift`) is what reacts to it.

## How `snapshot` feeds widgets

Native platforms have widgets, a menu-bar extra, and Live Activities — and
crucially, **widgets run in a separate process** and can't touch the live
`TimerEngine`. So the engine exposes one serializable value, `snapshot`:

```swift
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
```

Every `emit()` hands this `TimerSnapshot` to `onTransition`, and
`AppStore.handleTransition` saves it to a shared app group and reloads the
widgets. The clever part: the snapshot publishes the **deadline**, not a frozen
number. SwiftUI's `Text(timerInterval:)` counts down to a `Date` all by itself,
so a running lock-screen widget animates smoothly with zero refreshes from your
app. See `TimerSnapshot.swift` and `docs/06-widgets.md` for the full story.

## Tinker

1. **Change the tick cadence.** Set `withTimeInterval: 0.2` to `1.0` in
   `startTicking()`. Notice the displayed seconds still stay accurate (deadline
   math!) but the progress ring updates more coarsely — proof the timer is just a
   repaint trigger, not the clock.
2. **Add a 5-minute test long break.** In `advancePomodoro`, temporarily force
   `nextPhase = .longBreak` after the first work session and watch the cycle
   logic. Then revert.
3. **Log every transition.** Add `print("transition:", snapshot.headline,
   snapshot.isRunning)` inside `emit()` and start/pause/skip to see exactly when
   it fires (and confirm it does *not* fire on every tick).
4. **Break the deadline approach on purpose.** Make `tick()` do `remaining -= 1`
   instead of computing from `deadline`, run a timer, lock your phone for 30
   seconds, and watch it fall behind. Then put the deadline math back and feel
   the difference.
