import UIKit
import Foundation
import Testing
@testable import Since

struct SinceTests {
    @Test func sharedLiveActivity() throws {
        var first = TrackedTask(name: "Walk", intervalMinutes: 60, extraMinutes: 10)
        var second = TrackedTask(name: "Walk", intervalMinutes: 30, extraMinutes: 15)
        first.record(at: now)
        second.record(at: now)
        let state = TimerAttributes.ContentState(timers: second.timers(at: now) + first.timers(at: now))
        #expect(state.groups.map(\.id) == [first.id, second.id])
        #expect(state.groups.first?.timers == first.timers(at: now))
        #expect(state.groups.last?.timers == second.timers(at: now))
        #expect(state.deadline == now.addingTimeInterval(3600))
        let later = now.addingTimeInterval(1800)
        #expect(state.running(at: later) == first.timers(at: later))
        let legacy = Data("{\"taskID\":\"\(first.id)\"}".utf8)
        _ = try JSONDecoder().decode(TimerAttributes.self, from: legacy)
    }

    @Test func liveActivityExpiration() {
        for (interval, extra) in [(120, 15), (15, 120), (15, 15), (15, 0)] {
            var task = TrackedTask(intervalMinutes: interval, extraMinutes: extra)
            task.record(at: now)
            let state = TimerAttributes.ContentState(timers: task.timers(at: now))
            let end = now.addingTimeInterval(Double(max(interval, extra)) * 60)
            let first = now.addingTimeInterval(900)
            #expect(state.deadline == end)
            #expect(state.running(at: now) == state.timers)
            #expect(state.running(at: first) == task.timers(at: first))
            #expect(state.running(at: end).isEmpty)
            #expect(state.running(at: end.addingTimeInterval(10)).isEmpty)
            #expect(state.running(at: now, isStale: true).isEmpty)
        }
    }

    let now = Date(timeIntervalSince1970: 2_000_000)

    @Test func frequencyUsesCalendarAndLatestLog() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let leapDay = try #require(calendar.date(from: DateComponents(year: 2024, month: 2, day: 29, hour: 12)))
        var task = TrackedTask(frequency: Frequency(unit: .year))
        #expect(task.nextFrequencyDate() == nil)
        task.record(at: leapDay)
        task.record(at: now)
        #expect(task.nextFrequencyDate(calendar: calendar) ==
                calendar.date(from: DateComponents(year: 2025, month: 2, day: 28, hour: 12)))
        #expect(!task.hasTimers)
        #expect(task.duplicate().nextFrequencyDate() == nil)
        let saved = try JSONEncoder().encode(task)
        #expect(try JSONDecoder().decode(TrackedTask.self, from: saved) == task)
        task.frequency = nil
        let legacy = try JSONEncoder().encode(task)
        #expect(try JSONDecoder().decode(TrackedTask.self, from: legacy).frequency == nil)
    }

    @Test func frequencyReminderIsIndependent() throws {
        var task = TrackedTask(frequency: Frequency(count: 2, unit: .week), intervalMinutes: 60)
        task.record(at: now)
        #expect(SystemTimers.Alert.planned(for: task, at: now).isEmpty)
        task.frequency?.remind = true
        let end = try #require(task.nextFrequencyDate())
        let alerts = SystemTimers.Alert.planned(for: task, at: now)
        #expect(alerts.count == 1)
        #expect(alerts.first?.silent == true)
        #expect(alerts.first?.end == end)
        #expect(SystemTimers.Alert.planned(for: task, at: end).isEmpty)
        task.record(at: end)
        task.notify = true
        #expect(SystemTimers.Alert.planned(for: task, at: end).count == 2)
        task.frequency = nil
        #expect(SystemTimers.Alert.planned(for: task, at: end).count == 1)
    }

    @Test func genericTask() {
        var task = TrackedTask()
        task.record(at: now)
        #expect(task.timers(at: now).isEmpty)
        #expect(!task.showLive && !task.notify)
        #expect(TrackedTask.recentFirst(task, TrackedTask()))
    }

    @Test func pastLogsWarnOnlyWhenIncreasingCountBeyondLimit() {
        var task = TrackedTask(maximum: 2)
        let old = task.record(at: now.addingTimeInterval(-86_400))
        let recent = task.record(at: now.addingTimeInterval(-3600))
        #expect(!Timing.wouldExceedLimit(task, logging: now, replacing: nil, now: now))
        task.record(at: now)
        #expect(Timing.wouldExceedLimit(task, logging: recent.date, replacing: nil, now: now))
        #expect(Timing.wouldExceedLimit(task, logging: recent.date, replacing: old, now: now))
        #expect(!Timing.wouldExceedLimit(task, logging: now, replacing: recent, now: now))
        #expect(!Timing.wouldExceedLimit(task, logging: old.date, replacing: nil, now: now))
    }

    @Test func historyWindowMatchesCountAtExpiry() {
        var task = TrackedTask(maximum: 7)
        let entry = task.record(at: now)
        #expect(entry.windowEnd == now.addingTimeInterval(86_400))
        #expect(Timing(task, at: entry.windowEnd.addingTimeInterval(-1)).count == 1)
        #expect(Timing(task, at: entry.windowEnd).count == 0)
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

    @Test @MainActor func reachingLimitSilentlyRespectsLongerInterval() async throws {
        let file = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let store = TaskStore(file: file, syncTimers: false)
        await store.activate { true }
        var task = TrackedTask(name: "Test", intervalMinutes: 120, maximum: 2)
        let date = Date.now
        task.record(at: date.addingTimeInterval(-23 * 3600))
        store.record(task, at: date)
        #expect(store.message == nil)
        let updated = try #require(store.tasks.first)
        #expect(Timing(updated, at: date).limitEnds == date.addingTimeInterval(3600))
        #expect(Timing(updated, at: date.addingTimeInterval(7200)).next == nil)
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

extension SinceTests {
    @Test func recencyUsesLocalDays() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        let date = try #require(calendar.date(from: DateComponents(year: 2026, month: 3, day: 9)))
        let cases: [(Int, TrackedTask.Recency)] = [
            (0, .today), (1, .week), (6, .week), (7, .month), (29, .month), (30, .earlier)
        ]
        var task = TrackedTask()
        #expect(task.recency(at: date, calendar: calendar) == .never)
        for (days, expected) in cases.reversed() {
            task.record(at: try #require(calendar.date(byAdding: .day, value: -days, to: date)))
            #expect(task.recency(at: date, calendar: calendar) == expected)
        }
    }

    @Test func historyGroupsEachCompletionIndependently() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        let today = try #require(calendar.date(from: DateComponents(year: 2026, month: 3, day: 9)))
        var task = TrackedTask()
        for days in [0, 1, 6, 7, 29, 30] {
            task.record(at: try #require(calendar.date(byAdding: .day, value: -days, to: today)))
        }
        let periods = task.history.map {
            TrackedTask.Recency.group(for: $0.date, at: today, calendar: calendar)
        }
        #expect(periods == [.today, .week, .week, .month, .month, .earlier])
    }

    @Test func duplicateStartsFresh() {
        var task = TrackedTask(name: "Walk", emoji: "🐾", intervalMinutes: 60, maximum: 3,
                               extraMinutes: 10, extraName: "Rest", notify: true, showLive: true)
        task.record(at: now)
        let copy = task.duplicate()
        #expect(copy.id != task.id)
        #expect(copy.name == "Walk Copy")
        #expect(copy.history.isEmpty)
        task.id = copy.id
        task.name = copy.name
        task.history = []
        #expect(copy == task)
    }

    @Test @MainActor func recentShortcuts() async throws {
        let file = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let store = TaskStore(file: file, syncTimers: false)
        await store.activate { true }
        store.save(TrackedTask(name: "Never"))
        #expect(LogShortcut.items(for: store.tasks).isEmpty)
        for i in 0..<6 {
            store.record(TrackedTask(name: "Task \(i)", maximum: 2), at: now.addingTimeInterval(Double(i)))
        }
        let shortcuts = LogShortcut.items(for: store.tasks)
        #expect(shortcuts.map(\.localizedTitle) == (1...5).reversed().map { "Log Task \($0)" })
        let handler = LogShortcut()
        #expect(handler.enqueue(shortcuts[2]))
        let id = try #require(handler.pending)
        var draft = store.tasks[2]
        #expect(id == draft.id)
        let date = now.addingTimeInterval(60)
        store.requestLog(id, at: date)
        #expect(store.tasks.first?.id == id)
        draft.name = "Edited"
        store.saveSettings(draft)
        #expect(store.tasks.first?.history.count == 2)
        store.requestLog(id, at: date)
        #expect(store.warning?.id == id)
        #expect(store.tasks.first?.history.count == 2)
        store.undoLog(try #require(store.recentLog?.completion.id))
        #expect(store.tasks[2].name == "Edited")
        #expect(store.tasks[2].history.count == 1)
    }
}
