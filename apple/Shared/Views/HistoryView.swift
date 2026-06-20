import SwiftUI

/// Session history with a simple 7-day focus bar chart and a list of records.
struct HistoryView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private var recent: [SessionRecord] {
        store.history.sorted { $0.completedAt > $1.completedAt }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("This week") {
                    WeeklyBars(days: Stats.lastSevenDays(store.history))
                        .frame(height: 120)
                        .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
                    LabeledContent("Focus today", value: Formatting.duration(Stats.focusSecondsToday(store.history)))
                }

                Section("Sessions") {
                    if recent.isEmpty {
                        Text("No sessions yet").foregroundStyle(.secondary)
                    }
                    ForEach(recent) { record in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(title(for: record)).font(.body)
                                if !record.label.isEmpty {
                                    Text(record.label).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(Formatting.duration(record.durationSec)).monospacedDigit()
                                Text(record.completedDate, format: .relative(presentation: .named))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("History")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Clear", role: .destructive) { store.history.removeAll() }
                        .disabled(store.history.isEmpty)
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 440, idealWidth: 480, minHeight: 500, idealHeight: 620)
        #endif
    }

    private func title(for r: SessionRecord) -> String {
        if r.mode == .pomodoro, let phase = r.phase { return phase.label }
        return r.mode.label
    }
}

/// Minimal bar chart for the last 7 days of focus time (no Charts dependency).
private struct WeeklyBars: View {
    var days: [(date: Date, label: String, seconds: Int)]
    private var maxSeconds: Int { max(days.map(\.seconds).max() ?? 0, 1) }

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            ForEach(days, id: \.date) { day in
                VStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(day.seconds > 0 ? Color.orange : Color.primary.opacity(0.1))
                        .frame(height: barHeight(day.seconds))
                        .frame(maxHeight: .infinity, alignment: .bottom)
                    Text(day.label).font(.caption2).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func barHeight(_ seconds: Int) -> CGFloat {
        max(4, CGFloat(seconds) / CGFloat(maxSeconds) * 90)
    }
}
