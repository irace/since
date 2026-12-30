import SwiftUI

private struct CountdownBar: View {
    var title: String? = nil
    let range: ClosedRange<Date>
    let date: Date
    let colors: [Color]

    var body: some View {
        let duration = range.upperBound.timeIntervalSince(range.lowerBound)
        let elapsed = max(0, date.timeIntervalSince(range.lowerBound))
        VStack(spacing: 5) {
            if let title {
                HStack {
                    Text(title)
                    Spacer()
                    Text(range.upperBound, style: .timer).monospacedDigit().multilineTextAlignment(.trailing)
                }
                .font(.subheadline.weight(.medium))
            }
            Capsule()
                .fill(.quaternary)
                .frame(height: 6)
                .overlay(alignment: .leading) {
                    GeometryReader { geometry in
                        let width = geometry.size.width * min(1, elapsed / duration)
                        Capsule()
                            .fill(.linearGradient(colors: colors, startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(6, width))
                            .overlay(alignment: .trailing) {
                                Circle().fill(.white).padding(1.5)
                            }
                    }
                }
        }
        .padding(.top, 3)
        .accessibilityElement(children: .combine)
    }
}

struct TaskTitle: View {
    let task: TrackedTask

    var body: some View {
        HStack(spacing: 7) {
            if let symbol = task.symbol {
                symbol.image
            } else if !task.emoji.isEmpty {
                Text(task.emoji)
            }
            Text(task.name)
        }
    }
}

struct TaskRow: View {
    let task: TrackedTask

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let timing = Timing(task, at: context.date)
            VStack(alignment: .leading, spacing: 5) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        TaskTitle(task: task).font(.headline).fixedSize()
                        Spacer(minLength: 0)
                        status(timing, at: context.date).fixedSize()
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        TaskTitle(task: task).font(.headline)
                        status(timing, at: context.date)
                    }
                }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        elapsed(at: context.date).fixedSize()
                        Spacer(minLength: 0)
                        count(timing).fixedSize()
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        elapsed(at: context.date)
                        count(timing)
                    }
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                if let last = task.last {
                    if let next = timing.next {
                        CountdownBar(range: last...next, date: context.date,
                                     colors: timing.count > task.maximum ? [.orange, .yellow] : [.teal, .mint])
                            .accessibilityHidden(true)
                    }
                    if let end = timing.extraEnds {
                        CountdownBar(title: task.extraName, range: last...end, date: context.date,
                                     colors: [.blue, .cyan])
                    }
                }
            }
            .padding(.vertical, 3)
        }
    }

    @ViewBuilder private func elapsed(at date: Date) -> some View {
        if let last = task.last {
            if let frequency = task.frequency, let next = task.nextFrequencyDate(), date >= next {
                HStack(spacing: 5) {
                    Text(last, format: .relative(presentation: .numeric))
                    Text("·").accessibilityHidden(true)
                    Text(frequency.description)
                }
                .foregroundStyle(Color.red.mix(with: .primary, by: 0.22))
                .accessibilityElement(children: .combine)
                .accessibilityValue("Past usual interval")
            } else if date.timeIntervalSince(last) < 60 {
                Text("Just now")
            } else {
                Text(last, format: .relative(presentation: .numeric))
            }
        } else {
            Text("Never")
        }
    }

    @ViewBuilder private func count(_ timing: Timing) -> some View {
        if task.maximum > 0 && task.last != nil {
            Text("\(timing.count) of \(task.maximum) (24h)")
                .accessibilityLabel("\(timing.count) of \(task.maximum) in the last 24 hours")
        }
    }

    @ViewBuilder private func status(_ timing: Timing, at date: Date) -> some View {
        if task.last != nil && (task.intervalMinutes > 0 || task.maximum > 0) {
            let color: Color = timing.count > task.maximum ? .orange : (timing.next == nil ? .green : .teal)
            HStack(spacing: 4) {
                if timing.limitEnds != nil, let next = timing.next {
                    if Calendar.current.isDate(next, inSameDayAs: date) {
                        Text("Next available at \(next, style: .time)")
                    } else {
                        Text("Next available \(next.formatted(date: .abbreviated, time: .shortened))")
                    }
                } else if let next = timing.next {
                    let remaining = Duration.seconds(next.timeIntervalSince(date).rounded(.up))
                    Text("Next in")
                    Text(remaining.formatted(.time(pattern: remaining >= .seconds(3600)
                        ? .hourMinuteSecond : .minuteSecond))).monospacedDigit()
                } else {
                    Image(systemName: "checkmark").accessibilityHidden(true)
                    Text("Ready")
                }
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(color.opacity(0.13), in: Capsule())
        }
    }
}
