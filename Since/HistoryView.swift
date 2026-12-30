import SwiftUI

struct HistoryView: View {
    @Environment(TaskStore.self) private var store
    let today: Date

    private struct Event: Identifiable {
        let task: TrackedTask
        let entry: Completion
        var id: UUID { entry.id }
    }

    var body: some View {
        let events = store.tasks.flatMap { task in
            task.history.map { Event(task: task, entry: $0) }
        }.sorted { $0.entry.date > $1.entry.date }
        let groups = Dictionary(grouping: events) {
            TrackedTask.Recency.group(for: $0.entry.date, at: today)
        }
        List {
            ForEach(TrackedTask.Recency.allCases, id: \.self) { period in
                if let entries = groups[period] {
                    Section(period.rawValue) {
                        ForEach(entries) { event in
                            HistoryRow(task: event.task, entry: event.entry, showName: true)
                        }
                    }
                }
            }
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
            if !showName && task.maximum > 0 {
                TimelineView(.explicit([entry.date, entry.windowEnd])) { context in
                    HStack(spacing: 8) {
                        timestamp
                        if context.date < entry.windowEnd {
                            Circle()
                                .fill(.tint)
                                .frame(width: 8, height: 8)
                                .accessibilityLabel("Counts toward the 24-hour limit")
                        }
                    }
                    .contentShape(Rectangle())
                }
            } else {
                timestamp.contentShape(Rectangle())
            }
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

    private var timestamp: some View {
        VStack(alignment: .leading, spacing: 4) {
            if showName { TaskTitle(task: task) }
            Text(entry.date, format: .dateTime.month().day().year().hour().minute().second())
                .font(showName ? .subheadline : .body)
                .foregroundStyle(showName ? .secondary : .primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct CompletionEditor: View {
    @Environment(TaskStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let task: TrackedTask
    let entry: Completion?
    @State private var date: Date
    @State private var confirmingLimit = false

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
                        guard let current = store.tasks.first(where: { $0.id == task.id }) else { return }
                        if Timing.wouldExceedLimit(current, logging: date, replacing: entry) {
                            confirmingLimit = true
                        } else {
                            save()
                        }
                    }
                }
            }
        }
        .modifier(LogFeedback(editor: true))
        .alert("Save Anyway?", isPresented: $confirmingLimit) {
            Button("Save Anyway", role: .destructive) { save() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Saving would exceed your limit of \(task.maximum) in the last 24 hours.")
        }
        .presentationDetents([.medium, .large])
    }

    private func save() {
        dismiss()
        store.record(task, at: date, replacing: entry)
    }
}
