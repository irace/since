import Foundation

struct Timing {
    var count = 0
    var limitEnds: Date?
    var intervalEnds: Date?
    var extraEnds: Date?
    var next: Date? { [limitEnds, intervalEnds].compactMap { $0 }.max() }

    init(_ task: TrackedTask, at now: Date) {
        guard let last = task.last else { return }
        if task.maximum > 0 {
            // History is newest first. Even after an override, enough events must
            // expire to bring the count strictly below the maximum.
            let day: TimeInterval = 86_400
            let recent = task.history.prefix { $0.date > now.addingTimeInterval(-day) }
            count = recent.count
            if count >= task.maximum {
                limitEnds = recent[task.maximum - 1].date.addingTimeInterval(day)
            }
        }
        func deadline(_ minutes: Int) -> Date? {
            let end = last.addingTimeInterval(Double(minutes) * 60)
            return minutes > 0 && end > now ? end : nil
        }
        intervalEnds = deadline(task.intervalMinutes)
        extraEnds = deadline(task.extraMinutes)
    }
}

extension TrackedTask {
    func timers(at date: Date) -> [TimerSnapshot] {
        let timing = Timing(self, at: date)
        guard let last else { return [] }
        var timers = [TimerSnapshot]()
        if let end = timing.next {
            timers.append(.init(taskID: id, title: title, label: "Next time", start: last, end: end, extra: false, symbol: symbol))
        }
        if let end = timing.extraEnds {
            timers.append(.init(taskID: id, title: title, label: extraName, start: last, end: end, extra: true, symbol: symbol))
        }
        return timers
    }
}
