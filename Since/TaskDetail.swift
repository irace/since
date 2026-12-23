import SwiftUI

struct TaskDetail: View {
    @Environment(TaskStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let id: UUID
    @State private var editing = false
    @State private var deleting = false
    @State private var backdating = false

    var body: some View {
        if let task = store.tasks.first(where: { $0.id == id }) {
            List {
                Section {
                    TaskRow(task: task)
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
                    Button("Delete Task", role: .destructive) { deleting = true }
                }
            }
            .navigationTitle("Task")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Edit") { editing = true } }
            .sheet(isPresented: $editing) { TaskEditor(task: task) }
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
