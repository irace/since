import Foundation

struct Completion: Identifiable, Codable, Equatable {
    var id = UUID()
    var date: Date
}

struct Frequency: Codable, Equatable {
    enum Unit: String, Codable, CaseIterable {
        case day, week, month, year

        var component: Calendar.Component {
            switch self {
            case .day: .day
            case .week: .weekOfYear
            case .month: .month
            case .year: .year
            }
        }
    }

    var count = 1
    var unit: Unit = .month
    var remind = false

    var description: String {
        count == 1 ? "Every \(unit.rawValue)" : "Every \(duration)"
    }

    var duration: String {
        "\(count) \(unit.rawValue)" + (count == 1 ? "" : "s")
    }
}

struct TrackedTask: Identifiable, Codable, Equatable {
    var id = UUID()
    var name = ""
    var emoji = ""
    var symbol: TaskSymbol?
    var frequency: Frequency?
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

    func nextFrequencyDate(calendar: Calendar = .current) -> Date? {
        guard let frequency, let last else { return nil }
        return calendar.date(byAdding: frequency.unit.component, value: frequency.count, to: last)
    }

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

extension TrackedTask {
    func duplicate() -> Self {
        var copy = self
        copy.id = UUID()
        copy.name += " Copy"
        copy.history = []
        return copy
    }

    enum Recency: String, CaseIterable {
        case today = "Today"
        case week = "Last 7 Days"
        case month = "Last 30 Days"
        case earlier = "Earlier"
        case never = "Never"

        static func group(for date: Date?, at now: Date, calendar: Calendar = .current) -> Self {
            guard let date else { return .never }
            let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date),
                                                to: calendar.startOfDay(for: now)).day ?? 0
            switch days {
            case ...0: return .today
            case 1..<7: return .week
            case 7..<30: return .month
            default: return .earlier
            }
        }
    }

    func recency(at now: Date, calendar: Calendar = .current) -> Recency {
        Recency.group(for: last, at: now, calendar: calendar)
    }
}
