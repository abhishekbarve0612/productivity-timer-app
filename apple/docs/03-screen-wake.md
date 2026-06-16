# Keeping the Screen Awake

The source for this doc is `apple/Shared/Services/ScreenWake.swift` — it's only
about 50 lines, but it's a great little case study in how "native" means dealing
with two genuinely different operating systems behind one tidy API.

## The pain point

A productivity timer that turns its own screen off mid-session is useless. You
glance up, the display has auto-locked, and now you don't know if you have 3
minutes left or 30 seconds. On the web you never had to think about this — the
browser kept the page visible (or you used the Screen Wake Lock API as a
one-liner). On Apple platforms you have to *explicitly tell the OS* "don't sleep
the display while I'm running," and the way you say that is completely different
on iPhone versus Mac.

## One method, two operating systems

`ScreenWake` is a singleton (`ScreenWake.shared`) that hides the platform split
behind a single call: `setActive(_:)`. Callers never need to know which OS
they're on.

```swift
@MainActor
final class ScreenWake {
    static let shared = ScreenWake()
    private init() {}

    private var isActive = false

    #if canImport(IOKit)
    private var assertionID: IOPMAssertionID = 0
    #endif

    func setActive(_ active: Bool) {
        guard active != isActive else { return }
        isActive = active

        #if canImport(UIKit) && !os(watchOS)
        UIApplication.shared.isIdleTimerDisabled = active
        #elseif canImport(IOKit)
        if active {
            IOPMAssertionCreateWithName(
                kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
                IOPMAssertionLevel(kIOPMAssertionLevelOn),
                "Tempo timer running" as CFString,
                &assertionID
            )
        } else {
            IOPMAssertionRelease(assertionID)
            assertionID = 0
        }
        #endif
    }
}
```

### `#if canImport(...)` — compile-time branching

Those `#if` lines are Swift's **conditional compilation**, the rough equivalent
of `process.env`-style platform checks, except they happen at *compile time*. On
iOS, `UIKit` can be imported, so only the `isIdleTimerDisabled` branch is
compiled into the binary; the IOKit code doesn't even exist there. On macOS it's
the reverse. This is why the `assertionID` property is itself wrapped in
`#if canImport(IOKit)` — iOS has no use for it, so it isn't compiled at all.

### iOS: flip one boolean

```swift
UIApplication.shared.isIdleTimerDisabled = active
```

UIKit gives you a single global switch. While `isIdleTimerDisabled` is `true`,
the system won't auto-lock. Set it back to `false` and normal behavior resumes.
Stateless and simple — UIKit tracks it for you.

### macOS: an IOKit power assertion (and why you MUST release it)

macOS has no such global flag. Instead you create a **power assertion** — you're
literally asserting to the kernel's power-management system "please don't let the
display idle-sleep." `IOPMAssertionCreateWithName` returns an
`IOPMAssertionID` through that `&assertionID` pointer (the `&` passes the
variable's address so the function can write into it — closest mental model: an
out-parameter).

The critical difference from iOS: **this assertion is not stateless.** It stays
in effect until you explicitly call `IOPMAssertionRelease(assertionID)`. If you
forget, the user's Mac display stays awake *forever*, even after your timer
stops — a real battery-and-trust bug. That's why the type carefully stores the
single `assertionID`, releases it in the `else` branch, and resets it to `0`. The
`guard active != isActive` at the top makes the whole thing idempotent so you
never double-create or double-release.

## Who flips the switch: `AppStore.handleTransition`

`ScreenWake` is dumb on purpose — it doesn't know *when* to be active. That
decision lives in `AppStore.handleTransition` in
`apple/Shared/Store/AppStore.swift`, which the engine calls on every transition
(see `docs/02-timer-engine.md`). The relevant line is:

```swift
private func handleTransition(_ snapshot: TimerSnapshot) {
    // ...
    // Keep the screen awake only while actively running.
    ScreenWake.shared.setActive(settings.keepScreenAwake && snapshot.isRunning)
    // ...
}
```

Two conditions, ANDed together:

- `settings.keepScreenAwake` — the user's toggle (defined in
  `AppSettings.swift`, defaults to `true`, exposed in `SettingsView.swift` as
  "Keep screen awake while running").
- `snapshot.isRunning` — only while a timer is actually counting.

So the screen stays awake **only** when the user opted in *and* something is
running. Pause, reset, finish, or flip the setting off, and the next transition
calls `setActive(false)`, which releases the assertion / re-enables auto-lock.
Because `setActive` is idempotent, it's perfectly safe that `handleTransition`
calls it on *every* transition — repeated `true`s or `false`s are no-ops.

## How to test it

**iOS (Simulator or device):**
- Settings → Display & Brightness → Auto-Lock, set it to 30 seconds.
- Make sure "Keep screen awake while running" is on, start a timer, and leave the
  phone untouched. The screen should stay lit past 30 seconds.
- Pause the timer; within 30 seconds it should auto-lock again.
- Toggle the setting off mid-run and confirm it auto-locks on schedule.

**macOS:**
- The quickest check is the `pmset` tool. With a timer running, open Terminal and
  run `pmset -g assertions`. You should see an active
  `PreventUserIdleDisplaySleep` assertion named "Tempo timer running."
- Pause or stop the timer and run it again — the assertion should be gone. If it
  lingers, you've found a release bug.
- For a real-world check, set Settings → Lock Screen → "Turn display off…" to 1
  minute and confirm a running timer keeps the display on, then releases it when
  stopped.

## Tinker

1. **Rename the assertion** from `"Tempo timer running"` to something you'll
   recognize, run on macOS, and spot it in `pmset -g assertions`.
2. **Prove the release matters.** Temporarily comment out the
   `IOPMAssertionRelease(assertionID)` line, run a timer, stop it, and watch the
   assertion *stick* in `pmset -g assertions`. Then restore the line.
3. **Add a debug log.** Put `print("ScreenWake ->", active)` at the top of
   `setActive` and watch the console as you start/pause/stop — you'll see exactly
   how `handleTransition` drives it.
4. **Change the condition.** In `handleTransition`, try
   `ScreenWake.shared.setActive(snapshot.isRunning)` (dropping the user toggle)
   to feel why honoring `settings.keepScreenAwake` matters — then put it back.
