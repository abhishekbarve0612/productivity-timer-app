import Foundation
#if canImport(ActivityKit)
import ActivityKit
#endif

/// Starts, updates, and ends the Live Activity from the app side.
///
/// All ActivityKit calls are wrapped in `#if canImport(ActivityKit)` and
/// `os(iOS)` checks so this file is inert on macOS (which has no Live
/// Activities). The widget extension renders what we push here; see
/// `Widgets/TimerLiveActivity.swift` and `docs/05-live-activity.md`.
@MainActor
final class LiveActivityController {
    static let shared = LiveActivityController()
    private init() {}

    #if canImport(ActivityKit) && os(iOS)
    private var activity: Activity<TimerActivityAttributes>?

    /// Begin (or restart) the activity for a running countdown segment.
    func start(snapshot: TimerSnapshot) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        guard let deadline = snapshot.deadline, snapshot.mode != .stopwatch else { return }

        // Only one activity at a time — end any existing before starting fresh.
        end()

        let attributes = TimerActivityAttributes(modeRawValue: snapshot.mode.rawValue)
        let state = TimerActivityAttributes.ContentState(
            headline: snapshot.headline,
            label: snapshot.label,
            deadline: deadline,
            isRunning: snapshot.isRunning,
            progress: snapshot.progress
        )
        do {
            activity = try Activity.request(
                attributes: attributes,
                content: .init(state: state, staleDate: deadline.addingTimeInterval(60)),
                pushType: nil
            )
        } catch {
            // Most commonly: user disabled Live Activities for the app.
        }
    }

    /// Push a new state (phase change, pause/resume, progress).
    func update(snapshot: TimerSnapshot) {
        guard let activity, let deadline = snapshot.deadline else { return }
        let state = TimerActivityAttributes.ContentState(
            headline: snapshot.headline,
            label: snapshot.label,
            deadline: deadline,
            isRunning: snapshot.isRunning,
            progress: snapshot.progress
        )
        Task {
            await activity.update(.init(state: state, staleDate: deadline.addingTimeInterval(60)))
        }
    }

    /// Tear the activity down (stop/reset, or app finished a non-auto segment).
    func end() {
        guard let activity else { return }
        let finished = activity
        self.activity = nil
        Task { await finished.end(nil, dismissalPolicy: .immediate) }
    }
    #else
    // No-op shims so call sites stay platform-agnostic.
    func start(snapshot: TimerSnapshot) {}
    func update(snapshot: TimerSnapshot) {}
    func end() {}
    #endif
}
