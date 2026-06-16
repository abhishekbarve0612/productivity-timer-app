import SwiftUI

/// Horizontally scrolling chips of Pomodoro presets (built-in + custom).
struct PresetBar: View {
    var presets: [Preset]
    var activeId: String?
    var color: Color
    var onApply: (Preset) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(presets) { preset in
                    Button(preset.name) { onApply(preset) }
                        .font(.callout.weight(.medium))
                        .buttonStyle(.plain)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(
                            Capsule().fill(
                                preset.id == activeId ? color.opacity(0.15) : Color.primary.opacity(0.05)
                            )
                        )
                        .overlay(
                            Capsule().strokeBorder(
                                preset.id == activeId ? color : .clear, lineWidth: 1
                            )
                        )
                        .foregroundStyle(preset.id == activeId ? color : .secondary)
                }
            }
            .padding(.horizontal, 4)
        }
        .frame(maxWidth: 460)
    }
}

/// Quick-minute chips for countdown mode.
struct QuickMinutesBar: View {
    var options: [Int]
    var selected: Int
    var isRunning: Bool
    var color: Color
    var onSelect: (Int) -> Void

    var body: some View {
        HStack(spacing: 8) {
            ForEach(options, id: \.self) { m in
                let active = m == selected && !isRunning
                Button("\(m) min") { onSelect(m) }
                    .font(.caption.weight(.medium))
                    .buttonStyle(.plain)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(active ? color.opacity(0.15) : Color.primary.opacity(0.05)))
                    .overlay(Capsule().strokeBorder(active ? color : .clear, lineWidth: 1))
                    .foregroundStyle(active ? color : .secondary)
            }
        }
    }
}
