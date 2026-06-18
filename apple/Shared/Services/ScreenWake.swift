import Foundation
#if canImport(UIKit)
import UIKit
#endif
#if canImport(IOKit)
import IOKit.pwr_mgt
#endif

/// Keeps the display awake while a timer is running — the fix for the
/// "screen turns off mid-session" pain point.
///
/// The two platforms expose completely different APIs, so this type hides the
/// difference behind a single `setActive(_:)` call:
/// - **iOS**: flip `UIApplication.shared.isIdleTimerDisabled`. While `true`,
///   the system won't auto-lock the screen.
/// - **macOS**: create an IOKit power assertion that prevents *display* sleep.
///   You must release the assertion or the display stays awake forever, so we
///   carefully track the single assertion id.
///
/// See `docs/03-screen-wake.md`.
@MainActor
final class ScreenWake {
    static let shared = ScreenWake()
    private init() {}

    private var isActive = false

    #if canImport(IOKit)
    private var assertionID: IOPMAssertionID = 0
    #endif

    /// Turn the keep-awake behaviour on or off. Idempotent.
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
