import ActivityKit
import SwiftUI
import WidgetKit

struct TimerLines: View {
    let timers: [TimerSnapshot]
    var body: some View {
        VStack(alignment: .leading) {
            HStack(spacing: 6) {
                timers.first?.symbol?.image
                Text(timers.first?.title ?? "Since").lineLimit(1)
            }
            .font(.headline)
            ForEach(timers) { timer in
                HStack {
                    Text(timer.label).lineLimit(1)
                    Text(timerInterval: timer.start...timer.end)
                        .monospacedDigit().multilineTextAlignment(.trailing)
                }
                ProgressView(timerInterval: timer.start...timer.end, countsDown: false) {
                    Text(timer.label)
                } currentValueLabel: { EmptyView() }
                .labelsHidden()
                .tint(timer.extra ? .cyan : .mint)
            }
        }
    }
}

@main
struct SinceLiveActivity: Widget {
    // Match Reducer's Lock Screen palette in both appearance modes.
    private let canvas = Color(red: 21 / 255, green: 21 / 255, blue: 23 / 255)
    private let ink = Color(red: 244 / 255, green: 243 / 255, blue: 245 / 255)

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TimerAttributes.self) { context in
            TimerLines(timers: context.state.timers)
                .padding()
                .foregroundStyle(ink)
                .activityBackgroundTint(canvas)
                .activitySystemActionForegroundColor(ink)
        } dynamicIsland: { context in
            let timers = context.state.timers
            return DynamicIsland {
                DynamicIslandExpandedRegion(.center) {
                    TimerLines(timers: timers)
                }
            } compactLeading: {
                Image(systemName: "timer")
            } compactTrailing: {
                if let timer = timers.first {
                    Text(timerInterval: timer.start...timer.end).monospacedDigit().frame(width: 68)
                }
            } minimal: {
                Image(systemName: "timer")
            }
        }
    }
}
