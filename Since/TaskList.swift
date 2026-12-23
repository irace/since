import SwiftUI

struct TaskList: View {
    @Environment(TaskStore.self) private var store
    @State private var adding = false

    var body: some View {
        List {
            if let warning = store.system.warning {
                Section {
                    Link(warning, destination: URL(string: UIApplication.openSettingsURLString)!)
                }
            }
            ForEach(store.tasks) { task in
                HStack(spacing: 4) {
                    LogButton(task: task, compact: true)
                    NavigationLink(value: task.id) {
                        TaskRow(task: task)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                }
                .listRowInsets(.leading, 6)
            }
        }
        .overlay {
            if store.tasks.isEmpty {
                ContentUnavailableView {
                    Label("No tasks yet", systemImage: "checklist")
                } description: {
                    Text("Add a task to see how long it’s been since you last did it.")
                } actions: {
                    Button("Add Task") { adding = true }.buttonStyle(.borderedProminent)
                }
            }
        }
        .navigationTitle("Since")
        .toolbar {
            Button("Add Task", systemImage: "plus") { adding = true }
        }
        .navigationDestination(for: UUID.self) { TaskDetail(id: $0) }
        .sheet(isPresented: $adding) { TaskEditor(task: TrackedTask()) }
    }
}

struct LogButton: View {
    @Environment(TaskStore.self) private var store
    let task: TrackedTask
    var compact = false
    @State private var caution: String?

    var body: some View {
        Button {
            let timing = Timing(task, at: .now)
            if let next = timing.next {
                let reason = timing.limitEnds == nil ? "The interval hasn’t ended." : "You’ve reached the 24-hour limit."
                caution = "\(reason) The wait ends \(next.formatted(date: .abbreviated, time: .shortened))."
            } else {
                store.record(task)
            }
        } label: {
            if compact {
                Image(systemName: "plus.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.tint)
                    .frame(width: 48, height: 48)
                    .contentShape(Rectangle())
                    .accessibilityLabel("Log \(task.name)")
                    .accessibilityHint("Adds a completion for now")
            } else {
                Label("Mark as Done", systemImage: "checkmark.circle")
                    .foregroundStyle(.tint)
            }
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.success, trigger: task.history.first?.id)
        .alert("Log \(task.name) Anyway?", isPresented: Binding(
            get: { caution != nil }, set: { if !$0 { caution = nil } }
        )) {
            Button("Log Anyway", role: .destructive) { store.record(task) }
            Button("Cancel", role: .cancel) {}
        } message: { Text(caution ?? "") }
    }
}
