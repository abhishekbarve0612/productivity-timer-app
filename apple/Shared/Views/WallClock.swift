import SwiftUI

/// Live wall clock in the top bar.
///
/// `TimelineView(.periodic)` re-renders on a schedule we choose without us
/// running our own timer — the idiomatic SwiftUI way to show "now".
struct WallClock: View {
    var showSeconds: Bool

    var body: some View {
        TimelineView(.periodic(from: .now, by: showSeconds ? 1 : 60)) { context in
            Text(context.date, format: showSeconds
                ? .dateTime.hour().minute().second()
                : .dateTime.hour().minute())
                .font(.system(.title3, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
    }
}
