# Getting Started

This guide takes you from a fresh checkout to the app running on your iPhone and
Mac. It assumes you have **Xcode 16+** installed and an Apple ID.

> Reality check: this project was authored without a Mac in the loop, so the
> first build is a "wire it up" pass. The Swift is written to compile cleanly,
> but you'll set your signing Team and confirm the App Group — both require the
> Xcode UI. Nothing here is exotic; it's the standard setup for an app with a
> widget extension.

## 1. Generate the Xcode project

The `.xcodeproj` isn't checked in — it's generated from
[`../project.yml`](../project.yml) by **XcodeGen**. This keeps the repo clean and
the project description human-readable.

```bash
brew install xcodegen     # one-time
cd apple
xcodegen generate         # produces Tempo.xcodeproj
open Tempo.xcodeproj
```

Re-run `xcodegen generate` whenever you add/remove files or edit `project.yml`.
(If you'd rather not use XcodeGen, you can build the project once in Xcode and
commit the `.xcodeproj`, then maintain it by hand — but the YAML is much easier.)

## 2. Set your signing Team

Apple requires a Team to sign apps — even to run on the simulator for some
capabilities. For **each of the four targets** (TempoIOS, TempoMac,
TempoWidgetsIOS, TempoWidgetsMac):

1. Select the project in the navigator → pick the target → **Signing & Capabilities**.
2. Set **Team** to your Apple Developer team.
3. Leave **Automatically manage signing** on.

You can also set it once for all targets by putting your Team ID in
`project.yml` under `settings.base.DEVELOPMENT_TEAM` and re-generating.

## 3. Confirm the App Group

The app and its widgets talk through an **App Group** — a shared
`UserDefaults` container. The identifier is `group.app.tempo`, defined in three
places that must agree:

- `Shared/Core/AppGroup.swift` → `AppGroup.identifier`
- `Config/iOS.entitlements` and `Config/macOS.entitlements`
- The **App Groups** capability in Signing & Capabilities (Xcode adds a checkbox).

If you change the identifier (e.g. to include your reverse-domain), change it in
all of those. Mismatch = widgets show empty/stale data. See
[`06-widgets.md`](06-widgets.md).

> On macOS, App Groups require the app to be **sandboxed**, which is why
> `Config/macOS.entitlements` enables `com.apple.security.app-sandbox`. If you
> see a group-container error, prefix the group with your Team ID
> (`<TEAMID>.group.app.tempo`) or confirm the sandbox is on.

## 4. Run

- **iOS:** pick the **TempoIOS** scheme + a simulator or your iPhone → ⌘R.
- **macOS:** pick the **TempoMac** scheme → ⌘R. The app opens a window *and*
  a menu-bar timer item.

## 5. Try the native features

| Feature | How to see it |
|---|---|
| Screen stays awake | Start a timer on iPhone, leave it — the screen won't auto-lock. |
| Live Activity | Start a timer, lock the iPhone → it's on the lock screen + Dynamic Island. |
| Home/lock widgets | Long-press the home screen / edit lock screen → add a **Tempo** widget. |
| Menu bar (Mac) | The countdown shows top-right; click it for controls. |
| Notifications | Enable in Settings, start a short timer, background the app. |

## Bundle identifiers

Defaults (change to your own reverse-domain before shipping):

| Target | Bundle ID |
|---|---|
| iOS / macOS app | `app.tempo` |
| Widget extensions | `app.tempo.widgets` |
| App Group | `group.app.tempo` |

A widget extension's bundle id **must** be prefixed by its host app's id.

## Troubleshooting

- **"No such module 'ActivityKit'"** on macOS — expected; that code is wrapped in
  `#if canImport(ActivityKit) && os(iOS)`. Make sure you're building the Mac
  target, not accidentally linking iOS-only code.
- **Widget is blank** — the app must run at least once to publish a snapshot, and
  the App Group must match. See [`06-widgets.md`](06-widgets.md).
- **Signing errors on the extension** — its bundle id must start with the app's
  bundle id, and it needs the same App Group + Team.

Next: [`01-architecture.md`](01-architecture.md).
