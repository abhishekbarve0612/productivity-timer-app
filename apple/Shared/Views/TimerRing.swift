import SwiftUI

/// The circular progress ring with arbitrary content in the centre.
///
/// SwiftUI building blocks worth knowing here:
/// - `Circle().trim(from:to:)` draws a partial arc — animating `to:` sweeps it.
/// - `ZStack` layers the track, the progress arc, and the centre content.
/// - `GeometryReader`/`.frame` + `scale` lets the ring grow with the user's
///   `timerScale` setting (0.8…1.6), echoing the web app's CSS scaling.
struct TimerRing<Content: View>: View {
    var progress: Double
    var color: Color
    var dimmed: Bool = false
    var scale: Double = 1
    @ViewBuilder var content: () -> Content

    private var side: CGFloat { 260 * scale }
    private var lineWidth: CGFloat { 10 * scale }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.primary.opacity(0.08), lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: max(0.0001, progress))
                .stroke(
                    color.opacity(dimmed ? 0.35 : 1),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90)) // start at 12 o'clock
                .animation(.easeOut(duration: 0.25), value: progress)

            VStack(spacing: 2) { content() }
                .padding(lineWidth * 2)
        }
        .frame(width: side, height: side)
        .opacity(dimmed ? 0.6 : 1)
    }
}
