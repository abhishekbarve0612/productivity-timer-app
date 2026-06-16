import SwiftUI

/// All preferences, presented as a `Form` — the native settings layout that
/// renders as grouped rows on iOS and a tidy pane on macOS.
struct SettingsView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var newPresetName = ""

    var body: some View {
        @Bindable var store = store

        NavigationStack {
            Form {
                Section("Pomodoro") {
                    stepper("Focus", value: $store.pomodoro.work, range: 1...180, unit: "min")
                    stepper("Short break", value: $store.pomodoro.shortBreak, range: 1...60, unit: "min")
                    stepper("Long break", value: $store.pomodoro.longBreak, range: 1...60, unit: "min")
                    stepper("Sessions before long break", value: $store.pomodoro.sessionsBeforeLongBreak, range: 1...12, unit: "")
                    Toggle("Auto-start breaks", isOn: $store.pomodoro.autoStartBreaks)
                    Toggle("Auto-start focus", isOn: $store.pomodoro.autoStartWork)
                }

                Section("Timer") {
                    stepper("Default countdown", value: $store.settings.timerMinutes, range: 1...240, unit: "min")
                }

                Section("Alerts") {
                    Toggle("Sound", isOn: $store.settings.soundEnabled)
                    Toggle("Notifications", isOn: $store.settings.notificationsEnabled)
                    #if os(iOS)
                    Toggle("Haptics", isOn: $store.settings.hapticsEnabled)
                    #endif
                }

                Section("Display") {
                    Toggle("Keep screen awake while running", isOn: $store.settings.keepScreenAwake)
                    Toggle("Show clock seconds", isOn: $store.settings.showClockSeconds)
                    VStack(alignment: .leading) {
                        Text("Timer size")
                        Slider(value: $store.settings.timerScale,
                               in: AppSettings.scaleMin...AppSettings.scaleMax)
                    }
                }

                Section("My Presets") {
                    ForEach(store.customPresets) { preset in
                        HStack {
                            Text(preset.name)
                            Spacer()
                            Text("\(preset.work)/\(preset.shortBreak)/\(preset.longBreak)")
                                .foregroundStyle(.secondary).font(.caption.monospaced())
                        }
                    }
                    .onDelete { idx in
                        idx.map { store.customPresets[$0].id }.forEach(store.deletePreset)
                    }
                    HStack {
                        TextField("Save current as…", text: $newPresetName)
                        Button("Save", action: savePreset).disabled(presetTrimmed.isEmpty)
                    }
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func stepper(_ title: String, value: Binding<Int>, range: ClosedRange<Int>, unit: String) -> some View {
        Stepper(value: value, in: range) {
            HStack {
                Text(title)
                Spacer()
                Text(unit.isEmpty ? "\(value.wrappedValue)" : "\(value.wrappedValue) \(unit)")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var presetTrimmed: String { newPresetName.trimmingCharacters(in: .whitespaces) }
    private func savePreset() {
        guard !presetTrimmed.isEmpty else { return }
        store.savePreset(named: presetTrimmed)
        newPresetName = ""
    }
}
