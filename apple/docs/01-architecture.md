# Architecture

A map of how the pieces fit, and how each maps back to the web app you already
know.

## The big picture

```
                    ┌─────────────────────────────────────────┐
                    │                AppStore                  │   @Observable
                    │  settings · presets · checklist · history│   (the "brain")
                    │  mode · label · focusMode                │
                    │                                          │
                    │            ┌──────────────┐              │
                    │            │ TimerEngine  │  @Observable  │
                    │            │ counts down  │              │
                    │            └──────┬───────┘              │
                    └───────────────────┼──────────────────────┘
            onComplete / onTransition   │
        ┌───────────────┬───────────────┼───────────────┬───────────────┐
        ▼               ▼               ▼               ▼               ▼
   SwiftUI Views   ScreenWake   NotificationManager  LiveActivity   Persisted
   (RootView…)    (stay awake)   (scheduled alerts)  Controller    (App Group)
                                                                        │
                                                                        ▼
                                                        ┌───────────────────────────┐
                                                        │  Widget extension (separate │
                                                        │  process) reads TimerSnapshot│
                                                        │  → home/lock widgets + Live  │
                                                        │  Activity render             │
                                                        └───────────────────────────┘
```

## Two `@Observable` objects, one direction of data

- **`AppStore`** ([`Shared/Store/AppStore.swift`](../Shared/Store/AppStore.swift))
  is the single source of truth — the SwiftUI equivalent of your top-level
  `tempo-app.tsx` component. It owns every persisted value and wires the engine
  to the platform side effects.
- **`TimerEngine`** ([`Shared/Core/TimerEngine.swift`](../Shared/Core/TimerEngine.swift))
  is pure timer logic — a direct port of `hooks/use-timer.ts`. It knows nothing
  about notifications or widgets; it just exposes state and fires two callbacks.

The store injects the engine once and subscribes to it:

```swift
engine.onComplete   = { [weak self] info in self?.handleComplete(info) }
engine.onTransition = { [weak self] snap in self?.handleTransition(snap) }
```

`onComplete` fires when a segment hits zero (→ log history, chime, haptic).
`onTransition` fires on every *state change* — start, pause, skip, phase flip —
and is where all the native magic is coordinated:

```swift
private func handleTransition(_ snapshot: TimerSnapshot) {
    Persisted.save(snapshot, key: AppGroup.Key.snapshot)   // publish for widgets
    reloadWidgets()
    ScreenWake.shared.setActive(settings.keepScreenAwake && snapshot.isRunning)
    // start/update/end Live Activity + schedule/cancel notification …
}
```

## How web concepts map to native

| Web app | Native app | Notes |
|---|---|---|
| `tempo-app.tsx` (state hub) | `AppStore` | `@Observable` class instead of `useState` soup |
| `hooks/use-timer.ts` | `TimerEngine` | same deadline-based logic |
| `useState` / `useRef` | stored properties on `@Observable` | SwiftUI tracks reads automatically |
| `use-remote-storage` | `Persisted` + App Group `UserDefaults` | JSON-encoded, shared with widgets |
| `lib/tempo/types.ts` | `Shared/Models/*.swift` | one struct/enum per type |
| `lib/tempo/format.ts` | `Shared/Helpers/Formatting.swift` | identical functions |
| React components | `Shared/Views/*.swift` | see [`08-ui-views.md`](08-ui-views.md) |
| `navigator.wakeLock` (unreliable) | `ScreenWake` | real OS APIs |
| `Notification` API | `NotificationManager` | scheduled, with action buttons |
| browser tab title | menu bar / Live Activity / widgets | always-visible surfaces |

## The cross-process boundary

This is the one genuinely new idea versus the web. Widgets and the Live Activity
run in a **separate process** from your app — they can't read your live
`TimerEngine`. So the app publishes an immutable
[`TimerSnapshot`](../Shared/Core/TimerSnapshot.swift) into the shared App Group
on every transition, and the widget process reads it back.

The clever bit: a snapshot carries a **`deadline: Date`**, not a frozen number.
SwiftUI's `Text(timerInterval:)` counts down to a `Date` on its own, so a widget
animates a live countdown without the app pushing updates every second. The same
trick powers the menu bar, the lock screen, and the Live Activity.

## Dependency injection

The store is created once at the app entry point and handed to the view tree:

```swift
@main struct ProductivityTimerApp: App {
    @State private var store = AppStore()
    var body: some Scene {
        WindowGroup { RootView().environment(store) }
    }
}
```

Any view reads it with `@Environment(AppStore.self) private var store`. This is
SwiftUI's version of React Context — and exactly how the web app's
`RemoteStateProvider` shares state.

## Where to start reading the code

1. [`Shared/Core/TimerEngine.swift`](../Shared/Core/TimerEngine.swift) — the logic you already understand, in Swift.
2. [`Shared/Store/AppStore.swift`](../Shared/Store/AppStore.swift) — how state + side effects are wired.
3. [`Shared/Views/RootView.swift`](../Shared/Views/RootView.swift) — the main screen.

Then pick any feature doc. New to SwiftUI? Read
[`09-swiftui-primer.md`](09-swiftui-primer.md) first.
