import Foundation

/// Time/number formatting helpers, ported from `lib/tempo/format.ts`.
enum Formatting {

    /// Format seconds as `M:SS`, or `H:MM:SS` once an hour or more.
    static func time(_ totalSeconds: Int) -> String {
        let s = max(0, totalSeconds)
        let hours = s / 3600
        let minutes = (s % 3600) / 60
        let seconds = s % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%d:%02d", minutes, seconds)
    }

    /// Compact label like `1h 25m` or `45m`, used for stats.
    static func duration(_ totalSeconds: Int) -> String {
        let s = max(0, totalSeconds)
        let hours = s / 3600
        let minutes = Int((Double(s % 3600) / 60).rounded())
        if hours > 0 {
            return minutes > 0 ? "\(hours)h \(minutes)m" : "\(hours)h"
        }
        if minutes > 0 { return "\(minutes)m" }
        return "\(s)s"
    }
}

/// History aggregation helpers, ported from `lib/tempo/format.ts`.
enum Stats {
    private static let dayMs: Double = 24 * 60 * 60 * 1000

    /// Total focus seconds for each of the last 7 days, oldest first.
    static func lastSevenDays(_ records: [SessionRecord]) -> [(date: Date, label: String, seconds: Int)] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        var buckets: [(date: Date, label: String, seconds: Int)] = []
        let weekday = DateFormatter()
        weekday.dateFormat = "EEE"

        for i in stride(from: 6, through: 0, by: -1) {
            let date = cal.date(byAdding: .day, value: -i, to: today)!
            buckets.append((date, weekday.string(from: date), 0))
        }
        for r in records where r.isFocus {
            let day = cal.startOfDay(for: r.completedDate)
            if let idx = buckets.firstIndex(where: { $0.date == day }) {
                buckets[idx].seconds += r.durationSec
            }
        }
        return buckets
    }

    /// Total focus seconds logged today.
    static func focusSecondsToday(_ records: [SessionRecord]) -> Int {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        return records
            .filter { $0.isFocus && cal.startOfDay(for: $0.completedDate) == today }
            .reduce(0) { $0 + $1.durationSec }
    }
}
