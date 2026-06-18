# Tempo — Native Apple App (iOS + macOS)

A SwiftUI port of the Tempo web focus timer, built to fix the things a web app
**can't** do on Apple platforms:

| Pain point (web app) | Native fix | Where |
|---|---|---|
| Screen turns off mid-session | Keep display awake while running | `Shared/Services/ScreenWake.swift` |
| Timer vanishes when you switch apps (iOS) | Live Activity on lock screen + Dynamic Island | `Widgets/TimerLiveActivity.swift` |
| Timer vanishes when you switch apps (Mac) | Live countdown in the menu bar | `macOS/MenuBarContent.swift` |
| Have to open the app to check time | Home-screen + lock-screen widgets | `Widgets/TimerWidget.swift` |
| Notifications unreliable, no haptics | Scheduled local notifications w/ actions + haptics | `Shared/Services/NotificationManager.swift` |

Everything from the web app carries over: Pomodoro / Timer / Stopwatch modes,
presets, the session checklist, history, and all settings.

## Quick start

```bash
brew install xcodegen          # one-time
cd apple
xcodegen generate             # creates Tempo.xcodeproj from project.yml
open Tempo.xcodeproj
```

Then in Xcode: select your **Team** under Signing for each target, pick the
**TempoIOS** or **TempoMac** scheme, and run. Full details, including how to add
the App Group capability, are in [`docs/00-getting-started.md`](docs/00-getting-started.md).

> **Heads up:** this code was written without a Mac/Xcode in the loop, so treat
> the first build as a "wire it up" pass — you may need to tweak signing and the
> App Group id. Every feature file has a matching doc explaining how it works and
> what to check on-device.

## Project layout

```
apple/
├── project.yml              XcodeGen spec (the source of truth for the project)
├── Config/                  entitlements + widget Info.plist
├── Shared/                  code used by every target
│   ├── Models/              plain data types (ported from lib/tempo/types.ts)
│   ├── Core/                TimerEngine, TimerSnapshot, App Group, Live Activity attrs
│   ├── Store/               AppStore (top-level state) + persistence
│   ├── Services/            screen wake, notifications, haptics, sound, Live Activity
│   ├── Helpers/             formatting + stats
│   ├── Theme/               colours + style helpers
│   └── Views/               all SwiftUI screens
├── iOS/                     iOS @main entry
├── macOS/                   macOS @main entry + menu bar
├── Widgets/                 widget extension (home, lock, Live Activity)
└── docs/                    one guide per feature — start with 00 and 01
```

## Documentation

Read these in order if SwiftUI is new to you:

1. [`00-getting-started.md`](docs/00-getting-started.md) — build, sign, run
2. [`01-architecture.md`](docs/01-architecture.md) — how the pieces fit
3. [`09-swiftui-primer.md`](docs/09-swiftui-primer.md) — the SwiftUI concepts used here

Then dip into any feature: [timer engine](docs/02-timer-engine.md) ·
[screen wake](docs/03-screen-wake.md) · [alerts](docs/04-alerts.md) ·
[Live Activity](docs/05-live-activity.md) · [widgets](docs/06-widgets.md) ·
[menu bar](docs/07-menu-bar-macos.md) · [views](docs/08-ui-views.md) ·
[roadmap / medium-priority features](docs/10-roadmap.md).
