import WidgetKit
import SwiftUI

/// The widget extension's entry point. A `WidgetBundle` lists every widget and
/// Live Activity the extension provides. The Live Activity is iOS-only, so it's
/// guarded with `#if os(iOS)`. See `docs/06-widgets.md`.
@main
struct TempoWidgetBundle: WidgetBundle {
    var body: some Widget {
        TimerWidget()
        #if canImport(ActivityKit) && os(iOS)
        TimerLiveActivity()
        #endif
    }
}
