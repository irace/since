import SwiftUI

struct TaskList: View {
    @Environment(TaskStore.self) private var store
    @State private var draft: TrackedTask?
    let today: Date

    var body: some View {
        List {
            if let warning = store.system.warning {
                Section {
                    Link(warning, destination: URL(string: UIApplication.openSettingsURLString)!)
                }
            }
            let groups = Dictionary(grouping: store.tasks) { $0.recency(at: today) }
            ForEach(TrackedTask.Recency.allCases, id: \.self) { period in
                if let tasks = groups[period] {
                    Section(period.rawValue) {
                        ForEach(tasks) { task in
                            HStack(spacing: 4) {
                                LogButton(task: task, compact: true)
                                NavigationLink(value: task.id) {
                                    TaskRow(task: task)
                                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                        .contentShape(Rectangle())
                                }
                                .navigationLinkIndicatorVisibility(.hidden)
                            }
                            .listRowInsets(.leading, 6)
                            .contextMenu {
                                Button("Duplicate Task", systemImage: "plus.square.on.square") {
                                    draft = task.duplicate()
                                }
                            }
                        }
                    }
                }
            }
        }
        .overlay {
            if store.tasks.isEmpty {
                ContentUnavailableView {
                    Label("No tasks yet", systemImage: "checklist")
                } description: {
                    Text("Add a task to see how long it’s been since you last did it.")
                } actions: {
                    Button("Add Task") { draft = TrackedTask() }.buttonStyle(.borderedProminent)
                }
            }
        }
        .navigationTitle("Since")
        .toolbar {
            Button("Add Task", systemImage: "plus") { draft = TrackedTask() }
        }
        .navigationDestination(for: UUID.self) { TaskDetail(id: $0) }
        .sheet(item: $draft) { TaskEditor(task: $0) }
    }
}

struct LogButton: View {
    @Environment(TaskStore.self) private var store
    let task: TrackedTask
    var compact = false
    private static let logIcon = "plus.circle.fill"

    var body: some View {
        Button {
            store.requestLog(task.id)
        } label: {
            if compact {
                Image(systemName: Self.logIcon)
                    .font(.title2)
                    .foregroundStyle(.tint)
                    .frame(width: 48, height: 48)
                    .contentShape(Rectangle())
                    .accessibilityLabel("Log \(task.name)")
                    .accessibilityHint("Adds an entry for the current time")
            } else {
                Label("Log Now", systemImage: Self.logIcon)
                    .foregroundStyle(.tint)
            }
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.success, trigger: task.history.first?.id)
    }
}
