import ActivityKit
import BackgroundTasks
import OSLog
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
        notification.request.content.sound == nil ? [.banner] : [.banner, .sound]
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
                await syncActivity(visible)
                await Self.scheduleCleanup()
                await notifications(tasks.filter { $0.notify || $0.frequency?.remind == true })
            }
        }
    }

    private func refreshAtExpiration(_ visible: [TimerSnapshot], tasks: [TrackedTask]) {
        // Refresh countdowns at each boundary while the app runs.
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

    nonisolated static let refreshID = "me.irace.since.expireTimers"
    private typealias Live = Activity<TimerAttributes>

    private static func content(_ timers: [TimerSnapshot]) -> ActivityContent<TimerAttributes.ContentState> {
        let state = TimerAttributes.ContentState(timers: timers)
        return ActivityContent(state: state, staleDate: state.deadline)
    }

    private static func scheduleCleanup() async {
        let scheduler = BGTaskScheduler.shared
        guard let next = Live.activities.flatMap({ $0.content.state.timers }).map(\.end).min() else {
            scheduler.cancel(taskRequestWithIdentifier: refreshID)
            return
        }
        let request = BGAppRefreshTaskRequest(identifier: refreshID)
        request.earliestBeginDate = next
        do {
            try await scheduler.submitTaskRequest(request)
        } catch {
            Logger(subsystem: "me.irace.since", category: "Timers")
                .debug("Activity cleanup unavailable: \(error.localizedDescription)")
        }
    }

    // A background launch can occur while Tasks.json is protected. Only use
    // ActivityKit state here, without starting timers or touching notifications.
    static func cleanUpActivities() async {
        let activities = Live.activities
        let now = Date.now
        var seen = Set<String>()
        let remaining = activities.flatMap { $0.content.state.running(at: now) }
            .filter { seen.insert($0.id).inserted }
        await reconcile(remaining)
        await scheduleCleanup()
    }

    // Keep one activity across task changes, including upgrades from per-task activities.
    @discardableResult
    private static func reconcile(_ timers: [TimerSnapshot]) async -> Bool {
        var kept = false
        for activity in Live.activities {
            if kept || timers.isEmpty {
                await activity.end(nil, dismissalPolicy: .immediate)
            } else {
                kept = true
                if activity.content.state.timers != timers {
                    await activity.update(content(timers))
                }
            }
        }
        return kept
    }

    private func syncActivity(_ timers: [TimerSnapshot]) async {
        let kept = await Self.reconcile(timers)
        if !kept && !timers.isEmpty {
            do {
                _ = try Live.request(attributes: TimerAttributes(), content: Self.content(timers))
            } catch {
                warning = "Couldn’t start a Live Activity. Check Live Activities in Settings."
            }
        }
    }

    struct Alert {
        let id: String
        let title: String
        let body: String
        let end: Date
        let silent: Bool

        static func planned(for task: TrackedTask, at now: Date) -> [Alert] {
            var alerts = [Alert]()
            if task.notify {
                for timer in task.timers(at: now) {
                    let body = timer.extra ? "\(timer.label) ended." : "Your waiting period ended."
                    alerts.append(Alert(id: "\(timer.id)-\(timer.end.timeIntervalSince1970)",
                                        title: timer.title, body: body, end: timer.end, silent: false))
                }
            }
            if let frequency = task.frequency, frequency.remind,
               let end = task.nextFrequencyDate(), end > now {
                alerts.append(Alert(id: "\(task.id)-frequency-\(end.timeIntervalSince1970)",
                                    title: task.title, body: "Last logged \(frequency.duration) ago.",
                                    end: end, silent: true))
            }
            return alerts
        }
    }

    private func notifications(_ tasks: [TrackedTask]) async {
        let requests = await center.pendingNotificationRequests()
        var desired = [String: Alert]()
        if !tasks.isEmpty {
            do {
                if try await center.requestAuthorization(options: [.alert, .sound]) {
                    let now = Date.now
                    for alert in tasks.flatMap({ Alert.planned(for: $0, at: now) }) {
                        desired[alert.id] = alert
                    }
                } else {
                    warning = "Notifications are off. Allow them in Settings to receive reminders."
                }
            } catch {
                warning = "Couldn’t request notifications."
                return
            }
        }
        center.removePendingNotificationRequests(withIdentifiers: requests.map(\.identifier).filter { desired[$0] == nil })
        for (id, alert) in desired {
            if requests.contains(where: {
                $0.identifier == id && $0.content.title == alert.title && $0.content.body == alert.body
            }) { continue }
            let remaining = alert.end.timeIntervalSinceNow
            guard remaining > 0 else { continue }
            let content = UNMutableNotificationContent()
            content.title = alert.title
            content.body = alert.body
            if !alert.silent { content.sound = .default }
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: remaining, repeats: false)
            do {
                try await center.add(.init(identifier: id, content: content, trigger: trigger))
            } catch {
                warning = "Couldn’t schedule an alert for \(alert.title)."
            }
        }
    }
}
