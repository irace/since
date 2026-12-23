import ActivityKit
import Foundation

struct TimerAttributes: ActivityAttributes {
    let taskID: UUID
    struct ContentState: Codable, Hashable {
        var timers: [TimerSnapshot]
    }
}
