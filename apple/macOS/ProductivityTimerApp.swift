import SwiftUI

/// macOS app entry point.
///
/// Two scenes:
/// 1. `WindowGroup` — the normal app window (same `RootView` as iOS).
/// 2. `MenuBarExtra` — the always-visible menu-bar item showing a live
///    countdown, with a click-to-open control panel. This is the fix for
///    "the timer disappears when I switch apps" on the Mac.
///
/// `MenuBarExtra` (macOS 13+) replaces the old `NSStatusItem` dance entirely —
/// it's pure SwiftUI. See `docs/08-menu-bar-macos.md`.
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
