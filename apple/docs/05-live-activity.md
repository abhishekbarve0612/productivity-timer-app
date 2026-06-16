# Live Activity (Lock Screen + Dynamic Island)

A **Live Activity** is that persistent, glanceable card iOS shows on your lock
screen — and, on newer iPhones, the live pill around the front camera known as
the **Dynamic Island**. For a timer app it's the killer feature: your countdown
stays visible without unlocking the phone or opening the app. There's no web
equivalent; the closest analogy is a service worker keeping a notification
alive, but far more capable and fully interactive.

This doc covers how the timer's Live Activity is built. The relevant files:

- `Shared/Core/TimerActivityAttributes.swift` — the data model
- `Shared/Services/LiveActivityController.swift` — start/update/end from the app
- `Widgets/TimerLiveActivity.swift` — the SwiftUI that renders it
- `Shared/Store/AppStore.swift` — drives the lifecycle on timer transitions

The framework powering all of this is **ActivityKit**.

---

## The static / dynamic split

Every Live Activity is described by an `ActivityAttributes` type, and the
framework forces you to split your data into two buckets. See
`TimerActivityAttributes.swift`:

```swift
struct TimerActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var headline: String   // "Focus", "Short Break", …
        var label: String      // optional session label
        var deadline: Date     // when the running segment hits zero
        var isRunning: Bool     // false = paused, freeze the display
        var progress: Double   // 0…1 for the ring
    }

    var modeRawValue: String   // STATIC: which mode started it
}
```

- The **outer struct** holds *static* fields — values fixed for the entire life
  of the activity. Here that's just `modeRawValue` (the timer mode the activity
  was started in). You set these once at start and never touch them again.
- The nested **`ContentState`** holds the *dynamic* fields — everything that
  changes over time. You push new `ContentState` values to update the live UI.

Think of `ContentState` as props you can re-render with, and the attributes as
constructor args you pass once. `ContentState` must be `Codable` (so the system
can serialize and ship it to the widget process) and `Hashable` (so SwiftUI can
diff it).

---

## Why this type lives in `Shared/`

Notice `TimerActivityAttributes.swift` is under `Shared/`, not in the app or the
widget folder. That's deliberate and required. **Two separate targets** touch
this type:

- The **app** (`LiveActivityController`) *creates and updates* the activity.
- The **widget extension** (`TimerLiveActivity`) *renders* it.

These compile into different binaries that run in different processes. For both
to agree on the data shape, the struct must be compiled into *both* targets —
so it lives in `Shared`, which `project.yml` lists as a source for the app and
the widget. (Coming from web, imagine the same TypeScript interface imported by
both your main bundle and a worker bundle — except here it's literally compiled
into each.)

The whole file is wrapped in `#if canImport(ActivityKit)` because macOS has no
ActivityKit. On Mac, the type simply doesn't exist, and nothing references it.

---

## The self-updating `Text(timerInterval:)` trick

The naive way to keep a countdown on screen is to push a fresh state to the
activity every second. That would be slow, battery-hungry, and the OS heavily
rate-limits activity updates anyway — you'd get throttled.

Instead we store a **`deadline: Date`** in `ContentState` and let SwiftUI do the
counting. In `TimerLiveActivity.swift`:

```swift
if context.state.isRunning {
    Text(timerInterval: Date()...context.state.deadline, countsDown: true)
} else {
    Text(Formatting.time(max(0, Int(context.state.deadline.timeIntervalSinceNow))))
}
```

`Text(timerInterval:countsDown:)` is a special SwiftUI text that **animates its
own countdown** entirely within the widget process, off a single date. We hand
it the deadline once; it ticks down on screen with no further pushes from us.
This is the heart of why the Live Activity is cheap to run: we only push when
something *structural* changes (phase flips, pause/resume), not every second.

When the timer is paused (`isRunning == false`) we render a frozen, formatted
string instead — a live counter that keeps ticking while "paused" would be a
lie.

---

## Lifecycle: start / update / end

`LiveActivityController` is the app-side driver. All its real code sits behind
`#if canImport(ActivityKit) && os(iOS)`, with `#else` no-op shims so call sites
stay platform-agnostic (the same "push the `#if` into the service" pattern used
across this codebase).

### Start

```swift
func start(snapshot: TimerSnapshot) {
    guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
    guard let deadline = snapshot.deadline, snapshot.mode != .stopwatch else { return }
    end() // only one activity at a time

    let attributes = TimerActivityAttributes(modeRawValue: snapshot.mode.rawValue)
    let state = TimerActivityAttributes.ContentState(/* headline, label, deadline, … */)
    activity = try Activity.request(
        attributes: attributes,
        content: .init(state: state, staleDate: deadline.addingTimeInterval(60)),
        pushType: nil
    )
}
```

We first check `areActivitiesEnabled` (the user can disable Live Activities per
app in Settings) and bail for stopwatch mode (no deadline to count toward).
`Activity.request(...)` launches the activity. `pushType: nil` means *we* update
it locally from the app — we're not using remote push notifications to drive it.
The `staleDate` (deadline + 60s) tells the system when the content should be
considered out of date and visually de-emphasized.

### Update

```swift
func update(snapshot: TimerSnapshot) {
    guard let activity, let deadline = snapshot.deadline else { return }
    let state = TimerActivityAttributes.ContentState(/* new values */)
    Task { await activity.update(.init(state: state, staleDate: deadline.addingTimeInterval(60))) }
}
```

We build a fresh `ContentState` and `await activity.update(...)`. Thanks to the
self-counting text, we call this rarely — only on real transitions.

### End

```swift
func end() {
    guard let activity else { return }
    let finished = activity
    self.activity = nil
    Task { await finished.end(nil, dismissalPolicy: .immediate) }
}
```

`.immediate` removes the card right away (versus letting it linger). We null out
our reference *before* the async end so a quick start-after-stop can't collide.

### Who calls these?

`AppStore.handleTransition(_:)` is the conductor. It decides start-vs-update via
the `wasRunningCountdown` flag and ends the activity when the countdown stops:

```swift
let runningCountdown = snapshot.isRunning && snapshot.mode != .stopwatch
if runningCountdown {
    if wasRunningCountdown {
        LiveActivityController.shared.update(snapshot: snapshot)
    } else {
        LiveActivityController.shared.start(snapshot: snapshot)
    }
    // … also schedules the completion notification …
} else {
    LiveActivityController.shared.end()
}
wasRunningCountdown = runningCountdown
```

So the very first transition into a running countdown *starts* the activity;
subsequent transitions *update* it; stopping *ends* it. The same flag keeps the
Live Activity and the scheduled notification (see `docs/04-alerts.md`) in sync.

---

## The Dynamic Island regions

`TimerLiveActivity.swift` returns one `ActivityConfiguration` with **two**
renderings: the lock-screen banner, and a `DynamicIsland` block. The Island has
three presentations the OS picks between depending on context:

- **Expanded** (long-press / when actively presenting) — built from
  `DynamicIslandExpandedRegion(.leading / .trailing / .bottom)`. We put the
  phase label + timer icon leading, the live countdown trailing, and the
  optional session label plus a `ProgressView` along the bottom.
- **Compact** — the small split pill when something else also wants the Island.
  `compactLeading` shows the timer glyph; `compactTrailing` shows the countdown.
- **Minimal** — a single tiny glyph when multiple activities share the Island.
  We show just `Image(systemName: "timer")`.

```swift
} compactLeading: {
    Image(systemName: "timer").foregroundStyle(.orange)
} compactTrailing: {
    timeText(context).monospacedDigit().frame(maxWidth: 56)
} minimal: {
    Image(systemName: "timer").foregroundStyle(.orange)
}
```

You must supply all three — the OS chooses which to show; you don't. The
`timeText(context)` helper is shared across regions and contains the
running-vs-paused branch from earlier.

The lock-screen view (`LockScreenLiveActivityView`) is a richer layout: a
progress ring drawn with `Circle().trim(from:to:)` plus the big countdown and
labels. Note `trim` uses `context.state.progress` — that's the snapshot value we
*do* push on updates, since a ring can't self-animate from a deadline the way
text can.

---

## Turning the capability on: `NSSupportsLiveActivities`

iOS won't let an app use Live Activities unless its `Info.plist` declares
`NSSupportsLiveActivities = YES`. This project generates its Info.plist via
XcodeGen, so rather than hand-editing a plist we set it in `project.yml` on the
iOS app target:

```yaml
TempoIOS:
  type: application
  platform: iOS
  settings:
    base:
      INFOPLIST_KEY_NSSupportsLiveActivities: YES
```

The `INFOPLIST_KEY_` prefix is Xcode's convention: a build setting with that
prefix is injected straight into the generated Info.plist (here as the
`NSSupportsLiveActivities` key). So the project config *is* the source of truth;
re-running XcodeGen writes the plist for you.

---

## Platform & device notes

- **iOS only.** Live Activities don't exist on macOS — that's why the model,
  controller, and widget are all gated behind `os(iOS)` / `canImport(ActivityKit)`.
- **The Dynamic Island needs the right hardware** (iPhone 14 Pro and later) to
  *see* the Island presentations, but the lock-screen banner works on any
  supported iPhone.
- **You must validate on a real device or a recent simulator.** SwiftUI previews
  can't render a live, running activity, and behavior like throttling and the
  self-counting text only really shows up in a running app.

---

## Tinker

1. **Add a field to `ContentState`.** Add `var sessionNumber: Int` to the
   `ContentState` in `TimerActivityAttributes.swift`, populate it in
   `LiveActivityController.start`/`update`, and render it in the expanded Island.
   Notice the compiler makes you update *both* the app and widget sides — that's
   the shared-type contract working.

2. **Prove the self-counting text is free.** Temporarily set the `deadline` you
   pass in `start` a few minutes further out and watch the lock-screen number
   keep counting down without any `update` calls. Then comment out the
   `update(...)` branch in `AppStore.handleTransition` and confirm the countdown
   still ticks.

3. **Restyle the Island.** Change `.foregroundStyle(.orange)` and the
   `ProgressView` tint, or swap `systemImage: "timer"` for another SF Symbol
   (e.g. `"hourglass"`). Long-press the Island to see the expanded layout.

4. **Test the disabled path.** Toggle Live Activities off for the app in
   Settings, start a timer, and confirm `start` bails cleanly at the
   `areActivitiesEnabled` guard while notifications and the rest still work.
