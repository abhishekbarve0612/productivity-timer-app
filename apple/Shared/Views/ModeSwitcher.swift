import SwiftUI

/// Segmented control to switch between Pomodoro / Timer / Stopwatch.
/// Uses a plain `Picker` with `.segmented` style — native and accessible.
struct ModeSwitcher: View {
    @Binding var mode: TimerMode

    var body: some View {
        Picker("Mode", selection: $mode) {
            ForEach(TimerMode.allCases) { m in
                Text(m.label).tag(m)
            }
        }
        .pickerStyle(.segmented)
        .frame(maxWidth: 360)
    }
}
