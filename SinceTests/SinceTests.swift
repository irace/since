import UIKit
import Foundation
import Testing
@testable import Since

struct SinceTests {
    let now = Date(timeIntervalSince1970: 2_000_000)

    @Test func genericTask() {
        var task = TrackedTask()
        task.record(at: now)
        #expect(task.timers(at: now).isEmpty)
        #expect(!task.showLive && !task.notify)
        #expect(TrackedTask.recentFirst(task, TrackedTask()))
    }

    @Test func rollingLimit() {
        var task = TrackedTask(maximum: 2)
        for offset in [-86_400.0, -20, -10, 0] { task.record(at: now.addingTimeInterval(offset)) }
        let timing = Timing(task, at: now)
        #expect(timing.count == 3)
        #expect(timing.limitEnds == now.addingTimeInterval(86_390))
        #expect(Timing(task, at: now.addingTimeInterval(86_390)).next == nil)
    }

    @Test func twoTimers() {
        var task = TrackedTask(intervalMinutes: 120, extraMinutes: 15)
        task.record(at: now)
        #expect(task.timers(at: now).map(\.end) == [now.addingTimeInterval(7200), now.addingTimeInterval(900)])
        #expect(task.timers(at: now.addingTimeInterval(900)).count == 1)
        #expect(task.timers(at: now.addingTimeInterval(7200)).isEmpty)
    }
}

extension SinceTests {
    @Test func editReordersAndRecalculates() throws {
        var task = TrackedTask(intervalMinutes: 60, extraMinutes: 15)
        task.record(at: now.addingTimeInterval(-1800))
        task.record(at: now)
        let entry = try #require(task.history.first)
        task.record(at: now.addingTimeInterval(-3600), replacing: entry)
        #expect(task.history.count == 2)
        #expect(task.history.last?.id == entry.id)
        #expect(task.timers(at: now).map(\.end) == [now.addingTimeInterval(1800)])
    }
}

extension SinceTests {
    @Test @MainActor func changesSurviveRelaunch() async throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appending(path: "Tasks.json")
        let store = TaskStore(file: file, syncTimers: false)
        await store.activate { true }
        let first = TrackedTask(name: "First")
        let second = TrackedTask(name: "Second")
        store.record(first, at: now)
        store.record(second, at: now.addingTimeInterval(-60))
        #expect(store.tasks.map(\.id) == [first.id, second.id])
        let task = try #require(store.tasks.first)
        let entry = try #require(task.history.first)
        store.record(task, at: now.addingTimeInterval(-3600), replacing: entry)
        let reloaded = TaskStore(file: file, syncTimers: false)
        await reloaded.activate { true }
        #expect(reloaded.tasks.map(\.id) == [second.id, first.id])
        #expect(reloaded.tasks.last?.history.first?.id == entry.id)
        reloaded.remove(entry, from: try #require(reloaded.tasks.last))
        let reopened = TaskStore(file: file, syncTimers: false)
        await reopened.activate { true }
        #expect(reopened.tasks.last?.history.isEmpty == true)
    }

    @Test @MainActor func limitAlertAndLongerInterval() async throws {
        let file = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let store = TaskStore(file: file, syncTimers: false)
        await store.activate { true }
        var task = TrackedTask(name: "Test", intervalMinutes: 120, maximum: 2)
        let date = Date.now
        task.record(at: date.addingTimeInterval(-23 * 3600))
        store.record(task, at: date)
        #expect(store.message != nil)
        let updated = try #require(store.tasks.first)
        #expect(updated.timers(at: date).first?.end == date.addingTimeInterval(7200))
    }
}

extension SinceTests {
    @Test @MainActor func undoRestoresOrderTimersAndHistory() async throws {
        let file = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let store = TaskStore(file: file, syncTimers: false)
        await store.activate { true }
        var task = TrackedTask(name: "First", intervalMinutes: 90, extraMinutes: 15)
        task.record(at: now.addingTimeInterval(-3600))
        store.save(task)
        store.record(TrackedTask(name: "Second"), at: now.addingTimeInterval(-60))
        let before = store.tasks
        let old = try #require(store.recentLog)
        store.record(task, at: now)
        let latest = try #require(store.recentLog)
        store.dismissUndo(for: old.completion.id)
        store.undoLog(old.completion.id)
        #expect(store.tasks.first?.id == task.id)
        store.undoLog(latest.completion.id)
        #expect(store.recentLog == nil)
        #expect(store.tasks == before)
        #expect(store.tasks.last?.timers(at: now).map(\.end) == [now.addingTimeInterval(1800)])
        let reopened = TaskStore(file: file, syncTimers: false)
        await reopened.activate { true }
        #expect(reopened.tasks == before)
    }

    @Test @MainActor func undoBackdatedLogPreservesLaterCompletionAndSettings() async throws {
        let file = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let store = TaskStore(file: file, syncTimers: false)
        await store.activate { true }
        var task = TrackedTask(name: "Test")
        task.record(at: now)
        store.record(task, at: now.addingTimeInterval(-3600))
        let log = try #require(store.recentLog)
        var renamed = try #require(store.tasks.first)
        renamed.name = "Renamed"
        store.save(renamed)
        store.undoLog(log.completion.id)
        #expect(store.tasks.first?.name == "Renamed")
        #expect(store.tasks.first?.history == task.history)
    }
}

extension SinceTests {
    @Test @MainActor func lockedLaunchAndTransientReadFailure() async throws {
        let file = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        var task = TrackedTask(name: "Existing")
        task.record(at: now)
        try JSONEncoder().encode([task]).write(to: file, options: .completeFileProtection)
        let store = TaskStore(file: file, syncTimers: false)
        await store.activate(protectedDataAvailable: { false }) { _ in
            Issue.record("Read attempted before unlock")
            return Data()
        }
        #expect(store.loadState == .loading)
        #expect(!store.save(TrackedTask()))
        var attempts = 0
        await store.activate(protectedDataAvailable: { true }) { url in
            attempts += 1
            if attempts == 1 { throw CocoaError(.fileReadNoPermission) }
            return try Data(contentsOf: url)
        }
        #expect(attempts == 2)
        #expect(store.loadState == .ready)
        #expect(store.tasks == [task])
        #expect(store.message == nil)
    }

    @Test @MainActor func unreadableHistorySurvivesUntilRetry() async throws {
        let file = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let bytes = Data("invalid".utf8)
        try bytes.write(to: file)
        let store = TaskStore(file: file, syncTimers: false)
        await store.activate { true }
        #expect(store.loadState == .failed)
        #expect(!store.save(TrackedTask()))
        #expect(try Data(contentsOf: file) == bytes)
        let task = TrackedTask(name: "Restored")
        try JSONEncoder().encode([task]).write(to: file)
        await store.activate { true }
        #expect(store.loadState == .ready)
        #expect(store.tasks == [task])
    }
}

extension SinceTests {
    @Test func iconCompatibility() throws {
        var task = TrackedTask(name: "Example", emoji: "💊", intervalMinutes: 60)
        let legacy = try JSONEncoder().encode(task)
        #expect(!String(decoding: legacy, as: UTF8.self).contains("symbol"))
        #expect(try JSONDecoder().decode(TrackedTask.self, from: legacy) == task)
        task.emoji = ""
        task.symbol = TaskSymbol(tint: .orange)
        task.record(at: now)
        let decoded = try JSONDecoder().decode(TrackedTask.self, from: JSONEncoder().encode(task))
        #expect(decoded == task)
        #expect(decoded.timers(at: now).first?.symbol == task.symbol)
    }
}

extension SinceTests {
    @Test @MainActor func symbolsAreAvailable() {
        for option in TaskSymbol.options {
            #expect(UIImage(systemName: option.name) != nil, "Missing \(option.name)")
        }
    }
}

extension SinceTests {
    @Test @MainActor func symbolCatalog() {
        let names = SymbolBrowser.names
        #expect(names.count > 7000)
        #expect(Set(names).count == names.count)
        let missing = names.filter { UIImage(systemName: $0) == nil }
        #expect(missing.isEmpty, "Unavailable: \(missing.joined(separator: ","))")
    }

    @Test func colorRoundTrip() throws {
        for symbol in [TaskSymbol(tint: .lightOrange), TaskSymbol(tint: .darkOrange),
                       TaskSymbol(customColor: .init(red: 0.89, green: 0.49, blue: 0.10))] {
            let data = try JSONEncoder().encode(symbol)
            #expect(try JSONDecoder().decode(TaskSymbol.self, from: data) == symbol)
        }
        let legacy = Data(#"{"name":"pill.fill","tint":"orange"}"#.utf8)
        #expect(try JSONDecoder().decode(TaskSymbol.self, from: legacy) == TaskSymbol(tint: .orange))
    }
}
