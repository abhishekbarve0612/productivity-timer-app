# macOS Menu Bar

On the web you only have one place to put UI: the page. On the Mac you have two, and the second one is what makes a timer app feel *native*: the **menu bar** — that strip of icons in the top-right of the screen. A focus timer that vanishes the moment you switch to your editor is useless; a focus timer with a live countdown pinned to the menu bar is exactly right. That is what this file is about.

Relevant files:

- `apple/macOS/ProductivityTimerApp.swift` — the app entry point and its two scenes.
- `apple/macOS/MenuBarContent.swift` — the menu-bar label *and* the click-to-open panel.

## The old way vs. `MenuBarExtra`

If you read older macOS tutorials you'll see `NSStatusItem`, `NSStatusBar`, and a fair amount of AppKit plumbing to put an item in the menu bar, plus more plumbing to attach a popover to it. It works, but it's imperative Cocoa from another era.

Since **macOS 13**, SwiftUI has `MenuBarExtra` — a *scene* you declare declaratively, just like a window. No `NSStatusItem`, no manual popover wiring. You describe the label and the content, and the system manages the rest. From the doc comment in the entry point:

> `MenuBarExtra` (macOS 13+) replaces the old `NSStatusItem` dance entirely — it's pure SwiftUI.

## Scenes: the app is a list of "places to show UI"

A SwiftUI `App` doesn't have a `body` of views — it has a `body` of **scenes**. A scene is a top-level UI surface the OS manages: a window, a settings pane, or a menu-bar item. Coming from React, think less "component tree" and more "the OS-level containers your app contributes."

This app declares two scenes:

```swift
// apple/macOS/ProductivityTimerApp.swift
@main
struct ProductivityTimerApp: App {
    @State private var store = AppStore()

    init() {
        NotificationManager.shared.configure()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .frame(minWidth: 420, minHeight: 560)
        }
        .windowResizability(.contentMinSize)

        MenuBarExtra {
            MenuBarContent()
                .environment(store)
        } label: {
            MenuBarLabel()
                .environment(store)
        }
        .menuBarExtraStyle(.window) // a small panel, not a system menu
    }
}
```

Two things to notice up front:

1. **`@main`** marks this struct as the program's entry point — equivalent to the file your bundler treats as the root.
2. **`@State private var store = AppStore()`** creates *one* store that the whole app shares. It's injected into *both* scenes with `.environment(store)`. The window and the menu bar are not two copies of state — they're two views of the *same* `AppStore`. That single shared object is the entire reason the menu bar works while the window is closed (more below).

### `WindowGroup`

This is the normal app window, and it hosts the very same `RootView` that iOS uses (see `docs/08-ui-views.md`). `.windowResizability(.contentMinSize)` plus the `.frame(minWidth:minHeight:)` keep the window from shrinking below a usable size — a small, Mac-specific nicety with no web analogue.

### `MenuBarExtra`

`MenuBarExtra` takes two closures, mirroring its two visible parts:

- **`label:`** — what shows *in the menu bar itself* (the always-visible bit). Here, `MenuBarLabel()`.
- **the content closure** — what appears when you *click* the label. Here, `MenuBarContent()`.

## The label: a live countdown in the menu bar

The label has to update every second even though nothing is "running a render loop" up there. The web instinct would be a `setInterval` that calls `setState`. SwiftUI's idiomatic answer is `TimelineView`:

```swift
// apple/macOS/MenuBarContent.swift
struct MenuBarLabel: View {
    @Environment(AppStore.self) private var store
    private var engine: TimerEngine { store.engine }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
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
}
```

`TimelineView(.periodic(from: .now, by: 1))` re-evaluates its closure once per second. It's a *self-contained clock for the view*: you don't own a timer, you don't store ticks in state, you just describe "redraw on this schedule and read whatever's current." Each tick re-reads `engine.displaySec` and `engine.isRunning` and rebuilds the label — a phase-tinted dot plus `MM:SS` while running, or a plain `timer` glyph when idle.

Why `.periodic(by: 1)` here instead of leaning on the engine's own timer? Because the menu-bar label needs its own independent heartbeat. The doc comment spells it out:

> `TimelineView(.periodic)` ticks the label every second *independently* of the engine's own 0.2s timer, so the menu bar stays current even when the main window is closed.

`monospacedDigit()` keeps the time from jittering horizontally as digits change width — the same trick used everywhere a countdown appears.

## The panel: full controls without the main window

Because the entry point set `.menuBarExtraStyle(.window)`, clicking the label opens a small floating **panel** (a `.window`), not a stack of system menu items. That gives us room for real controls. `MenuBarContent` is the panel:

```swift
// apple/macOS/MenuBarContent.swift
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
```

A few things worth pointing out:

- **`@Bindable var store = store`** — `MenuBarContent` needs two-way bindings (`$store.mode`) to drive the segmented `Picker`. `@Bindable` re-wraps the environment store so `$store.mode` produces a `Binding`. This is the `@Observable`-era equivalent of `@ObservedObject`'s `$`. (More on `@Bindable` in `docs/08-ui-views.md`.)
- **It reuses the same components as the main app.** `TimerControls`, `CycleDots`, the `Picker(.segmented)` mode switcher — these are the exact building blocks `RootView` uses. The panel is not a second implementation of the timer UI; it's a compact re-arrangement of the same parts, reading the same store. Change `TimerControls` once and both surfaces update.
- **`NSApp.activate` / `makeKeyAndOrderFront`** — this is the one spot we drop down to AppKit. There's no pure-SwiftUI verb for "bring my hidden window back," so we ask the shared application object directly. `NSApp.terminate(nil)` quits. These are fine, surgical uses of the older API inside an otherwise-SwiftUI app.

## Why it keeps working with the window closed

Here is the payoff, and it's a direct consequence of the architecture. Both scenes were handed the *same* `AppStore` instance via `.environment(store)`. The `AppStore` owns the `TimerEngine`, and that engine keeps running regardless of which windows are open — closing the main `WindowGroup` window does not deallocate the store, because the store is owned by the `App` value (`@State private var store`), not by any window.

So when you close the main window:

- The `AppStore` and its `TimerEngine` live on.
- `MenuBarExtra` is still a scene; its label keeps ticking via `TimelineView(.periodic)`.
- Clicking the label opens `MenuBarContent`, which reads and mutates that same live store — start, pause, reset, skip, switch modes, all without ever reopening the window.

That's the whole point of a menu-bar timer, and it falls out naturally from "one shared store, two scenes." If each scene built its own state, the menu bar would show a frozen or empty timer the instant the window closed.

## Tinker

1. **Slow the label's heartbeat.** Change `.periodic(from: .now, by: 1)` to `by: 5` in `MenuBarLabel`. Start a countdown and watch the menu-bar time visibly lag the panel's time, which still updates smoothly. This makes concrete that the label has its *own* clock, separate from the engine and from the panel.

2. **Switch the panel into a real menu.** Change `.menuBarExtraStyle(.window)` to `.menuBarExtraStyle(.menu)` in `ProductivityTimerApp.swift`. Now clicking the label drops a classic system menu — but your `Picker(.segmented)`, `TimerRing`-style layout, and `CycleDots` won't render as you'd expect, because menu items aren't arbitrary views. Switch back to `.window` and you'll understand exactly what that style buys you.

3. **Prove the shared-store claim.** Start a timer, close the main window (red traffic-light button — don't Quit), and confirm the menu-bar countdown keeps running. Then click the label and hit "Open Window" to bring `RootView` back; it should show the *same* live time, not a reset. If you instead gave `MenuBarExtra` its own `AppStore()`, this would break — try that as a thought experiment, or actually do it and watch the two desync.

4. **Add a menu-bar-only action.** Add a `Button("Skip Break")` to `MenuBarContent` that calls `engine.skip` only when `engine.phase != .work`. You'll reuse the store you already have in scope — no new wiring — which reinforces how cheap it is to add surface-specific controls once the shared store is in place.
