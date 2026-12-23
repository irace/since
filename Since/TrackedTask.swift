import Foundation

struct Completion: Identifiable, Codable, Equatable {
    var id = UUID()
    var date: Date
}

struct TrackedTask: Identifiable, Codable, Equatable {
    var id = UUID()
    var name = ""
    var emoji = ""
    var symbol: TaskSymbol?
    var intervalMinutes = 0
    var maximum = 0
    var extraMinutes = 0
    var extraName = ""
    var notify = false
    var showLive = false
    var history: [Completion] = []

    var title: String { emoji.isEmpty ? name : "\(emoji) \(name)" }
    var hasTimers: Bool { intervalMinutes > 0 || extraMinutes > 0 || maximum > 0 }
    var last: Date? { history.first?.date }

    @discardableResult
    mutating func record(at date: Date, replacing entry: Completion? = nil) -> Completion {
        if let entry { history.removeAll { $0.id == entry.id } }
        let index = history.firstIndex { $0.date <= date } ?? history.endIndex
        let completion = Completion(id: entry?.id ?? UUID(), date: date)
        history.insert(completion, at: index)
        return completion
    }

    static func recentFirst(_ a: Self, _ b: Self) -> Bool {
        let left = a.last ?? .distantPast
        let right = b.last ?? .distantPast
        return left == right ? a.name.localizedStandardCompare(b.name) == .orderedAscending : left > right
    }
}
