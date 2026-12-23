import ActivityKit
import Observation
import UserNotifications

@MainActor @Observable
final class SystemTimers: NSObject, UNUserNotificationCenterDelegate {
    var warning: String?
    private let center = UNUserNotificationCenter.current()
    private var pending: [TrackedTask]?
    private var syncing = false
    private var expiration: Task<Void, Never>?

    override init() {
        super.init()
        center.delegate = self
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
        willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    func sync(_ tasks: [TrackedTask]) {
        expiration?.cancel()
        pending = tasks
        guard !syncing else { return }
        syncing = true
        Task {
            defer { syncing = false }
            while let tasks = pending {
                pending = nil
                warning = nil
                let now = Date.now
                let visible = tasks.filter(\.showLive).flatMap { $0.timers(at: now) }
                refreshAtExpiration(visible, tasks: tasks)
                await activities(visible)
                await notifications(tasks.filter(\.notify))
            }
        }
    }

    private func refreshAtExpiration(_ visible: [TimerSnapshot], tasks: [TrackedTask]) {
        // Refresh both countdowns at each boundary while the app runs.
        // iOS renders the countdown text itself while suspended.
        if let end = visible.map(\.end).min() {
            expiration = Task { [weak self] in
                do {
                    try await Task.sleep(for: .seconds(max(0, end.timeIntervalSinceNow)))
                    self?.sync(tasks)
                } catch { return }
            }
        }
    }

    private func activities(_ timers: [TimerSnapshot]) async {
        typealias Live = Activity<TimerAttributes>
        var groups = Dictionary(grouping: timers, by: \.taskID)
        func content(_ items: [TimerSnapshot]) -> ActivityContent<TimerAttributes.ContentState> {
            ActivityContent(state: .init(timers: items), staleDate: items.map(\.end).max())
        }
        for activity in Live.activities {
            if let items = groups.removeValue(forKey: activity.attributes.taskID) {
                if activity.content.state.timers != items { await activity.update(content(items)) }
            } else {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
        for (id, items) in groups {
            do {
                _ = try Live.request(attributes: TimerAttributes(taskID: id), content: content(items))
            } catch {
                warning = "Couldn’t start a Live Activity. Check Live Activities in Settings."
            }
        }
    }

    private func notifications(_ tasks: [TrackedTask]) async {
        let requests = await center.pendingNotificationRequests()
        var desired = [String: TimerSnapshot]()
        if !tasks.isEmpty {
            do {
                if try await center.requestAuthorization(options: [.alert, .sound]) {
                    let now = Date.now
                    for timer in tasks.flatMap({ $0.timers(at: now) }) {
                        desired["\(timer.id)-\(timer.end.timeIntervalSince1970)"] = timer
                    }
                } else {
                    warning = "Notifications are off. Allow them in Settings to receive timer alerts."
                }
            } catch {
                warning = "Couldn’t request notifications."
                return
            }
        }
        center.removePendingNotificationRequests(withIdentifiers: requests.map(\.identifier).filter { desired[$0] == nil })
        for (id, timer) in desired {
            let body = timer.extra ? "\(timer.label) ended." : "Your waiting period ended."
            if requests.contains(where: { $0.identifier == id && $0.content.title == timer.title && $0.content.body == body }) { continue }
            let remaining = timer.end.timeIntervalSinceNow
            guard remaining > 0 else { continue }
            let content = UNMutableNotificationContent()
            content.title = timer.title
            content.body = body
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: remaining, repeats: false)
            do {
                try await center.add(.init(identifier: id, content: content, trigger: trigger))
            } catch {
                warning = "Couldn’t schedule an alert for \(timer.title)."
            }
        }
    }
}
