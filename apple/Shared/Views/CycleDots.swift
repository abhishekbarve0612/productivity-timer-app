import SwiftUI

/// Row of dots showing how many work sessions are done toward a long break.
struct CycleDots: View {
    var total: Int
    var completed: Int
    var color: Color

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<max(total, 1), id: \.self) { i in
                Circle()
                    .fill(i < completed ? color : Color.primary.opacity(0.18))
                    .frame(width: 7, height: 7)
            }
        }
    }
}
