# Alerts: Notifications, Sound & Haptics

When a focus segment ends, the app needs to get your attention — even if the
screen is off, the app is backgrounded, or you switched to something else. On
the web you might reach for `new Notification(...)` plus a `setTimeout`, and
quietly accept that it stops being reliable the moment the tab is suspended.
Native gives us a sturdier toolkit. This doc walks through the three pieces:
**local notifications**, **sound**, and **haptics** — and the one trick that
makes the whole thing trustworthy.

The relevant files:

- `Shared/Services/NotificationManager.swift`
- `Shared/Services/Sound.swift`
- `Shared/Services/Haptics.swift`
- `Shared/Store/AppStore.swift` (the orchestration)

---

## The key idea: schedule for the deadline, don't fire on tick

Here's the mental shift coming from web. The naive approach is: run a timer,
and when it hits zero, *then* call "show a notification." That works while your
code is alive and running. But iOS aggressively suspends backgrounded apps —
your per-second tick will stop firing, and your "fire now" notification never
happens. This is exactly the "notifications are unreliable" pain point you felt
on the web.

The fix is to hand the deadline to the operating system *up front*, the moment
the timer starts running, and let the OS deliver the alert at that future
instant — whether or not the app is still awake. Look at
`NotificationManager.scheduleCompletion(at:title:body:withSound:)`:

```swift
let interval = deadline.timeIntervalSinceNow
guard interval > 0 else { return }

let content = UNMutableNotificationContent()
content.title = title
content.body = body
content.sound = withSound ? .default : nil
content.categoryIdentifier = Action.category
content.interruptionLevel = .timeSensitive

let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
center.add(UNNotificationRequest(identifier: pendingID, content: content, trigger: trigger))
```

We compute how many seconds until the deadline and build a
`UNTimeIntervalNotificationTrigger`. The OS owns the countdown from here. Think
of it as `setTimeout`, except it lives in the system, not your process, so
suspending the app can't kill it.

Because the notification is scheduled ahead of time, *state changes* are what
we react to — not ticks. In `AppStore.handleTransition(_:)`, whenever the timer
starts or its deadline changes we (re)schedule, and whenever it stops or pauses
we cancel:

```swift
let runningCountdown = snapshot.isRunning && snapshot.mode != .stopwatch
if runningCountdown {
    // ... start/update Live Activity ...
    scheduleCompletionNotification(snapshot)
} else {
    LiveActivityController.shared.end()
    NotificationManager.shared.cancelScheduled()
}
```

We always use a single fixed identifier (`pendingID = "tempo.phase.complete"`),
and `scheduleCompletion` calls `removePendingNotificationRequests` for that id
first. So "reschedule" is really "cancel the old one, add the new one" — there
is never more than one pending completion alert. `cancelScheduled()` (called on
pause/reset) does the same removal. No stale alerts, no duplicates.

---

## Asking for permission

You can't post notifications until the user agrees. The request lives in
`requestAuthorization()`:

```swift
return try await UNUserNotificationCenter.current()
    .requestAuthorization(options: [.alert, .sound, .badge])
```

Note the `async`/`await` — Swift's concurrency reads much like an awaited
Promise in TypeScript. The system shows its one-time permission dialog and the
call resolves to `true`/`false`.

We don't nag the user at launch. Instead we ask exactly when they flip the
notifications toggle on, in `AppStore.didChangeSettings(_:)`:

```swift
if settings.notificationsEnabled && !old.notificationsEnabled {
    Task { await NotificationManager.shared.requestAuthorization() }
}
```

Requesting permission at the moment of intent (rather than a cold launch
prompt) gets you a much higher grant rate. `Task { ... }` is how you kick off
an async call from a synchronous function — like calling an `async` function
without `await` in JS, but explicit.

---

## Action buttons (Start Break / Skip / Stop)

A native notification can carry buttons. We register them once at launch in
`configure()`:

```swift
let startBreak = UNNotificationAction(identifier: Action.startBreak, title: "Start Break", options: [.foreground])
let skip = UNNotificationAction(identifier: Action.skipBreak, title: "Skip Break", options: [])
let stop = UNNotificationAction(identifier: Action.stop, title: "Stop", options: [.destructive])
let category = UNNotificationCategory(
    identifier: Action.category,
    actions: [startBreak, skip, stop],
    intentIdentifiers: [],
    options: []
)
center.setNotificationCategories([category])
```

A `UNNotificationCategory` is a named bundle of actions. Each scheduled
notification opts into a category via `content.categoryIdentifier =
Action.category`, and that's how the OS knows which buttons to draw under it.
The `options` tweak behavior:

- `.foreground` — tapping brings the app to the front (Start Break needs the
  app open).
- `.destructive` — renders Stop in red.
- `[]` — Skip handles its work in the background without opening the app.

### How a tap routes back to the app

When you tap a button, the system wakes our delegate method
`userNotificationCenter(_:didReceive:)`. We don't act on it there directly —
instead we rebroadcast it through `NotificationCenter`, the in-process
publish/subscribe bus (an event emitter; *not* the same thing as user-facing
notifications despite the unfortunate shared name):

```swift
NotificationCenter.default.post(
    name: .tempoNotificationAction,
    object: response.actionIdentifier
)
```

`AppStore` subscribes to that event in `observeNotificationActions()` and funnels
it into `handleNotificationAction(_:)`, which maps the identifier to an engine
call:

```swift
private func handleNotificationAction(_ action: String) {
    switch action {
    case NotificationManager.Action.startBreak: engine.start()
    case NotificationManager.Action.skipBreak: engine.skip()
    case NotificationManager.Action.stop: engine.reset()
    default: break // a plain tap just opens the app
    }
}
```

Why the indirection? It keeps `NotificationManager` dumb — it knows about
buttons and the OS, but nothing about timer logic. `AppStore` owns all the
behavior. This is the same decoupling you'd get by emitting an event instead of
importing your store into a low-level service.

---

## Time-sensitive interruption level

```swift
content.interruptionLevel = .timeSensitive
```

`.timeSensitive` lets the alert break through Focus modes and reach the user
promptly, without needing the heavyweight "critical alert" entitlement (which
is for alarms and medical apps and requires Apple's special approval). A
finished Pomodoro is genuinely time-sensitive — you want to know *now* — so
this is the right level. The default level would get silently held back during
a Focus session.

---

## Showing the alert while the app is open

By default iOS suppresses a notification banner if its own app is already in the
foreground (the assumption being you can already see whatever it's about). We
override that so the chime/banner still appears if you're staring at the timer:

```swift
func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification
) async -> UNNotificationPresentationOptions {
    [.banner, .sound]
}
```

Returning `[.banner, .sound]` says "yes, show it anyway." Drop `.sound` here if
you find the in-app chime redundant.

---

## Sound

`Shared/Services/Sound.swift` plays a short chime when a segment completes:

```swift
static func chime() {
    #if os(iOS)
    AudioServicesPlaySystemSound(1013) // a gentle "Tweet" alert
    #elseif os(macOS)
    NSSound(named: "Glass")?.play()
    #endif
}
```

We deliberately use built-in system sounds, so there's no audio file to bundle
or license. The `#if os(iOS)` / `#elseif os(macOS)` blocks are **compile-time**
branches (like `process.platform` checks, but resolved by the compiler so the
other platform's code isn't even built). The numeric `1013` is a system sound
ID.

This `chime()` is the *in-app* sound, fired from `AppStore.handleComplete(_:)`
when the timer finishes while you're watching:

```swift
if settings.soundEnabled { Sound.chime() }
if settings.hapticsEnabled { Haptics.play(.success) }
```

It's separate from `content.sound = .default` on the scheduled notification —
that one plays when the alert is *delivered by the OS* (app backgrounded). One
covers "app open," the other covers "app asleep."

### Adding a custom sound

To swap in your own chime, add an audio file (e.g. `chime.caf`) to the app
bundle and replace the `AudioServicesPlaySystemSound` call with an
`AVAudioPlayer` (or register the file as a `UNNotificationSound(named:)` for the
scheduled notification). The file's doc comment flags exactly this spot.

---

## Haptics

`Shared/Services/Haptics.swift` is a thin wrapper over the Taptic Engine:

```swift
static func play(_ kind: Kind) {
    #if canImport(UIKit) && !os(watchOS) && !os(tvOS)
    switch kind {
    case .success: UINotificationFeedbackGenerator().notificationOccurred(.success)
    case .warning: UINotificationFeedbackGenerator().notificationOccurred(.warning)
    case .light:   UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
    #endif
}
```

Two things worth noticing:

- The `#if canImport(UIKit)` guard means the whole body compiles to nothing on
  macOS. Callers never need their own platform checks — `Haptics.play(.success)`
  is safe to call everywhere and simply does nothing where there's no Taptic
  Engine. That's a recurring pattern in this codebase: push the `#if` into the
  service, keep call sites clean.
- We expose a small semantic `Kind` enum (`success`/`warning`/`light`) rather
  than leaking UIKit's generator types upward.

Phase completion plays `.success` from `handleComplete`, gated on
`settings.hapticsEnabled` (shown above).

---

## Tinker

1. **Watch scheduling survive backgrounding.** Start a 1-minute focus segment,
   then immediately background the app (swipe up). Wait it out — the completion
   notification should still arrive on time, with its Start Break / Skip / Stop
   buttons. This is the whole point of `UNTimeIntervalNotificationTrigger`.

2. **Trace an action button.** Add a `print(action)` at the top of
   `AppStore.handleNotificationAction(_:)`, tap each button from the delivered
   notification, and watch the Xcode console. Then change `Skip Break`'s
   `options` from `[]` to `[.foreground]` in `configure()` and observe that it
   now opens the app on tap.

3. **Change the chime.** Swap `AudioServicesPlaySystemSound(1013)` for another
   ID (e.g. `1005`, `1016`) in `Sound.chime()` and let a timer finish in the
   foreground. Bonus: bundle a `.caf` file and drive it with `AVAudioPlayer`.

4. **Feel the haptics.** On a real iPhone, change `Haptics.play(.success)` in
   `handleComplete` to `.warning`, then `.light`, and compare. (Haptics are
   silent on the simulator — you need hardware.)
