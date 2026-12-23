import SwiftUI

struct HistoryView: View {
    @Environment(TaskStore.self) private var store
    private struct Event: Identifiable {
        let task: TrackedTask
        let entry: Completion
        var id: UUID { entry.id }
    }

    var body: some View {
        let events = store.tasks.flatMap { task in
            task.history.map { Event(task: task, entry: $0) }
        }.sorted { $0.entry.date > $1.entry.date }
        List(events) { event in
            HistoryRow(task: event.task, entry: event.entry, showName: true)
        }
        .overlay {
            if events.isEmpty {
                ContentUnavailableView("No history yet", systemImage: "clock",
                    description: Text("Completed tasks will appear here."))
            }
        }
        .navigationTitle("History")
    }
}

struct HistoryRow: View {
    @Environment(TaskStore.self) private var store
    let task: TrackedTask
    let entry: Completion
    let showName: Bool
    @State private var editing = false

    var body: some View {
        Button { editing = true } label: {
            VStack(alignment: .leading, spacing: 4) {
                if showName { TaskTitle(task: task) }
                Text(entry.date, format: .dateTime.month().day().year().hour().minute().second())
                    .font(showName ? .subheadline : .body)
                    .foregroundStyle(showName ? .secondary : .primary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Edit completion time")
        .sheet(isPresented: $editing) { CompletionEditor(task: task, entry: entry) }
        .swipeActions(allowsFullSwipe: false) {
            Button("Delete", systemImage: "trash", role: .destructive) {
                store.remove(entry, from: task)
            }
        }
    }
}

struct CompletionEditor: View {
    @Environment(TaskStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let task: TrackedTask
    let entry: Completion?
    @State private var date: Date

    init(task: TrackedTask, entry: Completion?) {
        self.task = task
        self.entry = entry
        _date = State(initialValue: entry?.date ?? .now)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker("Completed", selection: $date, in: ...Date.now)
                    Button("One Hour Ago") { date = Date.now.addingTimeInterval(-3600) }
                } header: { TaskTitle(task: task) }
            }
            .navigationTitle(entry == nil ? "Past Completion" : "Edit Completion")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        dismiss()
                        store.record(task, at: date, replacing: entry)
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
