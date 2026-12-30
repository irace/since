import ActivityKit
import Foundation

struct TimerAttributes: ActivityAttributes {
    struct Group: Identifiable {
        let next: TimerSnapshot
        var id: UUID { next.taskID }
        let timers: [TimerSnapshot]
    }

    struct ContentState: Codable, Hashable {
        var timers: [TimerSnapshot]

        var groups: [Group] {
            Dictionary(grouping: timers, by: \.taskID)
                .compactMap { _, items in
                    items.min(by: { $0.end < $1.end }).map { Group(next: $0, timers: items) }
                }
                .sorted { lhs, rhs in
                    let a = lhs.next.end
                    let b = rhs.next.end
                    return a == b ? lhs.id.uuidString < rhs.id.uuidString : a < b
                }
        }

        var deadline: Date? { timers.map(\.end).max() }

        func running(at date: Date, isStale: Bool = false) -> [TimerSnapshot] {
            isStale ? [] : timers.filter { $0.end > date }
        }
    }
}
