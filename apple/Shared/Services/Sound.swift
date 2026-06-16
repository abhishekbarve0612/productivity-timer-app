import Foundation
#if canImport(AudioToolbox)
import AudioToolbox
#endif
#if canImport(AppKit)
import AppKit
#endif

/// Plays a short chime when a segment completes. Uses built-in system sounds so
/// there's no audio asset to bundle. Swap in an `AVAudioPlayer` with your own
/// file later if you want a custom chime (noted in `docs/04-notifications.md`).
@MainActor
enum Sound {
    static func chime() {
        #if os(iOS)
        AudioServicesPlaySystemSound(1013) // a gentle "Tweet" alert
        #elseif os(macOS)
        NSSound(named: "Glass")?.play()
        #endif
    }
}
