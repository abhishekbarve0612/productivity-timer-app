import SwiftUI
import WidgetKit
#if canImport(ActivityKit) && os(iOS)
import ActivityKit

/// The Live Activity UI: the lock-screen banner and the Dynamic Island in all
/// three of its presentations (compact, minimal, expanded).
///
/// Everything that counts down uses `Text(timerInterval:)` against the
/// `deadline` we put in `ContentState`, so the numbers stay live without the
/// app pushing an update every second. See `docs/05-live-activity.md`.
struct TimerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TimerActivityAttributes.self) { context in
            // Lock screen / banner presentation.
            LockScreenLiveActivityView(context: context)
                .padding()
                .activityBackgroundTint(Color.black.opacity(0.4))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(context.state.headline, systemImage: "timer")
                        .font(.caption).foregroundStyle(.orange)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    timeText(context).font(.title3.monospacedDigit())
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if !context.state.label.isEmpty {
                        Text(context.state.label).font(.caption).foregroundStyle(.secondary)
                    }
                    ProgressView(value: context.state.progress).tint(.orange)
                }
            } compactLeading: {
                Image(systemName: "timer").foregroundStyle(.orange)
            } compactTrailing: {
                timeText(context).monospacedDigit().frame(maxWidth: 56)
            } minimal: {
                Image(systemName: "timer").foregroundStyle(.orange)
            }
        }
    }

    /// Live or frozen time depending on whether the segment is running.
    @ViewBuilder
    private func timeText(_ context: ActivityViewContext<TimerActivityAttributes>) -> some View {
        if context.state.isRunning {
            Text(timerInterval: Date()...context.state.deadline, countsDown: true)
                .multilineTextAlignment(.trailing)
        } else {
            Text(Formatting.time(max(0, Int(context.state.deadline.timeIntervalSinceNow))))
        }
    }
}

private struct LockScreenLiveActivityView: View {
    let context: ActivityViewContext<TimerActivityAttributes>

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle().stroke(.orange.opacity(0.25), lineWidth: 6)
                Circle().trim(from: 0, to: max(0.001, context.state.progress))
                    .stroke(.orange, style: .init(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Image(systemName: "timer").foregroundStyle(.orange)
            }
            .frame(width: 52, height: 52)

            VStack(alignment: .leading, spacing: 2) {
                Text(context.state.headline.uppercased())
                    .font(.caption.weight(.bold)).foregroundStyle(.orange)
                if context.state.isRunning {
                    Text(timerInterval: Date()...context.state.deadline, countsDown: true)
                        .font(.system(.title, design: .rounded)).monospacedDigit()
                } else {
                    Text(Formatting.time(max(0, Int(context.state.deadline.timeIntervalSinceNow))))
                        .font(.system(.title, design: .rounded)).monospacedDigit()
                }
                if !context.state.label.isEmpty {
                    Text(context.state.label).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
        }
    }
}
#endif
