import Foundation

/// A single task tracked during a session. Port of `ChecklistItem`.
struct ChecklistItem: Codable, Equatable, Identifiable, Sendable {
    var id: String
    var text: String
    var done: Bool

    init(id: String = UUID().uuidString, text: String, done: Bool = false) {
        self.id = id
        self.text = text
        self.done = done
    }
}
