import SwiftUI

/// iOS app entry point.
///
/// `@main` marks the program's start. We create one `AppStore` and inject it
/// into the environment so every view (and the Focus cover, sheets, etc.) reads
/// the same instance. `@State` here keeps that single store alive for the whole
/// app lifetime. See `docs/01-architecture.md`.
@main
struct ProductivityTimerApp: App {
    @State private var store = AppStore()

    init() {
        // Register notification categories/delegate once at launch.
        NotificationManager.shared.configure()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
        }
    }
}
