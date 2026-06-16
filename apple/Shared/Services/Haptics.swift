import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// Thin wrapper over haptic feedback. No-ops on macOS (no Taptic Engine in the
/// API surface we use), so callers never need `#if` checks.
///
/// See `docs/04-notifications.md` for where these fire.
@MainActor
enum Haptics {
    enum Kind { case success, warning, light }

    static func play(_ kind: Kind) {
        #if canImport(UIKit) && !os(watchOS) && !os(tvOS)
        switch kind {
        case .success:
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        case .warning:
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
        case .light:
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
        #endif
    }
}
