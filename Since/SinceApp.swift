import SwiftUI

@main
struct SinceApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var store = TaskStore()
    @State private var today = Date.now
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
                            NavigationStack { TaskList(today: today) }
                        }
                        Tab("History", systemImage: "clock") {
                            NavigationStack { HistoryView(today: today) }
                        }
                    }
                }
            }
            .onChange(of: phase, initial: true) {
                if phase == .active { today = .now }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
                today = .now
            }
            .modifier(LogFeedback())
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
            .onChange(of: store.loadState == .ready ? store.tasks : nil, initial: true) {
                if store.loadState == .ready {
                    UIApplication.shared.shortcutItems = LogShortcut.items(for: store.tasks)
                }
            }
            .onChange(of: phase == .active && store.loadState == .ready ? LogShortcut.shared.pending : nil,
                      initial: true) { _, id in
                guard let id else { return }
                LogShortcut.shared.pending = nil
                store.requestLog(id)
            }
            .alert("Since", isPresented: Binding(
                get: { store.message != nil },
                set: { if !$0 { store.message = nil } }
            )) {
                Button("OK") { store.message = nil }
            } message: { Text(store.message ?? "") }
        }
        .backgroundTask(.appRefresh(SystemTimers.refreshID)) {
            await SystemTimers.cleanUpActivities()
        }
    }
}

// A Home Screen action can bring Since back with an editor still open.
struct LogFeedback: ViewModifier {
    @Environment(TaskStore.self) private var store
    var editor = false

    func body(content: Content) -> some View {
        content
            .onAppear { if editor { store.editorPresented = true } }
            .onDisappear { if editor { store.editorPresented = false } }
            .overlay(alignment: .top) {
                ZStack {
                    if store.editorPresented == editor, let log = store.recentLog, store.message == nil,
                       let task = store.tasks.first(where: { $0.id == log.taskID }) {
                        UndoBanner(title: task.title, completionID: log.completion.id)
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                }
                .animation(.snappy, value: store.recentLog?.completion.id)
            }
            .alert("Log \(store.warning?.name ?? "") Anyway?", isPresented: Binding(
                get: { store.editorPresented == editor && store.warning != nil }, set: { if !$0 { store.warning = nil } }
            ), presenting: store.warning) { warning in
                Button("Log Anyway", role: .destructive) {
                    if let task = store.tasks.first(where: { $0.id == warning.id }) { store.record(task) }
                }
                Button("Cancel", role: .cancel) {}
            } message: { Text($0.message) }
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

@MainActor @Observable
final class LogShortcut {
    static let shared = LogShortcut()
    private static let type = "me.irace.since.log"
    var pending: UUID?

    // TaskStore keeps tasks in descending order of last completion.
    static func items(for tasks: [TrackedTask]) -> [UIApplicationShortcutItem] {
        tasks.lazy.filter { $0.last != nil }.prefix(5).map { task in
            UIApplicationShortcutItem(type: type, localizedTitle: "Log \(task.title)",
                                      localizedSubtitle: nil, icon: .init(type: .add),
                                      userInfo: ["taskID": task.id.uuidString as NSString])
        }
    }

    @discardableResult
    func enqueue(_ item: UIApplicationShortcutItem) -> Bool {
        guard item.type == Self.type, let value = item.userInfo?["taskID"] as? String,
              let id = UUID(uuidString: value) else { return false }
        pending = id
        return true
    }
}

private final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: session.role)
        configuration.delegateClass = ShortcutSceneDelegate.self
        return configuration
    }
}

private final class ShortcutSceneDelegate: NSObject, UIWindowSceneDelegate {
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
               options: UIScene.ConnectionOptions) {
        if let item = options.shortcutItem { LogShortcut.shared.enqueue(item) }
    }

    func windowScene(_ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem,
                     completionHandler: @escaping (Bool) -> Void) {
        completionHandler(LogShortcut.shared.enqueue(shortcutItem))
    }
}
