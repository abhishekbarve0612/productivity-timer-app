import WidgetKit
import SwiftUI

// MARK: - Timeline

/// One timeline entry = one `TimerSnapshot` read from the App Group.
struct TimerEntry: TimelineEntry {
    let date: Date
    let snapshot: TimerSnapshot
}

/// Feeds the widget. Because a running countdown renders with
/// `Text(timerInterval:)` (which animates itself), we only need to hand
/// WidgetKit a *single* entry and ask it to refresh occasionally — the seconds
/// tick down on their own without burning the widget's refresh budget.
/// See `docs/06-widgets.md`.
struct TimerProvider: TimelineProvider {
    private func read() -> TimerSnapshot {
        Persisted.load(TimerSnapshot.self, key: AppGroup.Key.snapshot, default: .idle)
    }

    func placeholder(in context: Context) -> TimerEntry {
        TimerEntry(date: .now, snapshot: .idle)
    }

    func getSnapshot(in context: Context, completion: @escaping (TimerEntry) -> Void) {
        completion(TimerEntry(date: .now, snapshot: read()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TimerEntry>) -> Void) {
        let snapshot = read()
        // Refresh after the deadline (to flip back to idle), else in 15 min.
        let next = snapshot.deadline ?? Date().addingTimeInterval(15 * 60)
        let timeline = Timeline(entries: [TimerEntry(date: .now, snapshot: snapshot)],
                                policy: .after(next))
        completion(timeline)
    }
}

// MARK: - Views

/// Self-updating time label: counts down to the deadline when running, else a
/// static value. This single view is the heart of why widgets feel "live".
struct WidgetTime: View {
    let snapshot: TimerSnapshot
    var font: Font = .system(.title, design: .rounded)

    var body: some View {
        Group {
            if snapshot.isRunning, snapshot.mode != .stopwatch, let deadline = snapshot.deadline {
                Text(timerInterval: Date()...deadline, countsDown: true)
                    .multilineTextAlignment(.center)
            } else {
                Text(Formatting.time(snapshot.displaySeconds))
            }
        }
        .font(font)
        .monospacedDigit()
    }
}

private struct WidgetAccent {
    static func color(_ s: TimerSnapshot) -> Color {
        Theme.accent(for: s.mode, phase: s.phase ?? .work)
    }
}

/// Adapts to every supported widget family from one view.
struct TimerWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TimerEntry
    private var s: TimerSnapshot { entry.snapshot }
    private var color: Color { WidgetAccent.color(s) }

    var body: some View {
        switch family {
        #if os(iOS)
        case .accessoryCircular:
            ZStack {
                if s.isRunning, s.mode != .stopwatch, let deadline = s.deadline {
                    ProgressView(timerInterval: Date()...deadline, countsDown: true) {
                        Image(systemName: "timer")
                    }
                    .progressViewStyle(.circular)
                } else {
                    Gauge(value: s.progress) { Image(systemName: "timer") }
                        .gaugeStyle(.accessoryCircularCapacity)
                }
            }
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text(s.headline).font(.caption.weight(.semibold))
                WidgetTime(snapshot: s, font: .system(.title3, design: .rounded))
                if !s.label.isEmpty { Text(s.label).font(.caption2).foregroundStyle(.secondary) }
            }
        case .accessoryInline:
            WidgetTime(snapshot: s, font: .body)
        #endif
        case .systemSmall:
            small
        default:
            medium
        }
    }

    private var small: some View {
        VStack(spacing: 6) {
            Text(s.headline.uppercased())
                .font(.caption2.weight(.bold)).tracking(1)
                .foregroundStyle(color)
            WidgetTime(snapshot: s)
            if s.mode == .pomodoro {
                CycleDots(total: s.sessionsBeforeLongBreak, completed: s.cycleCount, color: color)
            }
        }
        .padding()
    }

    private var medium: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle().stroke(color.opacity(0.15), lineWidth: 8)
                Circle().trim(from: 0, to: max(0.001, s.progress))
                    .stroke(color, style: .init(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Image(systemName: s.isRunning ? "play.fill" : "pause.fill")
                    .foregroundStyle(color)
            }
            .frame(width: 64, height: 64)

            VStack(alignment: .leading, spacing: 4) {
                Text(s.headline.uppercased())
                    .font(.caption.weight(.bold)).foregroundStyle(color)
                WidgetTime(snapshot: s, font: .system(.largeTitle, design: .rounded))
                if !s.label.isEmpty {
                    Text(s.label).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                } else if s.mode == .pomodoro {
                    Text("Session \(s.cycleCount + 1) of \(s.sessionsBeforeLongBreak)")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
        }
        .padding()
    }
}

// MARK: - Widget

struct TimerWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TempoTimerWidget", provider: TimerProvider()) { entry in
            if #available(iOS 17.0, macOS 14.0, *) {
                TimerWidgetView(entry: entry)
                    .containerBackground(.fill.tertiary, for: .widget)
            } else {
                TimerWidgetView(entry: entry).padding()
            }
        }
        .configurationDisplayName("Tempo Timer")
        .description("Your running focus timer at a glance.")
        .supportedFamilies(supportedFamilies)
    }

    private var supportedFamilies: [WidgetFamily] {
        #if os(iOS)
        [.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline]
        #else
        [.systemSmall, .systemMedium]
        #endif
    }
}
