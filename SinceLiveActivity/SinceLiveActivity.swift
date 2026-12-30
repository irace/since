import ActivityKit
import SwiftUI
import WidgetKit

struct TimerLines: View {
    let groups: [TimerAttributes.Group]

    private var paired: Bool { groups.count > 1 }
    private var detailed: Bool { groups.prefix(2).contains { $0.timers.count > 1 } }

    private var showLabels: Bool { detailed || groups.prefix(2).contains { $0.next.extra } }

    var lockScreen: some View {
        self.padding(.horizontal, 18)
            .padding(.vertical, detailed ? (groups.count > 2 ? 8 : 12) : 16)
    }

    var body: some View {
        VStack(spacing: 6) {
            HStack(alignment: .top, spacing: 24) {
                ForEach(groups.prefix(2)) { group in
                    VStack(alignment: .leading, spacing: detailed ? 6 : 9) {
                        HStack(spacing: 6) {
                            group.next.symbol?.image
                            Text(group.next.title).lineLimit(1)
                        }
                        .font(paired ? .subheadline.weight(.semibold) : .headline)

                        ForEach(group.timers) { timer in
                            VStack(alignment: .leading, spacing: detailed ? 2 : 7) {
                                if paired {
                                    if showLabels {
                                        label(timer).font(.caption)
                                    }
                                    countdown(timer)
                                        .font(.system(detailed ? .body : .title2, design: .rounded, weight: .medium))
                                } else {
                                    HStack {
                                        label(timer)
                                        countdown(timer).multilineTextAlignment(.trailing)
                                    }
                                    .font(.body)
                                }
                                ProgressView(timerInterval: timer.start...timer.end, countsDown: false) {
                                    Text(timer.label)
                                } currentValueLabel: { EmptyView() }
                                .labelsHidden()
                                .tint(timer.extra ? .cyan : .mint)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            if groups.count > 2 {
                Text("+\(groups.count - 2) more").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func label(_ timer: TimerSnapshot) -> some View {
        Text(timer.label).foregroundStyle(.secondary).lineLimit(1)
    }

    private func countdown(_ timer: TimerSnapshot) -> some View {
        Text(timerInterval: timer.start...timer.end)
            .monospacedDigit().lineLimit(1).minimumScaleFactor(0.75)
    }
}

@main
struct SinceLiveActivity: Widget {
    // Match Reducer's Lock Screen palette in both appearance modes.
    private let canvas = Color(red: 21 / 255, green: 21 / 255, blue: 23 / 255)
    private let ink = Color(red: 244 / 255, green: 243 / 255, blue: 245 / 255)

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TimerAttributes.self) { context in
            let timers = context.state.running(at: .now, isStale: context.isStale)
            let groups = TimerAttributes.ContentState(timers: timers).groups
            if timers.isEmpty {
                Color.clear.frame(height: 0).activityBackgroundTint(.clear)
            } else {
                TimerLines(groups: groups)
                    .lockScreen
                    .foregroundStyle(ink)
                    .activityBackgroundTint(canvas)
                    .activitySystemActionForegroundColor(ink)
            }
        } dynamicIsland: { context in
            let timers = context.state.running(at: .now, isStale: context.isStale)
            let groups = TimerAttributes.ContentState(timers: timers).groups
            return DynamicIsland {
                DynamicIslandExpandedRegion(.center) {
                    if !timers.isEmpty { TimerLines(groups: groups) }
                }
            } compactLeading: {
                if !timers.isEmpty { Image(systemName: "timer") }
            } compactTrailing: {
                if let timer = groups.count > 1 ? groups.first?.next : timers.first {
                    Text(timerInterval: timer.start...timer.end).monospacedDigit().frame(width: 68)
                }
            } minimal: {
                if !timers.isEmpty { Image(systemName: "timer") }
            }
        }
    }
}
