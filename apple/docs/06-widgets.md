# Widgets (Home Screen + Lock Screen)

A widget is a tiny, mostly-static view of your app that lives outside your app — on the Home Screen, in the Today view, or on the Lock Screen. Coming from the web, the closest mental model is a *server-rendered snapshot*: the system decides when to render your view, hands you some data, and you return a frozen picture. You do **not** get a long-lived render loop like a React component on a page you control.

That single constraint drives almost every design decision in this folder. The relevant files:

- `apple/Widgets/TempoWidgetBundle.swift` — the extension's entry point.
- `apple/Widgets/TimerWidget.swift` — the timeline provider and all the views.
- `apple/Shared/Core/TimerSnapshot.swift` — the data the widget reads.
- `apple/Shared/Store/Persisted.swift` + `apple/Shared/Core/AppGroup.swift` — the channel the data travels through.

## The big picture: two processes, one shared file

Here is the thing that trips up everyone: **your widget runs in a different process from your app.** When iOS draws your Home Screen, it launches a small *widget extension* — a separate executable that knows nothing about your app's memory. Your `AppStore`, your `TimerEngine`, the `@Observable` objects driving the main UI — none of that exists in the widget process.

So how does the widget know what your timer is doing? It can't read your app's RAM. It reads a *file* that both processes can see. That shared sandbox is an **App Group**.

```swift
// apple/Shared/Core/AppGroup.swift
enum AppGroup {
    static let identifier = "group.app.tempo"

    static var defaults: UserDefaults {
        UserDefaults(suiteName: identifier) ?? .standard
    }
    ...
}
```

`UserDefaults(suiteName:)` is the native equivalent of `localStorage`, except this particular suite is mounted into the App Group container, so the app target *and* the widget target both read and write the same backing store. Think of it as a single key/value file that two separate programs have open at once.

> The `#1` reason a widget shows stale or empty data is a mismatched App Group identifier. Both targets must declare the *same* `group.…` string in their entitlements, and it must match `AppGroup.identifier`. The comment in `AppGroup.swift` calls this out explicitly.

The data itself is JSON, written by the tiny `Persisted` helper:

```swift
// apple/Shared/Store/Persisted.swift
static func save<T: Encodable>(_ value: T, key: String) {
    guard let data = try? JSONEncoder().encode(value) else { return }
    AppGroup.defaults.set(data, forKey: key)
}

static func load<T: Decodable>(_ type: T.Type, key: String, default fallback: T) -> T { ... }
```

If you know `JSON.stringify` / `JSON.parse`, you already understand this. `Encodable`/`Decodable` are Swift's compiler-generated serialization protocols — declaring a type `Codable` is roughly like a type that's automatically safe to `JSON.stringify`.

## What gets shared: `TimerSnapshot`

The app does not share its whole state machine. It shares one immutable value object:

```swift
// apple/Shared/Core/TimerSnapshot.swift
struct TimerSnapshot: Codable, Equatable, Sendable {
    var mode: TimerMode
    var phase: PomodoroPhase?
    var isRunning: Bool
    var label: String
    var deadline: Date?      // when this segment hits zero
    var remainingSec: Int
    var targetSec: Int
    var elapsedSec: Int
    var cycleCount: Int
    var sessionsBeforeLongBreak: Int
    ...
}
```

This is a deliberate "DTO at the process boundary." The widget never touches the live engine; it renders from a `TimerSnapshot`. The menu-bar extra and the Live Activity read the same value. One value, many readers.

### The key trick: publish a *deadline*, not a *number*

Here's the cleverest idea in the whole widget story, and it's worth slowing down for. A naive widget would publish "147 seconds left." But the widget can't run a `setInterval` to tick that down — there's no live render loop. By the time the user looks at it, "147" is a lie.

So instead of a frozen number, the snapshot publishes a **`deadline: Date?`** — the wall-clock instant the segment will reach zero. SwiftUI then has special initializers that count down to a `Date` *all on their own*:

```swift
// apple/Widgets/TimerWidget.swift — WidgetTime
if snapshot.isRunning, snapshot.mode != .stopwatch, let deadline = snapshot.deadline {
    Text(timerInterval: Date()...deadline, countsDown: true)
} else {
    Text(Formatting.time(snapshot.displaySeconds))
}
```

`Text(timerInterval:countsDown:)` renders a live `MM:SS` that decrements itself with no code from you and **no extra timeline refreshes**. The OS owns the ticking. You hand it a deadline once and walk away.

The snapshot even derives "seconds to show right now" from the deadline so a freshly-read snapshot is never stale:

```swift
// TimerSnapshot.displaySeconds
if isRunning, let deadline {
    return max(0, Int(deadline.timeIntervalSinceNow.rounded(.up)))
}
return remainingSec
```

## The TimelineProvider: placeholder / getSnapshot / getTimeline

WidgetKit asks your provider for content through three callbacks. In `TimerProvider`:

```swift
// apple/Widgets/TimerWidget.swift
struct TimerProvider: TimelineProvider {
    private func read() -> TimerSnapshot {
        Persisted.load(TimerSnapshot.self, key: AppGroup.Key.snapshot, default: .idle)
    }

    func placeholder(in context: Context) -> TimerEntry {
        TimerEntry(date: .now, snapshot: .idle)        // skeleton UI
    }

    func getSnapshot(in context: Context, completion: @escaping (TimerEntry) -> Void) {
        completion(TimerEntry(date: .now, snapshot: read()))   // one-off preview
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TimerEntry>) -> Void) {
        let snapshot = read()
        let next = snapshot.deadline ?? Date().addingTimeInterval(15 * 60)
        let timeline = Timeline(entries: [TimerEntry(date: .now, snapshot: snapshot)],
                                policy: .after(next))
        completion(timeline)
    }
}
```

What each one is for:

- **`placeholder`** — the redacted/skeleton render the system shows in the widget gallery and during loading. Always synchronous, always cheap. Here: just `.idle`.
- **`getSnapshot`** — a single representative entry for previews (the gallery, transitions). Note the unfortunate name collision: this WidgetKit method is *not* about our `TimerSnapshot` type. It returns one `TimerEntry`.
- **`getTimeline`** — the real one. You return a `Timeline`: an array of dated entries plus a *refresh policy* telling the OS when to come ask again.

### The refresh budget, and why we return exactly one entry

The OS does not let you refresh whenever you want. Widgets get a *budget* — roughly a few dozen refreshes per day per widget. Burn it and your widget goes stale until the budget resets. A timer that wanted to push a fresh "seconds remaining" entry every second would blow the budget in under a minute.

This is exactly why the deadline trick matters so much. Because `Text(timerInterval:)` animates itself, we hand WidgetKit **a single entry** and a modest refresh policy:

```swift
let next = snapshot.deadline ?? Date().addingTimeInterval(15 * 60)
Timeline(entries: [TimerEntry(...)], policy: .after(next))
```

The plan: render once now; the visible seconds tick down on their own; ask the OS to refresh again only at the deadline (so the widget can flip back to its idle state) or, if nothing's running, in 15 minutes as a gentle catch-up. One entry, near-zero budget cost, a live-looking countdown. That's the payoff.

### Pushing fresh data the *other* way

The timeline policy is the widget asking "when should I wake up?" The app can also proactively shove a fresh render when state changes — for example the moment the user hits start/pause. From the store:

```swift
// apple/Shared/Store/AppStore.swift
private func reloadWidgets() {
    #if canImport(WidgetKit)
    WidgetCenter.shared.reloadAllTimelines()
    #endif
}
```

`WidgetCenter.shared.reloadAllTimelines()` tells the OS "the data behind my widgets changed, please call `getTimeline` again." The app writes the new `TimerSnapshot` via `Persisted.save`, then nudges the widget to re-read it. The `#if canImport(WidgetKit)` guard keeps the shared store compiling on platforms/targets without WidgetKit.

## One view, every widget family

A single widget binary supports many shapes and sizes — "families." `TimerWidgetView` reads the current family from the environment and switches:

```swift
// apple/Widgets/TimerWidget.swift
struct TimerWidgetView: View {
    @Environment(\.widgetFamily) private var family
    ...
    var body: some View {
        switch family {
        #if os(iOS)
        case .accessoryCircular:     // Lock Screen ring
        case .accessoryRectangular:  // Lock Screen multi-line
        case .accessoryInline:       // next to the clock
        #endif
        case .systemSmall:  small
        default:            medium
        }
    }
}
```

`@Environment(\.widgetFamily)` is a *dependency injected by the system* — the same `@Environment` mechanism the regular app views use (see `docs/08-ui-views.md`), here reading a value WidgetKit sets for you.

The families fall into two groups:

- **System widgets** — `systemSmall`, `systemMedium` (and larger). Home Screen / Today view. The `small` and `medium` private vars build these. `medium` even hand-draws a progress ring with `Circle().trim(...)`, the same primitive `TimerRing` uses in the main app.
- **Accessory widgets** — `accessoryCircular`, `accessoryRectangular`, `accessoryInline`. These live on the **Lock Screen** (and on watchOS). They're iOS-only here, hence the `#if os(iOS)`. The circular one uses `ProgressView(timerInterval:)` and `Gauge` — the same self-updating idea as `Text(timerInterval:)`, but for a ring.

The supported set is declared once on the widget:

```swift
private var supportedFamilies: [WidgetFamily] {
    #if os(iOS)
    [.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline]
    #else
    [.systemSmall, .systemMedium]   // macOS: no Lock Screen accessories
    #endif
}
```

## containerBackground

On iOS 17 / macOS 14 the system wants to own your widget's background (for the various tint and rendering modes, Standby, etc.). You opt in with `.containerBackground(_:for:)`:

```swift
// apple/Widgets/TimerWidget.swift
StaticConfiguration(kind: "TempoTimerWidget", provider: TimerProvider()) { entry in
    if #available(iOS 17.0, macOS 14.0, *) {
        TimerWidgetView(entry: entry)
            .containerBackground(.fill.tertiary, for: .widget)
    } else {
        TimerWidgetView(entry: entry).padding()
    }
}
```

`StaticConfiguration` means "no user-configurable parameters" (the alternative, `AppIntentConfiguration`, would let the user edit the widget via long-press). The `#available(...)` check is Swift's compile-and-run OS-version gate — like feature-detecting a browser API, but enforced by the compiler.

## The bundle, and how macOS reuses everything

The extension's `@main` entry point is a `WidgetBundle` — just a list of every widget and Live Activity the extension ships:

```swift
// apple/Widgets/TempoWidgetBundle.swift
@main
struct TempoWidgetBundle: WidgetBundle {
    var body: some Widget {
        TimerWidget()
        #if canImport(ActivityKit) && os(iOS)
        TimerLiveActivity()   // iOS-only
        #endif
    }
}
```

**macOS reuses the exact same `TimerWidget.swift`.** macOS gained WidgetKit widgets (in Notification Center / on the desktop), so the same provider, the same `TimerSnapshot`, the same `Persisted`/`AppGroup` channel, and the same `systemSmall`/`systemMedium` views all compile and run on the Mac. The only macOS difference is *fewer* families (no Lock Screen, so no accessory cases) and the Live Activity dropping out via `#if os(iOS)`. Write once, target both — the `#if` directives carve out the platform-specific edges.

## Tinker

1. **Watch the budget myth break.** In `getTimeline`, temporarily return many short entries (`policy: .after(Date().addingTimeInterval(60))` plus a loop building entries every 5s) and add the same widget twice. Within an hour you'll likely see one instance freeze while the other updates — that's the refresh budget biting. Then revert to the single-entry deadline approach and confirm the countdown still looks live. This makes the whole "publish a deadline" design click.

2. **Break the App Group on purpose.** Change `AppGroup.identifier` to `"group.app.tempo.WRONG"` in only one mental "target" (or imagine it) — really, just change the string and re-run. The widget will fall back to `.idle` because `Persisted.load` can't find the key in the (now different) suite. Restore it and watch real data return. This is the single most common widget bug, so feel it once deliberately.

3. **Add a new family.** Add `.systemLarge` to `supportedFamilies` and give it a dedicated `large` view (e.g. the medium layout plus the full checklist count). The `switch family` already routes everything non-small to `medium` via `default`, so add an explicit `case .systemLarge:` before it.

4. **Swap the self-updating views for static ones.** In `WidgetTime`, replace `Text(timerInterval:)` with `Text(Formatting.time(snapshot.displaySeconds))` unconditionally. Lock your phone, wait 30 seconds, glance at the Lock Screen widget — it'll be wrong until the next timeline refresh. Restore the interval version to see the OS do the ticking for free.
