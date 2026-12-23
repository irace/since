import SwiftUI

@main
struct SinceApp: App {
    @State private var store = TaskStore()
    @State private var retryID = 0
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            ZStack {
                switch store.loadState {
                case .loading:
                    ProgressView("Loading tasks…")
                case .failed:
                    ContentUnavailableView {
                        Label("Couldn’t load tasks", systemImage: "exclamationmark.triangle")
                    } description: {
                        Text("Your saved tasks haven’t been changed.")
                    } actions: {
                        Button("Try Again") { retryID += 1 }.buttonStyle(.borderedProminent)
                    }
                case .ready:
                    TabView {
                        Tab("Tasks", systemImage: "checklist") {
                            NavigationStack { TaskList() }
                        }
                        Tab("History", systemImage: "clock") {
                            NavigationStack { HistoryView() }
                        }
                    }
                }
            }
            .overlay(alignment: .top) {
                ZStack {
                    if let log = store.recentLog, store.message == nil,
                       let task = store.tasks.first(where: { $0.id == log.taskID }) {
                        UndoBanner(title: task.title, completionID: log.completion.id)
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                }
                .animation(.snappy, value: store.recentLog?.completion.id)
            }
            .environment(store)
            .tint(.teal)
            .task(id: phase == .active ? retryID : nil) {
                guard phase == .active else { return }
                await store.activate { UIApplication.shared.isProtectedDataAvailable }
            }
            .task {
                for await _ in NotificationCenter.default.notifications(
                    named: UIApplication.protectedDataDidBecomeAvailableNotification
                ).map({ _ in () }) {
                    if store.loadState != .ready { retryID += 1 }
                }
            }
            .alert("Since", isPresented: Binding(
                get: { store.message != nil },
                set: { if !$0 { store.message = nil } }
            )) {
                Button("OK") { store.message = nil }
            } message: { Text(store.message ?? "") }
        }
    }
}

private struct UndoBanner: View {
    @Environment(TaskStore.self) private var store
    let title: String
    let completionID: UUID
    @GestureState private var lift: CGFloat = 0

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
                .accessibilityHidden(true)
            Text("Logged \(title)")
                .lineLimit(1)
            Spacer(minLength: 0)
            Button {
                store.undoLog(completionID)
            } label: {
                Text("Undo")
                    .fontWeight(.semibold)
                    .frame(minWidth: 56, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityHint("Removes the completion for \(title)")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
        .glassEffect()
        .contentShape(Capsule())
        .offset(y: lift)
        .simultaneousGesture(
            DragGesture(minimumDistance: 8, coordinateSpace: .global)
                .updating($lift) { value, offset, _ in
                    offset = min(0, value.translation.height)
                }
                .onEnded { value in
                    let distance = -value.translation.height
                    if distance > abs(value.translation.width),
                       distance > 18 || value.predictedEndTranslation.height < -50 {
                        store.dismissUndo(for: completionID)
                    }
                }
        )
        .accessibilityAction(named: "Dismiss") { store.dismissUndo(for: completionID) }
        .padding(.horizontal)
        .padding(.top, 4)
        .task(id: completionID) {
            do {
                try await Task.sleep(for: .seconds(5))
                store.dismissUndo(for: completionID)
            } catch { return }
        }
    }
}
