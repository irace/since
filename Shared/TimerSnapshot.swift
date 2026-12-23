import SwiftUI

struct TimerSnapshot: Codable, Hashable, Identifiable {
    let taskID: UUID
    let title: String
    let label: String
    let start: Date
    let end: Date
    let extra: Bool
    var symbol: TaskSymbol?
    var id: String { "\(taskID)-\(extra)" }
}

struct TaskSymbol: Codable, Hashable {
    var name = "pill.fill"
    var tint = Tint.teal
    var customColor: RGB?

    struct RGB: Codable, Hashable {
        let red, green, blue: Double

        var color: Color { Color(red: red, green: green, blue: blue) }
    }

    var color: Color { customColor?.color ?? tint.color }

    enum Tint: String, Codable, CaseIterable {
        case red, darkOrange = "Dark Orange", orange, lightOrange = "Light Orange", gold, yellow
        case lime, green, forest, mint, teal, turquoise
        case sky, blue, navy, indigo, purple, lavender
        case pink, rose, coral, brown, sand, gray

        var color: Color {
            switch self {
            case .darkOrange: Color(red: 0.89, green: 0.29, blue: 0.02)
            case .lightOrange: Color(red: 1, green: 0.73, blue: 0.42)
            case .gold: Color(red: 0.94, green: 0.70, blue: 0.05)
            case .lime: Color(red: 0.64, green: 0.83, blue: 0.15)
            case .forest: Color(red: 0.05, green: 0.52, blue: 0.31)
            case .turquoise: Color(red: 0, green: 0.69, blue: 0.66)
            case .sky: Color(red: 0.43, green: 0.78, blue: 1)
            case .navy: Color(red: 0.19, green: 0.34, blue: 0.68)
            case .lavender: Color(red: 0.73, green: 0.59, blue: 1)
            case .rose: Color(red: 0.84, green: 0.18, blue: 0.39)
            case .coral: Color(red: 1, green: 0.48, blue: 0.43)
            case .sand: Color(red: 0.8, green: 0.68, blue: 0.51)
            case .red: .red
            case .orange: .orange
            case .yellow: .yellow
            case .green: .green
            case .mint: .mint
            case .teal: .teal
            case .blue: .blue
            case .indigo: .indigo
            case .purple: .purple
            case .pink: .pink
            case .brown: .brown
            case .gray: .gray
            }
        }
    }

    var image: some View {
        Image(systemName: name)
            .symbolRenderingMode(.monochrome)
            .foregroundStyle(color)
            .accessibilityHidden(true)
    }
}
