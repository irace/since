import Foundation
import Observation

@Observable @MainActor
final class TaskStore {
    private(set) var tasks: [TrackedTask] = []
    enum LoadState { case loading, ready, failed }
    private(set) var loadState = LoadState.loading
    private var readFailed = false

    struct RecentLog {
        let taskID: UUID
        let completion: Completion
    }

    private(set) var recentLog: RecentLog?
    var message: String?
    let system = SystemTimers()
    private let file: URL
    private let syncTimers: Bool

    init(file: URL = .applicationSupportDirectory.appending(path: "Tasks.json"), syncTimers: Bool = true) {
        self.syncTimers = syncTimers
        self.file = file
    }

    // Called on activation, unlock, or explicit retry. The view cancels the
    // previous attempt if the scene becomes inactive during backoff.
    func activate(protectedDataAvailable: () -> Bool,
                  read: (URL) throws -> Data = { try Data(contentsOf: $0) }) async {
        if loadState != .ready {
            loadState = .loading
            for delay in [0, 150, 400, 1000] {
                if delay > 0 {
                    do { try await Task.sleep(for: .milliseconds(delay)) }
                    catch { return }
                }
                guard !Task.isCancelled, protectedDataAvailable() else { return }
                do {
                    tasks = try JSONDecoder().decode([TrackedTask].self, from: read(file))
                    loadState = .ready
                    break
                } catch CocoaError.fileReadNoSuchFile where !readFailed {
                    // Only a clean first launch may start with an empty store.
                    loadState = .ready
                    break
                } catch {
                    readFailed = true
                    if error is DecodingError { break }
                }
            }
            guard loadState == .ready else {
                loadState = .failed
                return
            }
        }
        if syncTimers { system.sync(tasks) }
    }

    @discardableResult
    func save(_ task: TrackedTask, deleting: Bool = false) -> Bool {
        guard loadState == .ready else { return false }
        var updated = tasks.filter { $0.id != task.id }
        if !deleting { updated.append(task) }
        updated.sort(by: TrackedTask.recentFirst)
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(updated).write(to: file, options: [.atomic, .completeFileProtection])
            tasks = updated
            if let recentLog, recentLog.taskID == task.id,
               deleting || !task.history.contains(recentLog.completion) {
                self.recentLog = nil
            }
            if syncTimers { system.sync(updated) }
            return true
        } catch {
            message = "Couldn’t save changes. \(error.localizedDescription)"
            return false
        }
    }

    struct LogWarning {
        let id: UUID
        let name: String
        let message: String
    }

    var editorPresented = false
    var warning: LogWarning?

    func saveSettings(_ draft: TrackedTask) -> Bool {
        var updated = draft
        // A shortcut may have logged the task while this draft was open.
        if let current = tasks.first(where: { $0.id == draft.id }) {
            updated.history = current.history
        }
        return save(updated)
    }

    func requestLog(_ id: UUID, at date: Date = .now) {
        guard let task = tasks.first(where: { $0.id == id }) else {
            message = "This task is no longer available."
            return
        }
        let timing = Timing(task, at: date)
        guard let next = timing.next else {
            record(task, at: date)
            return
        }
        let reason = timing.limitEnds == nil ? "The interval hasn’t ended." : "Logging now would exceed your limit of \(task.maximum) in 24 hours."
        warning = LogWarning(id: id, name: task.name,
                             message: "\(reason) The wait ends \(next.formatted(date: .abbreviated, time: .shortened)).")
    }

    func record(_ task: TrackedTask, at date: Date = .now, replacing entry: Completion? = nil) {
        var updated = tasks.first(where: { $0.id == task.id }) ?? task
        let completion = updated.record(at: date, replacing: entry)
        guard save(updated) else { return }
        if entry == nil {
            recentLog = RecentLog(taskID: task.id, completion: completion)
        }
    }

    func dismissUndo(for id: UUID) {
        if recentLog?.completion.id == id { recentLog = nil }
    }

    func undoLog(_ id: UUID) {
        guard let recentLog, recentLog.completion.id == id,
              let task = tasks.first(where: { $0.id == recentLog.taskID }) else { return }
        remove(recentLog.completion, from: task)
    }

    func remove(_ entry: Completion, from task: TrackedTask) {
        var updated = task
        updated.history.removeAll { $0.id == entry.id }
        save(updated)
    }
}
