import SwiftUI

/// Session task list. Presented as a sheet from the top bar.
struct ChecklistView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var newItem = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        TextField("New task…", text: $newItem)
                            .onSubmit(add)
                        Button("Add", action: add).disabled(trimmed.isEmpty)
                    }
                }

                Section {
                    ForEach(store.checklist) { item in
                        HStack {
                            Button {
                                store.toggleItem(id: item.id)
                            } label: {
                                HStack {
                                    Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(item.done ? .green : .secondary)
                                    Text(item.text)
                                        .strikethrough(item.done)
                                        .foregroundStyle(item.done ? .secondary : .primary)
                                }
                            }
                            .buttonStyle(.plain)
                            #if os(macOS)
                            Spacer()
                            // macOS Lists have no swipe-to-delete.
                            Button(role: .destructive) {
                                store.deleteItem(id: item.id)
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.borderless)
                            .foregroundStyle(.secondary)
                            .help("Delete task")
                            #endif
                        }
                    }
                    .onDelete { idx in
                        idx.map { store.checklist[$0].id }.forEach(store.deleteItem)
                    }
                } header: {
                    if !store.checklist.isEmpty {
                        Text("\(store.doneCount) of \(store.checklist.count) done")
                    }
                }
            }
            .navigationTitle("Session Tasks")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Clear", role: .destructive) { store.clearChecklist() }
                        .disabled(store.checklist.isEmpty)
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 420, idealWidth: 440, minHeight: 460, idealHeight: 560)
        #endif
    }

    private var trimmed: String { newItem.trimmingCharacters(in: .whitespaces) }
    private func add() {
        guard !trimmed.isEmpty else { return }
        store.addItem(trimmed)
        newItem = ""
    }
}
