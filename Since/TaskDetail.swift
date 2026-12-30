import SwiftUI

struct TaskDetail: View {
    @Environment(TaskStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let id: UUID
    @State private var draft: TrackedTask?
    @State private var deleting = false
    @State private var backdating = false

    var body: some View {
        if let task = store.tasks.first(where: { $0.id == id }) {
            List {
                Section {
                    TaskRow(task: task)
                    if let frequency = task.frequency {
                        LabeledContent("Frequency", value: frequency.description)
                    }
                    LogButton(task: task)
                    Button("Log Past Completion", systemImage: "calendar.badge.plus") {
                        backdating = true
                    }
                }
                Section("History") {
                    if task.history.isEmpty { Text("No completions yet").foregroundStyle(.secondary) }
                    ForEach(task.history) { entry in
                        HistoryRow(task: task, entry: entry, showName: false)
                    }
                }
                Section {
                    Button("Duplicate Task", systemImage: "plus.square.on.square") {
                        draft = task.duplicate()
                    }
                    Button("Delete Task", role: .destructive) { deleting = true }
                }
            }
            .navigationTitle("Task")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Edit") { draft = task } }
            .sheet(item: $draft) { TaskEditor(task: $0) }
            .sheet(isPresented: $backdating) {
                CompletionEditor(task: task, entry: nil)
            }
            .confirmationDialog("Delete \(task.name) and its entire history?", isPresented: $deleting, titleVisibility: .visible) {
                Button("Delete Task", role: .destructive) {
                    if store.save(task, deleting: true) { dismiss() }
                }
            }
        }
    }
}
